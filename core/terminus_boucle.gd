class_name TerminusBoucle
extends RefCounted
## Boucle de retournement de Nation (réglage retournement_nation = "boucle"), simplifiée.
## La rame vide fait le tour en marche à vue (VITESSE_KMH au plus), conduite automatique,
## puis revient au quai de départ (voie 1) de la même station.
##
## Longueur : d'après "boucle_nation" de data/lines/M6.json (voies OSM) = voie qui part du
## quai d'arrivée + la plus courte des deux voies de la boucle + voie qui arrive au quai de
## départ (40 + 569 + 41 ≈ 650 m). L'itinéraire réel n'est pas reconstituable sans erreur
## depuis OSM (voir sa « remarque ») : la boucle n'est pas dessinée en 3D, la vue reste
## celle du quai ; le temps passe ACCELERATION_TEMPS fois plus vite à l'écran, mais
## l'horloge du jeu avance du temps réel de la boucle (≈ 2 min 36 s), pour la ponctualité.
## Sons : joints de rail tous les PAS_JOINTS m, double coup sur les deux aiguilles.

const VITESSE_KMH := 15.0
const ACCELERATION_TEMPS := 4.0
const LONGUEUR_DEFAUT := 650.0
const PAS_JOINTS := 30.0

var s: SessionConduite
var sur_fin: Callable # Callable : pas de référence forte vers le Terminus
var longueur := LONGUEUR_DEFAUT
var aiguilles_m: Array[float] = [40.0, LONGUEUR_DEFAUT - 41.0] # depuis le quai d'arrivée
var en_cours := false
var parcouru := 0.0
var _prochain_joint := 0.0
var _aiguilles_dites: Array[float] = []
var _mi_dit := false


## Longueur et aiguilles d'après le champ "boucle_nation" de la ligne ({} : valeurs par défaut).
func configurer(bn: Dictionary) -> void:
	var voies: Array = bn.get("voies", [])
	var entree := 0.0
	var sortie := 0.0
	var tour := INF
	for v in voies:
		if typeof(v) != TYPE_DICTIONARY:
			continue
		var l := float((v as Dictionary).get("longueur_m", 0.0))
		var de := str(((v as Dictionary).get("debut", {}) as Dictionary).get("relie", ""))
		var vers := str(((v as Dictionary).get("fin", {}) as Dictionary).get("relie", ""))
		if de.begins_with("quai d'arrivée"):
			entree = l
		elif vers.begins_with("quai de départ"):
			sortie = l
		elif l > 0.0:
			tour = minf(tour, l)
	if entree > 0.0 and sortie > 0.0 and tour < INF:
		longueur = entree + tour + sortie
		aiguilles_m.assign([entree, entree + tour])


func vitesse_kmh() -> float:
	return VITESSE_KMH if en_cours else 0.0


func partir() -> void:
	if en_cours:
		return
	en_cours = true
	parcouru = 0.0
	_prochain_joint = PAS_JOINTS
	_aiguilles_dites.clear()
	_mi_dit = false
	s.cabine_active = false # conduite automatique, rame vide
	s.dire("Marche à vue dans la boucle de Nation, %d kilomètres heure au plus. Aucun voyageur à bord. La boucle fait %d mètres." % [int(VITESSE_KMH), int(round(longueur))], SessionConduite.PRIO_GUIDAGE, "terminus")
	s.son.emit("chuintement_air")


func avancer(dt: float) -> void:
	if not en_cours:
		return
	var d := VITESSE_KMH / 3.6 * dt * ACCELERATION_TEMPS
	parcouru += d
	# L'horloge avance du temps réel de la boucle (session.avancer a déjà compté dt).
	s.temps_total += dt * (ACCELERATION_TEMPS - 1.0)
	s.heure_jeu_s = fposmod(s.heure_jeu_s + dt * (ACCELERATION_TEMPS - 1.0), 86400.0)
	if parcouru >= _prochain_joint:
		_prochain_joint += PAS_JOINTS
		s.son.emit("joint_rail")
	for a in aiguilles_m:
		if parcouru >= a and not _aiguilles_dites.has(a):
			_aiguilles_dites.append(a)
			s.son.emit("joint_rail")
			s.son.emit("joint_rail")
			s.dire("Passage sur l'aiguille de la boucle.", SessionConduite.PRIO_GUIDAGE, "boucle")
	if not _mi_dit and parcouru >= longueur * 0.5:
		_mi_dit = true
		s.dire("Mi-boucle. Encore %d mètres." % int(round(longueur * 0.5)), SessionConduite.PRIO_GUIDAGE, "boucle")
	if parcouru >= longueur:
		en_cours = false
		s.son.emit("frein_fin_arret")
		if sur_fin.is_valid():
			sur_fin.call()
