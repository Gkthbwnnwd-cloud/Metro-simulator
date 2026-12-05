class_name Joystick
extends Control
## Joystick virtuel pour marcher (écran à pied, docs/contrats/pieton.md) : grand disque
## noir à contour blanc épais, flèches, bouton central jaune qui suit le pouce.
## Zone de toucher = tout le Control (bien plus de 44 × 44 pt) ; il ne bouge jamais.
## Compatible RouteurTactile (toucher_debut / toucher_glisse / toucher_fin).
## Doigt levé : arrêt immédiat. Valeur : Vector2 (x = pas de côté, y = avant) : longueur 0..1
## pour marcher (zone morte faible, pleine marche dès la moitié), jusqu'à
## ControleurPieton.POUSSEE_COURSE quand le pouce est dans l'anneau du bord (course).

signal bouge(valeur: Vector2)
signal relache
signal explique(libelle: String)

const ZONE_MORTE := 0.06
const DEBUT_COURSE := 0.86 # au-delà (fraction du rayon) : anneau de course
const CONTOUR := 3.0

var libelle := "Joystick : marcher. Poussez dans la direction voulue : vers le haut, vous avancez là où regarde la caméra. Poussez jusqu'au bord pour courir."
var valeur := Vector2.ZERO
var opacite := 0.8
var _pouce := Vector2.ZERO # décalage du pouce depuis le centre, en pt
var _actif := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleConduite.nommer(self, "Marcher")


func rayon() -> float:
	return minf(size.x, size.y) * 0.5 - CONTOUR


func toucher_debut(pos: Vector2) -> void:
	_actif = true
	_suivre(pos)


func toucher_glisse(pos: Vector2) -> void:
	if _actif:
		_suivre(pos)


func toucher_fin(_pos: Vector2, _dedans: bool) -> void:
	_actif = false
	_pouce = Vector2.ZERO
	valeur = Vector2.ZERO
	relache.emit()
	queue_redraw()


## Pouce immobile 0,5 s au centre : le rôle du joystick est dit (sinon on marche).
func appui_long() -> bool:
	if valeur.length() < ZONE_MORTE:
		explique.emit(libelle)
	return false


func _suivre(pos: Vector2) -> void:
	var r := maxf(rayon(), 1.0)
	_pouce = (pos - size * 0.5).limit_length(r)
	valeur = valeur_de(_pouce / r)
	bouge.emit(valeur)
	queue_redraw()


## Valeur de marche pour un pouce en p (fraction du rayon, repère de l'écran).
static func valeur_de(p: Vector2) -> Vector2:
	var l := minf(p.length(), 1.0)
	if l < ZONE_MORTE:
		return Vector2.ZERO
	var m := (l - ZONE_MORTE) / (DEBUT_COURSE - ZONE_MORTE)
	if l >= DEBUT_COURSE:
		m = 1.0 + (l - DEBUT_COURSE) / (1.0 - DEBUT_COURSE) * (ControleurPieton.POUSSEE_COURSE - 1.0)
	var v := p.normalized() * m
	return Vector2(v.x, -v.y) # écran : y vers le bas ; marche : y = avant


func en_course() -> bool:
	return valeur.length() > 1.01


func _draw() -> void:
	var c := size * 0.5
	var r := rayon()
	draw_circle(c, r, StyleConduite.fond(opacite))
	draw_arc(c, r, 0.0, TAU, 48, StyleConduite.BLANC, CONTOUR, true)
	draw_arc(c, r * 0.36, 0.0, TAU, 32, StyleConduite.GRIS.lightened(0.4), 2.0, true)
	draw_arc(c, r * DEBUT_COURSE, 0.0, TAU, 48, StyleConduite.JAUNE if en_course() else StyleConduite.GRIS.lightened(0.2), 2.0, true)
	for i in 4:
		var d := Vector2.UP.rotated(TAU * float(i) / 4.0)
		var bout := c + d * r * 0.82
		var cote := d.orthogonal() * r * 0.1
		var fleche := PackedVector2Array([bout, bout - d * r * 0.16 + cote, bout - d * r * 0.16 - cote])
		draw_colored_polygon(fleche, StyleConduite.JAUNE if i == 0 else StyleConduite.BLANC)
	var p := c + _pouce
	draw_circle(p, r * 0.3, StyleConduite.JAUNE if _actif else StyleConduite.BLANC)
	draw_arc(p, r * 0.3, 0.0, TAU, 32, StyleConduite.NOIR, 2.0, true)
	var mot := StyleConduite.taille(12)
	StyleConduite.texte_centre(self, Rect2(0.0, c.y + r * 0.42, size.x, r * 0.3), "Courir" if en_course() else "Marcher", mot,
			StyleConduite.BLANC, StyleConduite.CONTOUR_TEXTE)
