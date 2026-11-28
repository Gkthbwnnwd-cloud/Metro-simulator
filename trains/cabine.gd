class_name Cabine
extends Node3D
## Intérieur visible de la cabine de MP89CC, attaché à la caméra (repère caméra : -Z devant).
## Seulement une mince bande en bas de l'écran (≈ 6 % de la hauteur) : bas du pare-brise,
## bord du pupitre sombre avec un cadran et un petit écran, et le montant gauche en
## bordure. La voie reste entièrement visible.
## La géométrie est dessinée pour un cadre de référence (65° horizontaux, écran 2,2:1),
## puis mise à l'échelle par ajuster() pour garder la même place à l'écran quel que soit
## le format.

const TH0 := 0.637 # tan(32,5°)
const TV0 := 0.2896 # TH0 / 2,2
const AMB := 0.14

const C_CADRE := Color(0.07, 0.07, 0.075, 0.0) # UNI
const C_PUPITRE := Color(0.13, 0.13, 0.14, 0.0) # UNI
const C_BORD := Color(0.2, 0.2, 0.21, 0.5) # ACIER (jonc du pupitre)
const C_CADRAN := Color(0.02, 0.02, 0.02, 0.0)
const C_GRADUATION := Color(0.9, 0.75, 0.45, 1.0) # EMISSIF faible
const C_ECRAN := Color(0.25, 0.55, 0.6, 1.0) # EMISSIF faible

var sommets := 0


## Point du cadre de référence : (nx, ny) en coordonnées d'écran (-1..1), à la profondeur d.
static func ecran(nx: float, ny: float, d: float) -> Vector3:
	return Vector3(nx * TH0 * d, ny * TV0 * d, -d)


func construire(materiau: Material) -> void:
	for enfant in get_children():
		enfant.free()
	var m := MaillageMonde.new()
	var vers_moi := Vector3(0, 0, 1)
	# Bas du pare-brise : traverse sombre sur toute la largeur.
	m.quad(ecran(-1.2, -0.95, 1.3), ecran(1.2, -0.95, 1.3), ecran(1.2, -0.87, 1.3), ecran(-1.2, -0.87, 1.3),
			vers_moi, C_CADRE, AMB, 0.0)
	# Dessus du pupitre (incliné vers le conducteur) et son jonc avant.
	var n_pupitre := Vector3(0, 0.6, 0.8).normalized()
	m.quad(ecran(-1.2, -1.2, 0.72), ecran(0.45, -1.2, 0.72), ecran(0.45, -0.94, 1.0), ecran(-1.2, -0.94, 1.0),
			n_pupitre, C_PUPITRE, AMB, 0.0)
	m.quad(ecran(-1.2, -0.955, 1.0), ecran(0.45, -0.955, 1.0), ecran(0.45, -0.93, 1.0), ecran(-1.2, -0.93, 1.0),
			vers_moi, C_BORD, AMB, 0.0)
	# Cadran de vitesse (haut seulement visible) et petit écran d'aide à la conduite.
	var tf_cadran := Transform3D(Basis(Vector3.RIGHT, -0.6), ecran(-0.42, -1.0, 0.85) + Vector3(0, 0, 0.01))
	m.disque(tf_cadran, 0.05, 14, C_CADRAN, AMB, 0.0)
	for i in 5:
		var ang := PI * (0.15 + 0.175 * float(i))
		var p := tf_cadran * Vector3(cos(ang) * 0.042, sin(ang) * 0.042, 0.002)
		m.panneau(Transform3D(tf_cadran.basis, p), Vector2(0.003, 0.003), C_GRADUATION, 0.0, 0.5)
	m.panneau(Transform3D(Basis(Vector3.RIGHT, -0.6), ecran(0.05, -1.01, 0.85) + Vector3(0, 0, 0.012)),
			Vector2(0.06, 0.018), C_ECRAN, 0.0, 0.35)
	# Montant gauche du pare-brise, en bordure de l'écran.
	m.quad(ecran(-1.12, -1.2, 1.0), ecran(-0.985, -1.2, 1.0), ecran(-1.02, 1.2, 1.0), ecran(-1.15, 1.2, 1.0),
			vers_moi, C_CADRE, AMB, 0.0)
	var mi := MeshInstance3D.new()
	mi.name = "Interieur"
	mi.mesh = m.vers_mesh()
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	sommets = m.nombre_sommets()


## Garde la même place à l'écran : th, tv = tangentes des demi-champs horizontal et vertical.
func ajuster(th: float, tv: float) -> void:
	scale = Vector3(th / TH0, tv / TV0, 1.0)
