class_name Cabine
extends Node3D
## Intérieur minimal de la cabine, attaché à la caméra (repère caméra : -Z devant).
## Placé en bordure de champ pour ne jamais masquer la voie : bas du pare-brise
## (≈ 26° sous l'horizon), pupitre, montant gauche, haut du pare-brise.

const C_SOMBRE := Color(0.11, 0.11, 0.12, 0.0)
const C_PUPITRE := Color(0.08, 0.08, 0.09, 0.0)
const AMB := 0.45

var sommets := 0


func construire(materiau: Material) -> void:
	for enfant in get_children():
		enfant.free()
	var m := MaillageMonde.new()
	var id := Basis.IDENTITY
	# Bas du pare-brise (traverse) et pupitre.
	m.boite(Transform3D(id, Vector3(0.3, -0.52, -1.05)), Vector3(1.3, 0.04, 0.06), C_SOMBRE, AMB, 0.0)
	m.boite(Transform3D(id, Vector3(0.05, -0.64, -0.78)), Vector3(0.75, 0.1, 0.26), C_PUPITRE, AMB, 0.0)
	# Montant gauche (la cabine est à gauche de la rame) et haut du pare-brise.
	m.boite(Transform3D(id, Vector3(-0.64, 0.0, -0.95)), Vector3(0.04, 0.6, 0.04), C_SOMBRE, AMB, 0.0)
	m.boite(Transform3D(id, Vector3(0.3, 0.56, -1.0)), Vector3(1.3, 0.05, 0.1), C_SOMBRE, AMB, 0.0)
	var mi := MeshInstance3D.new()
	mi.name = "Interieur"
	mi.mesh = m.vers_mesh()
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	sommets = m.nombre_sommets()
