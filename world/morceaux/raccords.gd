class_name Raccords
extends RefCounted
## Raccords ponctuels : tympans (tunnel ↔ station), murs de fin de ligne, heurtoirs.

const C_TYMPAN := Color(0.93, 0.93, 0.9, 0.25) # CARRELAGE (tête de station, côté quai)
const C_FOND := Color(0.55, 0.53, 0.5, 0.125) # MACONNERIE
const C_ROUGE := Color(1.0, 0.12, 0.05, 1.0) # EMISSIF
const C_BLANC := Color(1.0, 1.0, 1.0, 1.0) # EMISSIF
const C_POTEAU := Color(0.12, 0.12, 0.12, 0.5) # ACIER


static func _p(tf: Transform3D, v: Vector2) -> Vector3:
	return tf.origin + tf.basis.x * v.x + Vector3.UP * v.y


## Anneau plan entre le profil de station (extérieur) et le profil du tunnel (intérieur).
## `normale` : vers l'intérieur de la station.
static func tympan(m: MaillageMonde, tf: Transform3D, ext: PackedVector2Array, inte: PackedVector2Array,
		normale: Vector3, amb: float) -> void:
	var n := mini(ext.size(), inte.size())
	for j in n - 1:
		var base := m.sommets.size()
		for v in [inte[j], inte[j + 1], ext[j + 1], ext[j]]:
			var v2: Vector2 = v
			m.sommet(_p(tf, v2), normale, C_TYMPAN, v2, maxf(amb, 0.6), 0.0)
		m.quad_idx(base, base + 1, base + 2, base + 3)


## Mur plein qui ferme le profil (bout de la ligne). `normale` : vers la voie.
static func fond(m: MaillageMonde, tf: Transform3D, pts: PackedVector2Array, normale: Vector3, amb: float) -> void:
	var centre := m.sommet(_p(tf, Vector2(0.0, 2.0)), normale, C_FOND, Vector2(0.0, 2.0), amb, 0.0)
	var premier := m.sommets.size()
	for v in pts:
		m.sommet(_p(tf, v), normale, C_FOND, v, amb, 0.0)
	var n := pts.size()
	for j in n:
		var a := premier + j
		var b := premier + (j + 1) % n
		m.indices.append(centre)
		m.indices.append(a)
		m.indices.append(b)


## Heurtoir lumineux (barre rayée rouge et blanc + deux feux blancs) sur une voie.
## `vers_train` : direction d'où vient le train.
static func heurtoir(m: MaillageMonde, tf: Transform3D, x_voie: float, vers_train: Vector3) -> void:
	var base := Signaletique.base_face(vers_train)
	var centre := _p(tf, Vector2(x_voie, 0.9))
	var lateral := tf.basis.x
	for i in 5:
		var c := C_ROUGE if i % 2 == 0 else C_BLANC
		var pos := centre + lateral * (float(i) - 2.0) * 0.44
		m.boite(Transform3D(base, pos), Vector3(0.22, 0.25, 0.2), c, 0.3, 0.8)
	for dx in [-1.0, 1.0]:
		var d: float = dx
		# Poteau du radier (Y_SOL) jusque sous la barre : posé, pas suspendu.
		var y_bas := SectionTunnel.Y_SOL
		var y_haut := 1.0
		m.boite(Transform3D(base, _p(tf, Vector2(x_voie + d * 1.0, (y_bas + y_haut) * 0.5))),
				Vector3(0.08, (y_haut - y_bas) * 0.5, 0.15), C_POTEAU, 0.4, 0.0)
		m.boite(Transform3D(base, centre + lateral * d * 0.66 + Vector3.UP * 0.41 + base.z * 0.05),
				Vector3(0.16, 0.16, 0.03), C_BLANC, 0.0, 1.8)
