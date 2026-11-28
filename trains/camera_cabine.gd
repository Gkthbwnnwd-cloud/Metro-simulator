class_name CameraCabine
extends Camera3D
## Caméra du conducteur : 1,9 m au-dessus du rail, 1 m derrière la tête, 0,6 m à gauche
## de l'axe de la rame. Petites oscillations de caisse (vitesse, courbes), coupées
## si secousses_camera = false.

const HAUTEUR := 1.9
const RECUL := 1.0
const DECALAGE_GAUCHE := 0.6
const VISEE := 15.0 # m : point visé devant la tête

var secousses := true
var cabine: Cabine
var _t := 0.0


func _init() -> void:
	name = "CameraCabine"
	fov = 70.0
	near = 0.05
	far = 700.0
	current = true
	cabine = Cabine.new()
	cabine.name = "Cabine"
	add_child(cabine)


func equiper(materiau: Material) -> void:
	cabine.construire(materiau)


func placer(trajet: Trajet, plan: PlanLigne, r_tete: float, vitesse: float, delta: float) -> void:
	_t += delta
	var r_cam := r_tete - RECUL
	var tf := trajet.transform(r_cam, plan.ecart(trajet.pk_de_r(r_cam)))
	var r_vise := r_tete + VISEE
	var tv := trajet.transform(r_vise, plan.ecart(trajet.pk_de_r(r_vise)))
	var lateral := 0.0
	var vertical := 0.0
	var roulis := 0.0
	if secousses:
		var k := clampf(absf(vitesse) / 20.0, 0.0, 1.0)
		lateral = (sin(_t * 1.7) * 0.012 + sin(_t * 4.3) * 0.004) * k
		vertical = (sin(_t * 6.1) * 0.008 + sin(_t * 11.3) * 0.003) * k
		# Roulis vers l'extérieur de la courbe : accélération latérale v² × courbure.
		var t1 := trajet.transform(r_tete - 5.0).basis.z
		var t2 := trajet.transform(r_tete + 5.0).basis.z
		var courbure := t1.cross(t2).y / 10.0
		roulis = clampf(vitesse * vitesse * courbure * 0.004, -0.02, 0.02)
	var pos := tf * Vector3(-DECALAGE_GAUCHE + lateral, HAUTEUR + vertical, 0.0)
	var cible := tv * Vector3(-DECALAGE_GAUCHE, HAUTEUR - 0.25, 0.0)
	var dir := cible - pos
	if dir.length() < 0.01:
		dir = -tf.basis.z
	var base := Basis.looking_at(dir, Vector3.UP)
	if roulis != 0.0:
		base = base * Basis(Vector3(0, 0, 1), roulis)
	transform = Transform3D(base, pos)
