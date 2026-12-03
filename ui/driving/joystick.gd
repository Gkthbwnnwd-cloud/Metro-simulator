class_name Joystick
extends Control
## Joystick virtuel pour marcher (écran à pied, docs/contrats/pieton.md) : grand disque
## noir à contour blanc épais, flèches, bouton central jaune qui suit le pouce.
## Zone de toucher = tout le Control (bien plus de 44 × 44 pt) ; il ne bouge jamais.
## Compatible RouteurTactile (toucher_debut / toucher_glisse / toucher_fin).
## Doigt levé : arrêt immédiat. Valeur : Vector2 (x = pas de côté, y = avant), chacun -1..1.

signal bouge(valeur: Vector2)
signal relache
signal explique(libelle: String)

const ZONE_MORTE := 0.15
const CONTOUR := 3.0

var libelle := "Joystick : marcher. Poussez vers le haut pour avancer, vers le bas pour reculer."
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
	var v := _pouce / r
	if v.length() < ZONE_MORTE:
		v = Vector2.ZERO
	else:
		v = v.normalized() * (v.length() - ZONE_MORTE) / (1.0 - ZONE_MORTE)
	valeur = Vector2(v.x, -v.y) # écran : y vers le bas ; marche : y = avant
	bouge.emit(valeur)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := rayon()
	draw_circle(c, r, StyleConduite.fond(opacite))
	draw_arc(c, r, 0.0, TAU, 48, StyleConduite.BLANC, CONTOUR, true)
	draw_arc(c, r * 0.36, 0.0, TAU, 32, StyleConduite.GRIS.lightened(0.4), 2.0, true)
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
	StyleConduite.texte_centre(self, Rect2(0.0, c.y + r * 0.42, size.x, r * 0.3), "Marcher", mot,
			StyleConduite.BLANC, StyleConduite.CONTOUR_TEXTE)
