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


func _init(p_ligne: LineData, p_signalisation: Signalisation, p_spec: TrainSpec) -> void:
	ligne = p_ligne
	signalisation = p_signalisation
	spec = p_spec


## Intervalle entre deux rames (s) : pointe 7 h–9 h 30 et 17 h–19 h 30 = 2 min,
## journée (5 h 30–7 h, 9 h 30–17 h) = 4 min, soir et nuit = 6 min ; dimanche : +50 %.
static func intervalle_s(heure: float, dimanche: bool = false) -> float:
	var h := fposmod(heure, 24.0)
	var base := 360.0
	if (h >= 7.0 and h < 9.5) or (h >= 17.0 and h < 19.5):
		base = 120.0
	elif h >= 5.5 and h < 17.0:
		base = 240.0
	return base * (1.5 if dimanche else 1.0)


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
			var r := ajouter_rame(sens, pk)
			r.mettre_a_quai(rng.randf_range(2.0, RameTrafic.TEMPS_ARRET))
			dernier = pk * sens
		_attente_entree[sens] = rng.randf_range(0.3, 1.0) * intervalle_actuel()
	signalisation.occuper(occupants(joueur))


func ajouter_rame(sens: int, pk_tete: float) -> RameTrafic:
	_numero += 1
	var r := RameTrafic.new("rame_%d" % _numero, ligne, spec, sens, pk_tete)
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
		r.avancer(dt, signalisation, _distance_devant(r.sens, r.pk_tete(), r.id, tous))
	for r in rames.duplicate():
		if r.fini:
			rames.erase(r)
			rame_retiree.emit(r)
	_entrees(dt, joueur)
	signalisation.occuper(occupants(joueur))


func _entrees(dt: float, joueur: Dictionary) -> void:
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
		ajouter_rame(sens, pk)
		_attente_entree[sens] = intervalle_actuel()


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


## Pour la télémétrie et l'affichage : [{id, sens, pk_tete, vitesse_kmh, etat}].
func etat_rames() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for r in rames:
		liste.append({"id": r.id, "sens": r.sens, "pk_tete": r.pk_tete(), "vitesse_kmh": r.vitesse_kmh(), "etat": r.etat_texte()})
	return liste
