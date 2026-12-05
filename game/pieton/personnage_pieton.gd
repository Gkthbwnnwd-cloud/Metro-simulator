class_name PersonnagePieton
extends Node3D
## Le conducteur vu de dos à la 3e personne (CameraPieton) : petit personnage simple et très
## contrasté — gilet orange haute visibilité à deux bandes réfléchissantes (légèrement
## lumineuses : il reste visible dans le noir), pantalon bleu marine, chaussures noires,
## tête et cheveux. Bras et jambes balancent selon la marche (phase donnée par le pas).
## Maillages MaillageMonde partagés, matériau commun du monde (coût : 6 petits maillages).
## Pieds à l'origine, regard vers -Z (cap 0 comme ControleurPieton).

const C_GILET := Color(1.0, 0.42, 0.0, 0.0)
const C_BANDE := Color(0.95, 0.95, 0.9, 1.0) # EMISSIF : bandes réfléchissantes
const C_PANTALON := Color(0.1, 0.12, 0.26, 0.0)
const C_MANCHE := Color(0.14, 0.17, 0.32, 0.0)
const C_CHAUSSURE := Color(0.04, 0.04, 0.04, 0.0)
const C_PEAU := Color(0.8, 0.62, 0.5, 0.0)
const C_CHEVEUX := Color(0.12, 0.08, 0.06, 0.0)
const AMB := PlanLigne.AMB_STATION
const Y_HANCHE := 0.92
const Y_EPAULE := 1.45
const EMI_GILET := 0.18
const ECHELLE := 0.92 # silhouette un peu menue (1,65 m), lisible sans boucher la vue # le gilet ressort même à l'ombre

static var _maillages: Dictionary = {}

var jambes: Array[MeshInstance3D] = []
var bras: Array[MeshInstance3D] = []
var _corps: MeshInstance3D
var cap_corps := 0.0
var _phase := 0.0
var _amplitude := 0.0


func _init() -> void:
	name = "PersonnagePieton"
	_corps = _piece("corps", Vector3.ZERO)
	for s in [-1.0, 1.0]:
		jambes.append(_piece("jambe", Vector3(s * 0.1, Y_HANCHE, 0.0)))
		bras.append(_piece("bras", Vector3(s * 0.28, Y_EPAULE, 0.0)))


func _piece(nom: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom.capitalize()
	mi.mesh = maillage(nom)
	mi.material_override = EclairageMonde.materiau()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
	return mi


static func maillage(nom: String) -> ArrayMesh:
	if _maillages.has(nom):
		return _maillages[nom]
	var m := MaillageMonde.new()
	var id := Basis.IDENTITY
	match nom:
		"corps":
			m.boite(Transform3D(id, Vector3(0, 1.2, 0)), Vector3(0.21, 0.29, 0.12), C_GILET, AMB, EMI_GILET)
			for y in [1.07, 1.3]:
				m.boite(Transform3D(id, Vector3(0, y, 0)), Vector3(0.215, 0.025, 0.125), C_BANDE, AMB, 0.55)
			m.boite(Transform3D(id, Vector3(0, Y_HANCHE - 0.02, 0)), Vector3(0.19, 0.06, 0.11), C_PANTALON, AMB, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.54, 0)), Vector3(0.05, 0.04, 0.05), C_PEAU, AMB, 0.0) # cou
			m.boite(Transform3D(id, Vector3(0, 1.67, 0)), Vector3(0.1, 0.11, 0.11), C_PEAU, AMB, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.77, 0.015)), Vector3(0.105, 0.035, 0.115), C_CHEVEUX, AMB, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.69, 0.1)), Vector3(0.105, 0.09, 0.025), C_CHEVEUX, AMB, 0.0) # nuque
		"jambe":
			m.boite(Transform3D(id, Vector3(0, -0.42, 0)), Vector3(0.085, 0.42, 0.09), C_PANTALON, AMB, 0.0)
			m.boite(Transform3D(id, Vector3(0, -0.87, -0.04)), Vector3(0.075, 0.05, 0.14), C_CHAUSSURE, AMB, 0.0)
		"bras":
			m.boite(Transform3D(id, Vector3(0, -0.27, 0)), Vector3(0.06, 0.27, 0.065), C_MANCHE, AMB, 0.0)
			m.boite(Transform3D(id, Vector3(0, -0.6, 0)), Vector3(0.05, 0.06, 0.05), C_PEAU, AMB, 0.0)
	_maillages[nom] = m.vers_mesh()
	return _maillages[nom]


## Pose : pieds en `pieds` (repère du monde), corps tourné vers `cap_vise` (lissé), membres
## qui balancent selon la distance marchée et la vitesse (m/s).
func poser(pieds: Vector3, cap_vise: float, distance: float, vitesse: float, delta: float) -> void:
	if vitesse > 0.05:
		var k := 1.0 - exp(-delta * 12.0) if delta > 0.0 else 1.0
		cap_corps = lerp_angle(cap_corps, cap_vise, k)
		_phase += distance / ControleurPieton.foulee(vitesse) * PI
	_amplitude = lerpf(_amplitude, clampf(vitesse / ControleurPieton.VITESSE_COURSE, 0.0, 1.0) * 0.9 if vitesse > 0.05 else 0.0,
			1.0 - exp(-delta * 10.0) if delta > 0.0 else 1.0)
	var a := sin(_phase) * _amplitude
	jambes[0].rotation.x = a
	jambes[1].rotation.x = -a
	bras[0].rotation.x = -a * 0.8
	bras[1].rotation.x = a * 0.8
	var rebond := absf(sin(_phase)) * 0.03 * _amplitude
	var tf := Transform3D(Basis(Vector3.UP, cap_corps).scaled(Vector3.ONE * ECHELLE), pieds + Vector3.UP * rebond)
	if is_inside_tree() and get_parent() is Node3D:
		global_transform = tf
	else:
		transform = tf


func placer_cap(cap: float) -> void:
	cap_corps = cap
