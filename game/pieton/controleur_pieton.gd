class_name ControleurPieton
extends RefCounted
## Le conducteur à pied (docs/contrats/pieton.md) : position dans le repère de ligne
## (GeometriePieton), regard (cap, tangage), marche à 1,4 m/s (course à 3 m/s, joystick
## poussé au bord) avec collisions simples :
## murs, bouts de quai, caisse de la rame (on n'y entre que par une porte ouverte),
## marches d'escalier (≤ 25 cm), pas de chute d'un escalier. Le passage du quai à la voie
## est soumis à `juge_descente` (DangersPieton) : aucun mur invisible au bord du quai.
## Sans nœud : testable.

signal pas(sol: String) # un pas posé : "quai", "escalier", "voie", "rame"
signal lieu_change(lieu: String)
signal bute(raison: String) # "mur", "bout_quai", "rame", "paroi", "cabine", "marche", "loin"

const VITESSE := 1.4 # m/s : marche normale (piéton adulte, ≈ 5 km/h)
const VITESSE_COURSE := 3.0 # m/s : petite course (joystick poussé jusqu'au bord)
## Poussée « course » : le joystick renvoie jusqu'à POUSSEE_COURSE (> 1) quand le pouce
## est tout au bord ; 1 = pleine marche (clavier, marche automatique, VoiceOver).
const POUSSEE_COURSE := 1.5
const LONGUEUR_PAS := 0.74 # m : foulée à 1,4 m/s (cadence ≈ 1,9 pas/s, 110-118 pas/min mesurés)
const HAUTEUR_YEUX := 1.65
const RAYON := 0.25
const MARCHE_MAX := 0.25 # m : plus haut, c'est un mur (sauf pour remonter sur le quai)
const CHUTE_MAX := 0.5 # m : plus bas, on ne descend pas (sauf du quai vers la voie)
const DUREE_REMONTEE := 0.8 # s à pousser contre le quai pour y remonter
const DISTANCE_MAX := 250.0 # m autour de la rame
const TANGAGE_MAX := 1.45 # rad : on regarde partout, limité seulement près de la verticale

var geo: GeometriePieton
var pk := 0.0
var x := 0.0
var y := GeometriePieton.Y_QUAI # hauteur du sol sous les pieds
var cap := 0.0 # rad autour de la verticale (repère du monde) : 0 = regard vers -Z
var tangage := 0.0
var lieu := "quai"
var dans_rame := false
var assis := false # sur un siège de quai : on ne marche pas (pousser le joystick relève)
## Appelé quand le piéton va passer du quai à la voie : vrai = il descend.
var juge_descente: Callable = func() -> bool: return true
var vitesse := 0.0 # m/s réellement parcourus au dernier pas de temps
var cap_marche := 0.0 # direction de la marche (repère du monde, comme cap)
var _distance_pas := 0.0
var _pousse := 0.0
var _dt := 0.0
var _pousse_comptee := false # une seule fois par pas de temps


func _init(p_geo: GeometriePieton) -> void:
	geo = p_geo


## Pose le piéton en (pk, x), au sol (ou dans la rame), regard le long de la ligne.
func placer(p_pk: float, p_x: float, p_dans_rame: bool = false, vers_pk_croissants: bool = true) -> void:
	pk = p_pk
	x = p_x
	dans_rame = p_dans_rame
	var t := geo.ligne.tangente(pk) * (1.0 if vers_pk_croissants else -1.0)
	cap = atan2(-t.x, -t.z)
	tangage = 0.0
	_pousse = 0.0
	assis = false
	if dans_rame:
		y = GeometriePieton.Y_PLANCHER
		_changer_lieu("rame")
	else:
		var s := geo.sol(pk, x)
		y = float(s["y"])
		_changer_lieu(str(s["type"]))


func avant() -> Vector3:
	return Vector3(-sin(cap), 0.0, -cos(cap))


func droite() -> Vector3:
	return Vector3(cos(cap), 0.0, -sin(cap))


func pieds() -> Vector3:
	return geo.position_monde(pk, x, y)


func yeux() -> Vector3:
	return pieds() + Vector3.UP * (BancsStation.HAUTEUR_YEUX_ASSIS if assis else HAUTEUR_YEUX)


## S'asseoir sur un siège de quai (BancsStation) : regard vers la voie, plus de marche.
func s_asseoir(siege: Dictionary) -> void:
	pk = float(siege["pk"])
	x = float(siege["x"])
	var d := geo.ligne.droite(pk) * float(siege["face"])
	cap = atan2(-d.x, -d.z)
	tangage = 0.0
	assis = true


func se_lever() -> void:
	assis = false


func tourner(d_cap: float, d_tangage: float) -> void:
	cap = wrapf(cap + d_cap, -PI, PI)
	tangage = clampf(tangage + d_tangage, -TANGAGE_MAX, TANGAGE_MAX)


## Vitesse (m/s) voulue pour une poussée m (0..POUSSEE_COURSE) : départ immédiat, pleine
## marche dès la moitié de la course du joystick, course au-delà de 1 (pouce au bord).
static func vitesse_voulue(m: float) -> float:
	if m < 0.04:
		return 0.0
	if m < 0.5:
		return VITESSE * (0.45 + 0.55 * m / 0.5)
	if m <= 1.0:
		return VITESSE
	return lerpf(VITESSE, VITESSE_COURSE, clampf((m - 1.0) / (POUSSEE_COURSE - 1.0), 0.0, 1.0))


## Longueur d'un pas (m) à la vitesse v : la cadence (v / foulée) vaut ≈ 1,8 pas/s en
## marche, ≈ 2,6 pas/s en course, moins quand on avance doucement.
static func foulee(v: float) -> float:
	if v <= VITESSE:
		return lerpf(0.5, LONGUEUR_PAS, clampf(v / VITESSE, 0.0, 1.0))
	return lerpf(LONGUEUR_PAS, 1.15, clampf((v - VITESSE) / (VITESSE_COURSE - VITESSE), 0.0, 1.0))


## Pas par seconde à la vitesse v.
static func cadence(v: float) -> float:
	return v / foulee(v) if v > 0.0 else 0.0


## Marche : avant / cote dans [-1, 1] (joystick), dt en s. Renvoie la distance parcourue.
## Un pas (signal) est posé tous les foulee(v) m réellement parcourus : aucun à l'arrêt ni
## contre un mur, cadence liée à la vitesse.
func marcher(p_avant: float, p_cote: float, dt: float) -> float:
	_dt = dt
	_pousse_comptee = false
	var v := Vector2(p_cote, p_avant)
	if v.length() > POUSSEE_COURSE:
		v = v.normalized() * POUSSEE_COURSE
	var voulue := vitesse_voulue(v.length())
	if voulue <= 0.0 or assis:
		_pousse = 0.0
		vitesse = 0.0
		_distance_pas = LONGUEUR_PAS * 0.55 # au départ, le premier pas vient vite
		return 0.0
	var dw := (avant() * v.y + droite() * v.x).normalized() * voulue * dt
	cap_marche = atan2(-dw.x, -dw.z)
	var d := geo.vers_ligne(pk, dw)
	var depart := Vector2(pk, x)
	if not _essayer(pk + d.x, x + d.y):
		if not (absf(d.x) > 0.001 and _essayer(pk + d.x, x)):
			if absf(d.y) > 0.001:
				_essayer(pk, x + d.y)
	var fait := Vector2(pk, x).distance_to(depart)
	vitesse = fait / dt if dt > 0.0 else 0.0
	_distance_pas += fait
	var f := foulee(maxf(vitesse, 0.3))
	if _distance_pas >= f:
		_distance_pas = fmod(_distance_pas, f)
		pas.emit(lieu)
	return fait


func _essayer(npk: float, nx: float) -> bool:
	if dans_rame:
		return _essayer_dedans(npk, nx)
	var r := geo.rame
	if absf(r.depuis_tete(npk) - r.longueur * 0.5) > DISTANCE_MAX:
		return _refus("loin")
	if geo.bloque_par_mur(npk, nx, RAYON):
		return _refus("mur")
	if lieu != "voie" and geo.passe_bout_de_quai(pk, npk):
		return _refus("bout_quai")
	if r.dans_caisse(npk, nx, RAYON):
		return _monter(npk, nx)
	var s := geo.sol(npk, nx)
	var ny: float = s["y"]
	if ny - y > MARCHE_MAX:
		if lieu == "voie" and str(s["type"]) != "voie":
			return _remonter(npk, nx, ny)
		return _refus("marche")
	if y - ny > CHUTE_MAX:
		if str(s["type"]) != "voie":
			return _refus("chute")
		if not juge_descente.call():
			return false
	_valider(npk, nx, ny)
	return true


## Contre la caisse : on monte par une porte ouverte (depuis le quai), sinon on bute.
func _monter(npk: float, nx: float) -> bool:
	var r := geo.rame
	var e := r.ecart_rame(npk, nx)
	var ouverte := r.cote_ouvert != 0 and int(signf(e)) == r.cote_ouvert
	if ouverte and r.devant_porte(npk, RAYON) and lieu != "voie":
		dans_rame = true
		_valider(npk, nx, GeometriePieton.Y_PLANCHER)
		return true
	return _refus("rame")


## Dans la salle : parois, cloisons des cabines, sortie par une porte ouverte.
func _essayer_dedans(npk: float, nx: float) -> bool:
	var r := geo.rame
	var u := r.depuis_tete(npk)
	if u < EmpriseRame.LONG_CABINE + RAYON or u > r.longueur - EmpriseRame.LONG_CABINE - RAYON:
		return _refus("cabine")
	var e := r.ecart_rame(npk, nx)
	if absf(e) <= EmpriseRame.DEMI_INTERIEUR - RAYON:
		_valider(npk, nx, GeometriePieton.Y_PLANCHER)
		return true
	var ouverte := r.cote_ouvert != 0 and int(signf(e)) == r.cote_ouvert
	if not (ouverte and r.devant_porte(npk, RAYON)):
		return _refus("paroi")
	if absf(e) <= EmpriseRame.DEMI_CAISSE + RAYON:
		_valider(npk, nx, GeometriePieton.Y_PLANCHER) # dans l'embrasure
		return true
	var s := geo.sol(npk, nx)
	if str(s["type"]) == "voie":
		return _refus("lacune") # pas de quai de ce côté
	dans_rame = false
	_valider(npk, nx, float(s["y"]))
	return true


## Sur la voie, pousser contre le quai pendant DUREE_REMONTEE s fait remonter.
func _remonter(npk: float, nx: float, ny: float) -> bool:
	if not _pousse_comptee:
		_pousse_comptee = true
		_pousse += _dt
	if _pousse < DUREE_REMONTEE:
		return false
	_pousse = 0.0
	_valider(npk, nx, ny)
	return true


func _valider(npk: float, nx: float, ny: float) -> void:
	pk = npk
	x = nx
	y = ny
	if dans_rame:
		_changer_lieu("rame")
	else:
		_changer_lieu(str(geo.sol(pk, x)["type"]))


func _refus(raison: String) -> bool:
	bute.emit(raison)
	return false


func _changer_lieu(l: String) -> void:
	if l != lieu:
		lieu = l
		lieu_change.emit(l)


## Remet le piéton sur le quai le plus proche (après une chute évitée de justesse).
func remonter_sur_quai() -> void:
	var meilleur := Vector2(pk, x)
	var d_min := INF
	for b in geo.bords(pk):
		var xb: float = (b as Array)[0]
		var vers_quai: float = -float((b as Array)[1])
		var cx := xb + vers_quai * 0.9
		if absf(cx - x) < d_min and str(geo.sol(pk, cx)["type"]) != "voie":
			d_min = absf(cx - x)
			meilleur = Vector2(pk, cx)
	var garde := cap
	placer(meilleur.x, meilleur.y, false)
	cap = garde


## Direction et distance d'un point (pk, x) vu du piéton : {"distance", "angle"} (angle en
## rad : 0 devant, > 0 à droite).
func relatif(cible_pk: float, cible_x: float) -> Dictionary:
	var v := geo.position_monde(cible_pk, cible_x, y) - pieds()
	v.y = 0.0
	var angle := atan2(v.dot(droite()), v.dot(avant()))
	return {"distance": v.length(), "angle": angle}
