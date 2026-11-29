class_name RameTrafic
extends RefCounted
## Une rame gérée par le jeu (trafic de la ligne), avec la même dynamique que celle du
## joueur (TrainDynamics) et un conducteur automatique : respecte les limites de vitesse,
## les signaux fermés, la distance avec la rame de devant, et s'arrête au repère de chaque
## station pendant TEMPS_ARRET secondes. Sans affichage (voir trains/rame_exterieure.gd).

enum Etat { ROULE, QUAI, BLOQUEE }

const TEMPS_ARRET := 20.0 # s portes ouvertes en station
const MARGE_SIGNAL := 6.0 # m : arrêt avant un signal fermé
const DISTANCE_SECURITE := 25.0 # m : arrêt derrière la queue de la rame de devant
const TOLERANCE_REPERE := 3.0 # m autour du repère : arrêt « en station »
const DECEL_VISEE := 0.75 # m/s² : décélération à partir de laquelle on freine pour s'arrêter
const HORIZON_LIMITES := 250.0

var id := ""
var sens := 1
var ligne: LineData
var dyn: TrainDynamics
var longueur := 75.4
var pk_origine := 0.0 # pk de la tête quand dyn.position = 0
var etat: int = Etat.ROULE
var temps_quai := 0.0
var blocage_restant := 0.0
var fini := false # arrivée au bout de la ligne : à retirer
## Arrêts à desservir, dans l'ordre du sens : {pk (repère), nom}.
var arrets: Array[Dictionary] = []
var indice_arret := 0
var stations_desservies: Array[String] = []


func _init(p_id: String, p_ligne: LineData, spec: TrainSpec, p_sens: int, pk_tete_initial: float) -> void:
	id = p_id
	ligne = p_ligne
	sens = p_sens
	longueur = spec.longueur_m
	dyn = TrainDynamics.new(spec, int(spec.voyageurs_charge_normale * 0.5))
	pk_origine = pk_tete_initial
	var a_tete := pk_tete_initial * sens
	for st in ligne.stations:
		var pk := float(st["pk"]) + float(sens) * (float(st.get("longueur_quai_m", 76.0)) * 0.5 - Trajet.MARGE_REPERE)
		if pk * sens > a_tete - TOLERANCE_REPERE:
			arrets.append({"pk": pk, "nom": str(st.get("nom", ""))})
	arrets.sort_custom(func(x, y): return float(x["pk"]) * sens < float(y["pk"]) * sens)


func pk_tete() -> float:
	return pk_origine + float(sens) * dyn.position


func pk_queue() -> float:
	return pk_tete() - float(sens) * longueur


func vitesse_kmh() -> float:
	return dyn.vitesse * 3.6


func occupant() -> Dictionary:
	return {"id": id, "sens": sens, "pk_tete": pk_tete(), "longueur": longueur}


## Met la rame à quai à son prochain arrêt (peuplement initial), portes ouvertes.
func mettre_a_quai(temps_restant: float) -> void:
	etat = Etat.QUAI
	temps_quai = temps_restant


## Immobilise la rame (perturbation) pendant `duree` secondes.
func bloquer(duree: float) -> void:
	etat = Etat.BLOQUEE
	blocage_restant = duree


## d_devant : distance de la tête à la queue de la rame (ou du joueur) devant, INF sinon.
func avancer(dt: float, signalisation: Signalisation, d_devant: float) -> void:
	var a := pk_tete() * sens
	var a_fin := ligne.longueur() if sens > 0 else 0.0
	if a >= a_fin * sens - 1.0:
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
			temps_quai -= dt
			var sig := signalisation.signal_ferme_devant(sens, pk_tete(), 40.0)
			if temps_quai <= 0.0 and sig.is_empty():
				_arret_suivant()
				etat = Etat.ROULE
		_:
			_conduire(dt, signalisation, d_devant)
	dyn.avancer(dt, ligne.pente(pk_tete() - float(sens) * longueur * 0.5) * sens)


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
		if ds < -TOLERANCE_REPERE * 2.0:
			indice_arret += 1 # repère dépassé : on ne recule pas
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
		etat = Etat.QUAI
		temps_quai = TEMPS_ARRET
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


## Limite la plus basse sous toute la longueur de la rame.
func _limite_kmh() -> float:
	var mini := INF
	var x := 0.0
	while x <= longueur:
		mini = minf(mini, ligne.limite_kmh(pk_tete() - float(sens) * x))
		x += 10.0
	return mini


## Décélération nécessaire pour atteindre la prochaine limitation plus basse.
func _decel_baisse() -> float:
	var v := dyn.vitesse
	var besoin := 0.0
	var x := 10.0
	while x <= HORIZON_LIMITES:
		var l := ligne.limite_kmh(pk_tete() + float(sens) * x) / 3.6
		if l < v:
			besoin = maxf(besoin, (v * v - l * l) / (2.0 * maxf(x - 5.0, 1.0)))
		x += 10.0
	return besoin


## Pour la télémétrie et les tests.
func etat_texte() -> String:
	return ["roule", "quai", "bloquee"][etat]
