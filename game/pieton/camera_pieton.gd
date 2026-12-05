class_name CameraPieton
extends Camera3D
## Caméra du conducteur à pied. Par défaut, vue à la 3e personne « façon jeu » : la caméra
## suit le petit personnage (PersonnagePieton) par derrière et un peu au-dessus, regard
## réglé au doigt (cap = autour de la verticale, tangage = plonger / relever). Elle ne
## traverse jamais un mur, une rame ou la voûte : elle se rapproche aussitôt du personnage
## (lancer de points dans la géométrie simple, GeometriePieton) puis recule doucement quand
## la place revient. Vue à la 1re personne (yeux à 1,65 m) au choix : `premiere_personne`.
## Champ horizontal de 65° en paysage (comme la cabine), 60° vertical en portrait.

const FOV_HORIZONTAL := 65.0
const FOV_PORTRAIT := 60.0
const FOV_TROISIEME := 80.0 # 3e personne : champ plus large, le personnage reste petit à l'écran
const BALANCEMENT := 0.025 # m (1re personne)
const LISSAGE_HAUTEUR := 10.0 # 1/s
## 3e personne : distance au pivot (épaules), hauteur du pivot au-dessus des pieds, plongée
## de base (rad, ajoutée au tangage du doigt), marge aux obstacles.
const DISTANCE := 4.0 # m : personnage bien visible (≈ la moitié de la hauteur de l'écran)
const DISTANCE_TETE := 1.0 # m : en dessous, la caméra passe dans la tête (personnage caché)
const DISTANCE_MIN := 0.0 # tout contre un obstacle : vue depuis la tête (personnage caché), jamais dans la caisse
const H_PIVOT := 1.45
const PLONGEE := 0.17 # rad : caméra à ≈ 2,1 m au-dessus des pieds, sous les luminaires
const MARGE := 0.25
const RETOUR := 3.0 # 1/s : vitesse de recul quand la place revient (le rapprochement est immédiat)
const PAS_RAYON := 0.15 # m entre deux points testés
## Derrière le personnage bouché (rame à quai, mur) : la caméra monte et plonge davantage
## plutôt que de se coller à la tête (le personnage reste visible, vu d'un peu au-dessus).
const PLONGEES_EXTRA := [0.0, 0.35, 0.7]
const DISTANCE_CONFORT := 2.2 # m : en dessous, on essaie de monter
const LISSAGE_PLONGEE := 6.0 # 1/s

static var premiere_personne := false # réglage de la vue (bouton Vue de l'écran à pied)

var secousses := true
var distance_actuelle := DISTANCE
## Rames du trafic (LiaisonsPieton.rames) : obstacles pour la caméra.
var rames: Array = []
var _y := 0.0
var _phase := 0.0
var _pret := false
var plongee_extra := 0.0


func _init() -> void:
	name = "CameraPieton"
	near = 0.05
	far = 400.0
	current = false


func suivre(c: ControleurPieton, distance_marchee: float, delta: float) -> void:
	_ajuster_champ()
	var tf := calculer(c, distance_marchee, delta)
	if is_inside_tree() and get_parent() is Node3D:
		global_transform = tf
	else:
		transform = tf


## Transformation de la caméra (repère du monde) pour le piéton c.
func calculer(c: ControleurPieton, distance_marchee: float, delta: float) -> Transform3D:
	var p := c.pieds() + Vector3.UP * (H_PIVOT if not premiere_personne else (BancsStation.HAUTEUR_YEUX_ASSIS if c.assis else ControleurPieton.HAUTEUR_YEUX))
	if not _pret or delta <= 0.0:
		_y = p.y
	else:
		_y = lerpf(_y, p.y, 1.0 - exp(-delta * LISSAGE_HAUTEUR))
	var pivot := Vector3(p.x, _y, p.z)
	if premiere_personne:
		_pret = true
		var bal := 0.0
		if secousses and distance_marchee > 0.0:
			_phase += distance_marchee / ControleurPieton.foulee(maxf(c.vitesse, 0.3)) * PI
			bal = absf(sin(_phase)) * BALANCEMENT - BALANCEMENT * 0.5
		var base := Basis(Vector3.UP, c.cap) * Basis(Vector3.RIGHT, c.tangage)
		return Transform3D(base, pivot + Vector3.UP * bal)
	var voulu := plongee_voulue(c, pivot)
	if not _pret or delta <= 0.0:
		plongee_extra = voulu
	else:
		plongee_extra = lerpf(plongee_extra, voulu, 1.0 - exp(-delta * LISSAGE_PLONGEE))
	var base3 := _base(c, plongee_extra)
	var arriere := base3.z # la caméra regarde vers -z : elle se place vers +z
	var libre := distance_libre(c, pivot, arriere, DISTANCE)
	if libre < DISTANCE_TETE:
		libre = 0.0 # trop serré : vue depuis la tête plutôt que la nuque en gros plan
	if not _pret or delta <= 0.0 or libre < distance_actuelle:
		distance_actuelle = libre
	else:
		distance_actuelle = lerpf(distance_actuelle, libre, 1.0 - exp(-delta * RETOUR))
	_pret = true
	return Transform3D(base3, pivot + arriere * distance_actuelle)


func _base(c: ControleurPieton, extra: float) -> Basis:
	var tangage := clampf(c.tangage - PLONGEE - extra, -1.2, 0.6)
	return Basis(Vector3.UP, c.cap) * Basis(Vector3.RIGHT, tangage)


## Plongée supplémentaire voulue : la plus petite qui laisse DISTANCE_CONFORT derrière le
## personnage, sinon celle qui laisse le plus de place.
func plongee_voulue(c: ControleurPieton, pivot: Vector3) -> float:
	var meilleure := 0.0
	var d_max := -1.0
	for e in PLONGEES_EXTRA:
		var d := distance_libre(c, pivot, _base(c, float(e)).z, DISTANCE)
		if d >= DISTANCE_CONFORT:
			return float(e)
		if d > d_max + 0.3:
			d_max = d
			meilleure = float(e)
	return meilleure


## Plus grande distance (≤ maxi) le long de `dir` depuis `pivot` sans obstacle (mur, voûte,
## caisse d'une rame, sol), marge comprise.
func distance_libre(c: ControleurPieton, pivot: Vector3, dir: Vector3, maxi: float) -> float:
	var d := PAS_RAYON
	while d <= maxi + MARGE:
		if obstacle(c, pivot + dir * d):
			return clampf(d - MARGE, DISTANCE_MIN, maxi)
		d += PAS_RAYON
	return maxi


## Vrai si le point q (repère du monde) est dans un obstacle pour la caméra.
func obstacle(c: ControleurPieton, q: Vector3) -> bool:
	var geo := c.geo
	var o := geo.position_monde(c.pk, 0.0, 0.0)
	var dl := geo.vers_ligne(c.pk, q - o)
	var pk := c.pk + dl.x
	var x := dl.y
	var y := q.y - o.y
	if c.dans_rame:
		var r := geo.rame
		var u := r.depuis_tete(pk)
		return absf(r.ecart_rame(pk, x)) > EmpriseRame.DEMI_INTERIEUR - 0.1 or y > RamePieton.Y_PLAFOND - 0.15 \
			or y < GeometriePieton.Y_PLANCHER + 0.1 or u < EmpriseRame.LONG_CABINE or u > r.longueur - EmpriseRame.LONG_CABINE
	var z := geo.plan.zone_a(pk)
	var souterraine := not z.is_empty() and not geo.ligne.air_libre(pk)
	if souterraine:
		# Piédroits de l'ellipse : le mur rentre en montant.
		if absf(x) > SectionStation.x_mur(SectionStation.demi_largeur(z, geo.ligne.entraxe), y) - 0.2:
			return true
	elif absf(x) > NichesRefuge.mur_avec_niche(geo, pk, x, geo.mur(pk)) - 0.1:
		return true
	if geo.palier(pk, x):
		return true
	# Debout sur le quai : la caméra ne plonge pas dans une trémie ni sous la dalle du quai,
	# et ne traverse pas les parapets (quai central de Nation).
	if c.y > GeometriePieton.Y_QUAI - 0.1 and c.lieu == "quai" and y < GeometriePieton.Y_QUAI + 0.15 \
			and absf(x) < geo.ligne.entraxe * 0.5 + geo.plan.ecart(pk) - 1.0:
		return true
	if y < GeometriePieton.Y_QUAI + TremiesStation.H_PARAPET + 0.1 and geo.parapet_central(pk, x, 0.1):
		return true
	if y < float(geo.sol(pk, x)["y"]) + 0.15:
		return true
	if y > plafond(geo, pk, x):
		return true
	if y < RameExterieure.Y_TOIT + 0.25 and geo.rame.dans_caisse(pk, x, 0.15):
		return true
	for r in rames:
		var t: Dictionary = r
		var s := int(t["sens"])
		var u2 := (float(t["pk_tete"]) - pk) * float(s)
		if u2 < -0.3 or u2 > float(t["longueur"]) + 0.3:
			continue
		var xv := float(s) * (geo.ligne.entraxe * 0.5 + geo.plan.ecart(pk))
		if absf(x - xv) < EmpriseRame.DEMI_CAISSE + 0.15 and y < RameExterieure.Y_TOIT + 0.25:
			return true
	return false


## Hauteur (au-dessus du niveau des pistes) au-delà de laquelle la caméra touche la voûte
## ou le plafond (station : voûte ; tunnel : clé de voûte ; air libre : 8 m).
## Hauteur (au-dessus du niveau des pistes) sous laquelle reste la caméra le long des quais
## souterrains : sous les poutres-goulottes, luminaires, tubes et panneaux suspendus (Nation :
## poutre noire à 3,5 m presque à l'aplomb du bord, `DecorsStation.Y_POUTRE`).
const SOUS_LUMINAIRES := 3.15


static func plafond(geo: GeometriePieton, pk: float, x: float) -> float:
	if geo.ligne.air_libre(pk):
		return 5.5 # sous l'abri ou la marquise d'une station aérienne, ou à ciel ouvert
	var z := geo.plan.zone_a(pk)
	if not z.is_empty():
		var a := SectionStation.demi_largeur(z, geo.ligne.entraxe)
		var h := AccesStation.y_voute(a, x) - 0.3
		if absf(pk - float(z["pk"])) <= float(z["demi_quai"]) + 1.0:
			h = minf(h, SOUS_LUMINAIRES)
		return h
	var r := SectionTunnel.DEMI_LARGEUR
	return SectionTunnel.CENTRE.y + sqrt(maxf(r * r - x * x, 0.0)) - 0.35


## Sauter le lissage (sortie de cabine, reprise).
func recaler() -> void:
	_pret = false


func _ajuster_champ() -> void:
	if not is_inside_tree():
		return
	var taille := get_viewport().get_visible_rect().size
	if taille.y <= 0.0:
		return
	if taille.x >= taille.y:
		keep_aspect = Camera3D.KEEP_WIDTH
		fov = FOV_HORIZONTAL if premiere_personne else FOV_TROISIEME
	else:
		keep_aspect = Camera3D.KEEP_HEIGHT
		fov = FOV_PORTRAIT
