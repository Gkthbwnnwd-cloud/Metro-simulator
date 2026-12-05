class_name Trafic
extends RefCounted
## Trafic de la ligne : rames gérées par le jeu sur les deux voies (RameTrafic), intervalles
## selon l'heure, entrée des rames aux extrémités, perturbations déclenchables par un
## scénario. Met à jour l'occupation des cantons (Signalisation) avec le joueur compris.
## Sans affichage : testable seul. Contrat : docs/contrats/trafic.md.
##
## « joueur » : {id: "joueur", sens, pk_tete, longueur, vitesse} (vitesse en m/s).

signal annonce(texte: String, priorite: int, cle: String)
signal rame_ajoutee(rame: RameTrafic)
signal rame_retiree(rame: RameTrafic)

const PRIO_PCC := 2
const V_COMMERCIALE := 7.5 # m/s (27 km/h, arrêts compris) : espacement initial des rames
const DISTANCE_MIN_JOUEUR := 250.0 # m : aucune rame placée plus près devant le joueur
const MAX_PAR_VOIE := 12
## Raccordement de l'atelier d'Italie (lignes 5 et 6, entre Place d'Italie et Corvisart, voie 1) :
## pk de la double bretelle (M6.json, aiguillages 5075,5 / 5090,4 / 5105,3). Les rames hors
## service de la voie 1 y quittent la ligne (rentrée à l'atelier).
const PK_ATELIER_ITALIE := 5090.4

var ligne: LineData
var signalisation: Signalisation
var spec: TrainSpec
var rames: Array[RameTrafic] = []
var heure_h := 6.5 # heure du jeu (décimale), avance avec la simulation
var jour := 1 # 1 = lundi … 7 = dimanche
var voies_actives := {1: true, -1: true}
var rng := RandomNumberGenerator.new()
var _attente_entree := {1: 0.0, -1: 0.0}
var _numero := 0
## Courant traction coupé (perturbation) : aucune rame ne roule ni n'entre.
var courant_coupe := false
## Stations fermées (colis suspect) : les rames les traversent sans s'arrêter. id → vrai.
var stations_fermees: Dictionary = {}


func _init(p_ligne: LineData, p_signalisation: Signalisation, p_spec: TrainSpec) -> void:
	ligne = p_ligne
	signalisation = p_signalisation
	spec = p_spec


## Intervalle entre deux rames (s), d'après Wikipédia « Ligne 6 » (journée 2 à 4 min,
## extrême soirée 6 à 8 min, dimanche 4 à 6 min, nuits de week-end 10 min après 0 h 30) et
## les heures de pointe RATP (7 h 30–9 h 30, 16 h 30–19 h 30) :
## pointe 2 min ; journée (5 h 30–7 h 30, 9 h 30–16 h 30) 4 min ; soir (19 h 30–22 h) 6 min ;
## extrême soirée (22 h–0 h 30) 8 min ; fin de service (0 h 30–5 h 30) 10 min ;
## dimanche : +50 % (hors fin de service). Voir docs/ligne6/recherche_trafic.md.
static func intervalle_s(heure: float, dimanche: bool = false) -> float:
	var h := fposmod(heure, 24.0)
	var base := 360.0
	if (h >= 7.5 and h < 9.5) or (h >= 16.5 and h < 19.5):
		base = 120.0
	elif h >= 5.5 and h < 16.5 and not (h >= 7.5 and h < 9.5):
		base = 240.0
	elif h >= 22.0 or h < 0.5:
		base = 480.0
	elif h >= 0.5 and h < 5.5:
		return 600.0
	return base * (1.5 if dimanche else 1.0)


## Service voyageurs : premiers départs 5 h 30, dernières rames vers 1 h 15 (derniers départs
## des terminus 0 h 41 / 0 h 42, 31 min de bout en bout). Entre les deux : la ligne est aux
## trains de travaux (courant coupé, voir type_entree).
static func service_voyageurs(heure: float) -> bool:
	var h := fposmod(heure, 24.0)
	return h >= 5.5 or h < 1.25


## Type de la prochaine rame qui entre sur la ligne, selon l'heure (proportions estimées) :
## - de 1 h 25 à 5 h : trains de travaux seulement (nuit, courant traction coupé) ;
## - de 1 h 15 à 1 h 25 et de 5 h à 5 h 30 : rames hors service (rentrée au garage, sortie
##   de l'atelier d'Italie) ;
## - fin de service (0 h 45–1 h 15), fin de pointe (9 h 30–10 h 15, 19 h 30–20 h 30) : une rame
##   sur trois rentre hors service ; avant les pointes (7 h–7 h 30, 16 h–16 h 30) : une sur
##   quatre est une rame qui sort du garage (hors service jusqu'à son terminus) ;
## - sinon : rames de voyageurs.
static func type_entree(heure: float, tirage: float) -> String:
	var h := fposmod(heure, 24.0)
	if h >= 1.42 and h < 5.0:
		return "travaux"
	if (h >= 1.25 and h < 1.42) or (h >= 5.0 and h < 5.5):
		return "hors_service"
	if (h >= 0.75 and h < 1.25) or (h >= 9.5 and h < 10.25) or (h >= 19.5 and h < 20.5):
		return "hors_service" if tirage < 0.33 else "voyageurs"
	if (h >= 7.0 and h < 7.5) or (h >= 16.0 and h < 16.5):
		return "hors_service" if tirage < 0.25 else "voyageurs"
	return "voyageurs"


## Intervalle (s) entre deux entrées selon le type : travaux 20 min la nuit (estimé).
static func intervalle_entree_s(heure: float, dimanche: bool = false) -> float:
	var h := fposmod(heure, 24.0)
	if h >= 1.42 and h < 5.0:
		return 1200.0
	return intervalle_s(h, dimanche)


func intervalle_actuel() -> float:
	return intervalle_s(heure_h, jour == 7)


## Place les rames déjà en ligne au début du trajet, à quai, espacées selon l'intervalle :
## dans le sens du joueur, seulement devant lui (à plus de DISTANCE_MIN_JOUEUR).
func peupler(joueur: Dictionary) -> void:
	var espacement := intervalle_actuel() * V_COMMERCIALE
	for s in [1, -1]:
		var sens: int = s
		if not voies_actives[sens]:
			continue
		var reperes: Array[float] = []
		for st in ligne.stations:
			reperes.append(float(st["pk"]) + sens * (float(st.get("longueur_quai_m", 76.0)) * 0.5 - Trajet.MARGE_REPERE))
		reperes.sort_custom(func(x, y): return x * sens > y * sens) # du bout de la ligne vers le début
		var dernier := INF
		for pk in reperes:
			var devant_joueur := pk * sens - float(joueur.get("pk_tete", 0.0)) * sens
			if joueur.has("pk_tete") and sens == int(joueur["sens"]) and devant_joueur < DISTANCE_MIN_JOUEUR + spec.longueur_m:
				continue
			if dernier - pk * sens < espacement:
				continue
			var type := type_entree(heure_h, rng.randf())
			var r := ajouter_rame(sens, pk, type)
			if type == "voyageurs":
				r.mettre_a_quai(rng.randf_range(2.0, RameTrafic.temps_echange_s(heure_h, r.station_quai)))
			dernier = pk * sens
		_attente_entree[sens] = rng.randf_range(0.3, 1.0) * intervalle_actuel()
	signalisation.occuper(occupants(joueur))


func ajouter_rame(sens: int, pk_tete: float, type: String = "voyageurs") -> RameTrafic:
	_numero += 1
	var r := RameTrafic.new("rame_%d" % _numero, ligne, spec, sens, pk_tete, type)
	r.heure_h = heure_h
	# Rame hors service de la voie 1 : rentre à l'atelier d'Italie par le raccordement.
	if type == "hors_service" and sens > 0 and pk_tete < PK_ATELIER_ITALIE and ligne.longueur() > PK_ATELIER_ITALIE + 100.0:
		r.pk_sortie = PK_ATELIER_ITALIE
	rames.append(r)
	rame_ajoutee.emit(r)
	return r


func rame_par_id(id_rame: String) -> RameTrafic:
	for r in rames:
		if r.id == id_rame:
			return r
	return null


## Un pas de simulation du trafic, puis mise à jour des cantons (feux).
func avancer(dt: float, joueur: Dictionary) -> void:
	heure_h = fposmod(heure_h + dt / 3600.0, 24.0)
	var tous := occupants(joueur)
	for r in rames:
		r.heure_h = heure_h
		r.stations_fermees = stations_fermees
		if courant_coupe and r.etat != RameTrafic.Etat.QUAI:
			r.dyn.consigne_traction = 0.0
			r.dyn.consigne_frein = 1.0
			r.dyn.avancer(dt, 0.0)
			continue
		r.avancer(dt, signalisation, _distance_devant(r.sens, r.pk_tete(), r.id, tous))
	for r in rames.duplicate():
		if r.fini:
			rames.erase(r)
			rame_retiree.emit(r)
	_entrees(dt, joueur)
	signalisation.occuper(occupants(joueur))


func _entrees(dt: float, joueur: Dictionary) -> void:
	if courant_coupe:
		return
	for s in [1, -1]:
		var sens: int = s
		if not voies_actives[sens]:
			continue
		_attente_entree[sens] = float(_attente_entree[sens]) - dt
		if float(_attente_entree[sens]) > 0.0:
			continue
		var debut := 0.0 if sens > 0 else ligne.longueur()
		var pk := debut + sens * (spec.longueur_m + 2.0)
		var canton := signalisation.canton_a(sens, debut + sens * 1.0)
		var nb := rames.filter(func(r): return r.sens == sens).size()
		if canton < 0 or signalisation.canton_ferme(canton) or nb >= MAX_PAR_VOIE:
			continue # entrée retardée : le premier canton est occupé
		if _distance_devant(sens, pk, "", occupants(joueur)) < 60.0:
			continue
		var type := type_entree(heure_h, rng.randf())
		if type == "voyageurs" and not service_voyageurs(heure_h):
			type = "hors_service"
		ajouter_rame(sens, pk, type)
		_attente_entree[sens] = intervalle_entree_s(heure_h, jour == 7)


## Occupants des cantons : les rames du jeu et le joueur.
func occupants(joueur: Dictionary) -> Array:
	var liste: Array = []
	for r in rames:
		liste.append(r.occupant())
	if not joueur.is_empty():
		liste.append({"id": str(joueur.get("id", "joueur")), "sens": int(joueur["sens"]),
			"pk_tete": float(joueur["pk_tete"]), "longueur": float(joueur.get("longueur", spec.longueur_m))})
	return liste


## Distance de la tête (pk_tete) à la queue du premier occupant devant, sur la même voie.
func _distance_devant(sens: int, pk_tete: float, id_exclu: String, tous: Array) -> float:
	var a := pk_tete * sens
	var d := INF
	for o in tous:
		if int(o["sens"]) != sens or str(o["id"]) == id_exclu:
			continue
		var a_tete := float(o["pk_tete"]) * sens
		if a_tete > a:
			d = minf(d, a_tete - float(o["longueur"]) - a)
	return d


## Première rame du jeu devant le joueur, même sens : {rame, distance (tête joueur → queue)}.
func rame_devant(joueur: Dictionary) -> Dictionary:
	var sens := int(joueur["sens"])
	var a := float(joueur["pk_tete"]) * sens
	var meilleur: Dictionary = {}
	for r in rames:
		if r.sens != sens or r.pk_tete() * sens <= a:
			continue
		var d := r.pk_queue() * sens - a
		if meilleur.is_empty() or d < float(meilleur["distance"]):
			meilleur = {"rame": r, "distance": d}
	return meilleur


# ---------- Perturbations (scénarios) ----------

## Immobilise la première rame devant le joueur pendant `minutes` ; renvoie son id ("" si aucune).
func bloquer_rame_devant(joueur: Dictionary, minutes: float) -> String:
	var info := rame_devant(joueur)
	if info.is_empty():
		return ""
	var r: RameTrafic = info["rame"]
	bloquer_rame(r.id, minutes)
	return r.id


func bloquer_rame(id_rame: String, minutes: float) -> void:
	var r := rame_par_id(id_rame)
	if r == null:
		return
	r.bloquer(minutes * 60.0)
	annonce.emit("Information du PCC : une rame est immobilisée devant vous pour environ %d minutes. Respectez les signaux et attendez." % int(ceil(minutes)), PRIO_PCC, "pcc_trafic")


## Ferme (ou rouvre) une station : les rames du jeu la traversent sans s'arrêter, à 30 km/h.
func fermer_station(id_station: String, oui: bool = true) -> void:
	if oui:
		stations_fermees[id_station] = true
	else:
		stations_fermees.erase(id_station)


## Coupure du courant traction (perturbation) : les rames qui roulent freinent et
## s'immobilisent, les rames à quai y restent, aucune rame n'entre ; rétabli : tout repart.
func couper_courant(oui: bool) -> void:
	courant_coupe = oui


## État de toutes les rames pour le son (agent Son), la vue à pied (agent Piéton) et la
## télémétrie : voir RameTrafic.etat_public() et docs/contrats/trafic.md (§ État des rames).
func etat_rames() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for r in rames:
		liste.append(r.etat_public())
	return liste


## Rames à quai (ou qui y entrent) à une station donnée : pour les écrans du quai.
func rames_a_station(id_station: String) -> Array[RameTrafic]:
	var liste: Array[RameTrafic] = []
	for r in rames:
		if r.station_quai == id_station:
			liste.append(r)
	return liste
