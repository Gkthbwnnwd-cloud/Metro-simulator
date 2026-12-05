class_name RameTrafic
extends RefCounted
## Une rame gérée par le jeu (trafic de la ligne), avec la même dynamique que celle du
## joueur (TrainDynamics) et un conducteur automatique : respecte les limites de vitesse,
## les signaux fermés, la distance avec la rame de devant, et s'arrête au repère de chaque
## station : déverrouillage, ouverture des portes, échange des voyageurs (durée selon
## l'heure et la station), sonnerie, fermeture, départ. Sans affichage
## (voir trains/rame_exterieure.gd). Contrat : docs/contrats/trafic.md.
##
## Trois types : « voyageurs » (service normal), « hors_service » (rame vide qui rentre au
## garage ou à l'atelier d'Italie, ou en sort : ne s'arrête pas, girouette « HORS SERVICE »),
## « travaux » (train de travaux de nuit, jaune, 30 km/h au plus, ne s'arrête pas).

enum Etat { ROULE, QUAI, BLOQUEE }

const TEMPS_ARRET := 20.0 # s d'échange des voyageurs en journée (portes grandes ouvertes)
## Séquence des portes à quai (s), MP89 (estimé d'après vidéos : voir docs/ligne6/recherche_trafic.md).
const T_DEVERROUILLAGE := 1.0 # arrêt → début de l'ouverture
const T_OUVERTURE := 2.5
const T_SONNERIE := 2.0 # sonnerie avant la fermeture, portes encore ouvertes
const T_FERMETURE := 2.5
const T_DEPART := 1.5 # portes fermées → traction
const MARGE_SIGNAL := 6.0 # m : arrêt avant un signal fermé
const DISTANCE_SECURITE := 25.0 # m : arrêt derrière la queue de la rame de devant
const TOLERANCE_REPERE := 3.0 # m autour du repère : arrêt « en station »
const DECEL_VISEE := 0.75 # m/s² : décélération à partir de laquelle on freine pour s'arrêter
const HORIZON_LIMITES := 250.0
const KMH_TRAVAUX := 30.0 # train de travaux : marche lente (estimé)
const KMH_HS_EN_STATION := 40.0 # rame hors service qui traverse une station sans s'arrêter (estimé)
const TYPES: Array[String] = ["voyageurs", "hors_service", "travaux"]

var id := ""
var sens := 1
var ligne: LineData
var dyn: TrainDynamics
var longueur := 75.4
var pk_origine := 0.0 # pk de la tête quand dyn.position = 0
var etat: int = Etat.ROULE
var temps_quai := 0.0 # s restant avant la fin de l'échange des voyageurs (portes ouvertes)
var blocage_restant := 0.0
var fini := false # arrivée au bout de la ligne (ou à sa sortie) : à retirer
## Arrêts à desservir, dans l'ordre du sens : {pk (repère), nom, id, cote}.
var arrets: Array[Dictionary] = []
var indice_arret := 0
var stations_desservies: Array[String] = []
var type := "voyageurs"
## pk où la rame quitte la ligne (raccordement de l'atelier d'Italie) ; NAN : au bout.
var pk_sortie := NAN
## Heure du jeu (h, décimale) : durée d'échange des voyageurs (posée par Trafic).
var heure_h := 12.0
## Portes : 0 fermées … 1 grandes ouvertes ; côté du quai (« droite » / « gauche » dans le
## sens de marche) ; phase de la séquence (fermees, deverrouillage, ouverture, ouvertes,
## sonnerie, fermeture, depart).
var ouverture_portes := 0.0
var cote_portes := "droite"
var phase_portes := "fermees"
var _t_phase := 0.0
var _duree_echange := TEMPS_ARRET
var station_quai := "" # id de la station où la rame est à quai
## Stations fermées (colis suspect, partagé avec Trafic) : traversées sans arrêt à 30 km/h.
var stations_fermees: Dictionary = {}
const KMH_STATION_FERMEE := 30.0


func _init(p_id: String, p_ligne: LineData, spec: TrainSpec, p_sens: int, pk_tete_initial: float,
		p_type: String = "voyageurs") -> void:
	id = p_id
	ligne = p_ligne
	sens = p_sens
	type = p_type if TYPES.has(p_type) else "voyageurs"
	longueur = spec.longueur_m
	var charge := 0 if type != "voyageurs" else int(spec.voyageurs_charge_normale * 0.5)
	dyn = TrainDynamics.new(spec, charge)
	pk_origine = pk_tete_initial
	if type != "voyageurs":
		return # ni arrêts ni voyageurs
	var a_tete := pk_tete_initial * sens
	var cle_cote := "cote_quai_sens1" if sens > 0 else "cote_quai_sens2"
	for st in ligne.stations:
		var pk := float(st["pk"]) + float(sens) * (float(st.get("longueur_quai_m", 76.0)) * 0.5 - Trajet.MARGE_REPERE)
		if pk * sens > a_tete - TOLERANCE_REPERE:
			arrets.append({"pk": pk, "nom": str(st.get("nom", "")), "id": str(st.get("id", "")),
				"cote": str(st.get(cle_cote, "droite"))})
	arrets.sort_custom(func(x, y): return float(x["pk"]) * sens < float(y["pk"]) * sens)


## Durée d'échange des voyageurs (portes ouvertes, hors ouverture et sonnerie), en s, selon
## l'heure : pointe 30 s, journée 20 s, soir et nuit 15 s ; ×1,3 aux grandes stations
## (correspondances : Nation, Daumesnil, Bercy, Place d'Italie, Denfert-Rochereau). Estimé.
static func temps_echange_s(heure: float, id_station: String = "") -> float:
	var iv := Trafic.intervalle_s(heure)
	var t := 30.0 if iv <= 120.0 else (TEMPS_ARRET if iv <= 240.0 else 15.0)
	if ["nation", "daumesnil", "bercy", "place_d_italie", "denfert_rochereau"].has(id_station):
		t *= 1.3
	return roundf(t)


func pk_tete() -> float:
	return pk_origine + float(sens) * dyn.position


func pk_queue() -> float:
	return pk_tete() - float(sens) * longueur


func vitesse_kmh() -> float:
	return dyn.vitesse * 3.6


func hors_service() -> bool:
	return type == "hors_service"


func a_quai() -> bool:
	return etat == Etat.QUAI


func portes_ouvertes() -> bool:
	return ouverture_portes > 0.0


func occupant() -> Dictionary:
	return {"id": id, "sens": sens, "pk_tete": pk_tete(), "longueur": longueur}


## Met la rame à quai à son prochain arrêt (peuplement initial), portes ouvertes.
func mettre_a_quai(temps_restant: float) -> void:
	etat = Etat.QUAI
	temps_quai = temps_restant
	_duree_echange = maxf(temps_restant, _duree_echange)
	phase_portes = "ouvertes"
	ouverture_portes = 1.0
	_t_phase = 0.0
	if indice_arret < arrets.size():
		cote_portes = str(arrets[indice_arret]["cote"])
		station_quai = str(arrets[indice_arret]["id"])


## Immobilise la rame (perturbation) pendant `duree` secondes.
func bloquer(duree: float) -> void:
	etat = Etat.BLOQUEE
	blocage_restant = duree


## d_devant : distance de la tête à la queue de la rame (ou du joueur) devant, INF sinon.
func avancer(dt: float, signalisation: Signalisation, d_devant: float) -> void:
	var a := pk_tete() * sens
	var a_fin := ligne.longueur() if sens > 0 else 0.0
	if a >= a_fin * sens - 1.0 or (not is_nan(pk_sortie) and a >= pk_sortie * sens):
		fini = true
		return
	dyn.consigne_traction = 0.0
	dyn.consigne_frein = 0.0
	match etat:
		Etat.BLOQUEE:
			blocage_restant -= dt
			dyn.consigne_frein = 1.0
			if blocage_restant <= 0.0 and dyn.est_arrete():
				etat = Etat.ROULE
		Etat.QUAI:
			dyn.consigne_frein = 1.0
			_sequence_portes(dt, signalisation)
		_:
			_conduire(dt, signalisation, d_devant)
	dyn.avancer(dt, ligne.pente(pk_tete() - float(sens) * longueur * 0.5) * sens)


## Séquence à quai : déverrouillage, ouverture, échange (temps_quai), sonnerie, fermeture,
## départ (seulement signal ouvert devant).
func _sequence_portes(dt: float, signalisation: Signalisation) -> void:
	_t_phase += dt
	match phase_portes:
		"deverrouillage":
			if _t_phase >= T_DEVERROUILLAGE:
				_phase("ouverture")
		"ouverture":
			ouverture_portes = clampf(_t_phase / T_OUVERTURE, 0.0, 1.0)
			if _t_phase >= T_OUVERTURE:
				ouverture_portes = 1.0
				_phase("ouvertes")
		"ouvertes":
			temps_quai -= dt
			if temps_quai <= 0.0:
				_phase("sonnerie")
		"sonnerie":
			if _t_phase >= T_SONNERIE:
				_phase("fermeture")
		"fermeture":
			ouverture_portes = clampf(1.0 - _t_phase / T_FERMETURE, 0.0, 1.0)
			if _t_phase >= T_FERMETURE:
				ouverture_portes = 0.0
				_phase("depart")
		_: # "depart" (ou "fermees" : rame à quai sans échange)
			var sig := signalisation.signal_ferme_devant(sens, pk_tete(), 40.0)
			if _t_phase >= T_DEPART and sig.is_empty():
				_arret_suivant()
				etat = Etat.ROULE
				_phase("fermees")
				station_quai = ""


func _phase(p: String) -> void:
	phase_portes = p
	_t_phase = 0.0


func _arret_suivant() -> void:
	if indice_arret < arrets.size():
		stations_desservies.append(str(arrets[indice_arret]["nom"]))
	indice_arret += 1


## Distance (m) jusqu'au prochain point d'arrêt obligatoire, et vrai si c'est un repère.
func _point_arret(signalisation: Signalisation, d_devant: float) -> Array:
	var a := pk_tete() * sens
	var d := INF
	var station := false
	while indice_arret < arrets.size():
		var ds := float(arrets[indice_arret]["pk"]) * sens - a
		if ds < -TOLERANCE_REPERE * 2.0 or stations_fermees.has(str(arrets[indice_arret]["id"])):
			indice_arret += 1 # repère dépassé (on ne recule pas) ou station fermée
			continue
		d = ds
		station = true
		break
	var sig := signalisation.signal_ferme_devant(sens, pk_tete(), 600.0)
	if not sig.is_empty() and float(sig["distance"]) - MARGE_SIGNAL < d:
		d = float(sig["distance"]) - MARGE_SIGNAL
		station = false
	if d_devant - DISTANCE_SECURITE < d:
		d = d_devant - DISTANCE_SECURITE
		station = false
	return [d, station]


func _conduire(_dt: float, signalisation: Signalisation, d_devant: float) -> void:
	var v := dyn.vitesse
	var pa := _point_arret(signalisation, d_devant)
	var d: float = pa[0]
	var station: bool = pa[1]
	if dyn.est_arrete() and station and absf(d) <= TOLERANCE_REPERE:
		_arrivee_a_quai()
		dyn.consigne_frein = 1.0
		return
	var a_req := v * v / (2.0 * maxf(d - 0.3, 0.05))
	var v_lim := _limite_kmh() / 3.6
	var a_baisse := _decel_baisse()
	if d < 0.3:
		dyn.consigne_frein = 1.0
	elif a_req > DECEL_VISEE or (a_req > 0.3 and dyn.effort_frein > 0.05):
		dyn.consigne_frein = clampf(a_req * 1.25 / dyn.spec.freinage_service_max, 0.1, 1.0)
	elif a_baisse > 0.6:
		dyn.consigne_frein = clampf(a_baisse * 1.2 / dyn.spec.freinage_service_max, 0.1, 1.0)
	elif v > v_lim - 0.5:
		dyn.consigne_frein = 0.25
	elif v < v_lim - 1.5:
		dyn.consigne_traction = 1.0 if d > 40.0 else 0.33


func _arrivee_a_quai() -> void:
	etat = Etat.QUAI
	var arret: Dictionary = arrets[indice_arret]
	cote_portes = str(arret["cote"])
	station_quai = str(arret["id"])
	temps_quai = temps_echange_s(heure_h, station_quai)
	_duree_echange = temps_quai
	_phase("deverrouillage")


## Durée totale prévue d'un arrêt à quai (s) : séquence des portes comprise.
func duree_arret_prevue() -> float:
	return T_DEVERROUILLAGE + T_OUVERTURE + _duree_echange + T_SONNERIE + T_FERMETURE + T_DEPART


## Limite la plus basse sous toute la longueur de la rame (type de rame compris).
func _limite_kmh() -> float:
	var mini := INF
	var x := 0.0
	while x <= longueur:
		mini = minf(mini, _limite_pk(pk_tete() - float(sens) * x))
		x += 10.0
	return mini


func _limite_pk(pk: float) -> float:
	var l := ligne.limite_kmh(pk)
	if type == "travaux":
		l = minf(l, KMH_TRAVAUX)
	elif type == "hors_service" and _en_station(pk):
		l = minf(l, KMH_HS_EN_STATION)
	if not stations_fermees.is_empty() and stations_fermees.has(_station_a(pk)):
		l = minf(l, KMH_STATION_FERMEE)
	return l


func _station_a(pk: float) -> String:
	for st in ligne.stations:
		if absf(pk - float(st["pk"])) <= float(st.get("longueur_quai_m", 76.0)) * 0.5 + 5.0:
			return str(st.get("id", ""))
	return ""


func _en_station(pk: float) -> bool:
	for st in ligne.stations:
		if absf(pk - float(st["pk"])) <= float(st.get("longueur_quai_m", 76.0)) * 0.5 + 5.0:
			return true
	return false


## Décélération nécessaire pour atteindre la prochaine limitation plus basse.
func _decel_baisse() -> float:
	var v := dyn.vitesse
	var besoin := 0.0
	var x := 10.0
	while x <= HORIZON_LIMITES:
		var l := _limite_pk(pk_tete() + float(sens) * x) / 3.6
		if l < v:
			besoin = maxf(besoin, (v * v - l * l) / (2.0 * maxf(x - 5.0, 1.0)))
		x += 10.0
	return besoin


## Pour la télémétrie et les tests.
func etat_texte() -> String:
	return ["roule", "quai", "bloquee"][etat]


## État public de la rame (son, vue à pied, télémétrie) : voir docs/contrats/trafic.md.
func etat_public() -> Dictionary:
	return {"id": id, "type": type, "sens": sens, "voie": 1 if sens > 0 else 2,
		"pk_tete": pk_tete(), "pk_queue": pk_queue(), "longueur": longueur,
		"vitesse_ms": dyn.vitesse, "vitesse_kmh": vitesse_kmh(), "etat": etat_texte(),
		"a_quai": a_quai(), "station": station_quai, "portes": phase_portes,
		"portes_ouvertes": portes_ouvertes(), "ouverture_portes": ouverture_portes,
		"cote_portes": cote_portes, "hors_service": hors_service(), "travaux": type == "travaux",
		"voyageurs": type == "voyageurs", "phares": true, "feux_arriere": true}
