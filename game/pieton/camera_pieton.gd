class_name CameraPieton
extends Camera3D
## Yeux du conducteur à pied : 1,65 m au-dessus du sol, regard réglé au doigt (cap,
## tangage). La hauteur suit le sol en douceur (marches, montée dans la rame) ; léger
## balancement de la marche, coupé avec le réglage secousses_camera. Champ horizontal de
## 65° en paysage (comme la cabine), 60° vertical en portrait.

const FOV_HORIZONTAL := 65.0
const FOV_PORTRAIT := 60.0
const BALANCEMENT := 0.025 # m
const LISSAGE_HAUTEUR := 10.0 # 1/s

var secousses := true
var _y := 0.0
var _phase := 0.0
var _pret := false


func _init() -> void:
	name = "CameraPieton"
	near = 0.05
	far = 400.0
	current = false


func suivre(c: ControleurPieton, distance_marchee: float, delta: float) -> void:
	_ajuster_champ()
	var p := c.yeux()
	if not _pret or delta <= 0.0:
		_y = p.y
		_pret = true
	else:
		_y = lerpf(_y, p.y, 1.0 - exp(-delta * LISSAGE_HAUTEUR))
	var bal := 0.0
	if secousses and distance_marchee > 0.0:
		_phase += distance_marchee / ControleurPieton.LONGUEUR_PAS * PI
		bal = absf(sin(_phase)) * BALANCEMENT - BALANCEMENT * 0.5
	var base := Basis(Vector3.UP, c.cap) * Basis(Vector3.RIGHT, c.tangage)
	var pos := Vector3(p.x, _y + bal, p.z)
	if is_inside_tree() and get_parent() is Node3D:
		global_transform = Transform3D(base, pos)
	else:
		transform = Transform3D(base, pos)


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
		fov = FOV_HORIZONTAL
	else:
		keep_aspect = Camera3D.KEEP_HEIGHT
		fov = FOV_PORTRAIT
