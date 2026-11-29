class_name MaillageMonde
extends RefCounted
## Accumulateur de géométrie pour un morceau du monde (tableaux bruts → ArrayMesh).
## Plus rapide que SurfaceTool en GDScript (important sur le web).
##
## Encodage des attributs (docs/contrats/rendu.md), lu par world/environment/monde.gdshader :
## - COLOR.rgb : teinte multipliée à la texture (et couleur d'émission si EMISSIF) ;
## - COLOR.a   : matériau (UNI, MACONNERIE, CARRELAGE, BETON, ACIER, BOIS, DALLES, PISTE, EMISSIF) ;
## - UV        : coordonnées en mètres (u = le long de la voie, v = autour du profil) ;
## - UV2.x     : ambiance de zone (0 = tunnel noir, 1 = station) ; UV2.y : force d'émission.

## Matériaux (COLOR.a), voir docs/contrats/rendu.md.
const UNI := 0.0
const MACONNERIE := 0.125
const CARRELAGE := 0.25
const BETON := 0.375
const ACIER := 0.5
const BOIS := 0.625
const DALLES := 0.75
const PISTE := 0.875
const EMISSIF := 1.0
## Matériaux ajoutés aux valeurs impaires de 1/16 (le shader décode COLOR.a × 16) :
## carreaux plats carrés alignés en grille (10 × 10 cm, Nation), dessinés par le shader.
const CARRELAGE_ALIGNE := 0.0625

var sommets := PackedVector3Array()
var normales := PackedVector3Array()
var couleurs := PackedColorArray()
var uvs := PackedVector2Array()
var uvs2 := PackedVector2Array()
var indices := PackedInt32Array()


func sommet(p: Vector3, n: Vector3, c: Color, uv: Vector2, amb: float, emi: float) -> int:
	sommets.append(p)
	normales.append(n)
	couleurs.append(c)
	uvs.append(uv)
	uvs2.append(Vector2(amb, emi))
	return sommets.size() - 1


## Deux triangles a-b-c et a-c-d (le sens de rotation n'a pas d'importance :
## le shader dessine les deux faces et la normale est donnée explicitement).
func quad_idx(a: int, b: int, c: int, d: int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)
	indices.append(a)
	indices.append(c)
	indices.append(d)


func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, c: Color,
		amb: float, emi: float, uv0: Vector2 = Vector2.ZERO, uv_taille: Vector2 = Vector2.ZERO) -> void:
	var i0 := sommet(p0, n, c, uv0, amb, emi)
	sommet(p1, n, c, uv0 + Vector2(uv_taille.x, 0.0), amb, emi)
	sommet(p2, n, c, uv0 + uv_taille, amb, emi)
	sommet(p3, n, c, uv0 + Vector2(0.0, uv_taille.y), amb, emi)
	quad_idx(i0, i0 + 1, i0 + 2, i0 + 3)


## Boîte orientée : `tf` place le centre, `demi` donne les demi-dimensions
## selon les axes de tf.basis. Normales vers l'extérieur.
func boite(tf: Transform3D, demi: Vector3, c: Color, amb: float, emi: float) -> void:
	var axes: Array[Vector3] = [tf.basis.x.normalized(), tf.basis.y.normalized(), tf.basis.z.normalized()]
	var tailles: Array[float] = [demi.x, demi.y, demi.z]
	for k in 3:
		var u: Vector3 = axes[(k + 1) % 3] * tailles[(k + 1) % 3]
		var v: Vector3 = axes[(k + 2) % 3] * tailles[(k + 2) % 3]
		for s in [-1.0, 1.0]:
			var sg: float = s
			var n: Vector3 = axes[k] * sg
			var c0: Vector3 = tf.origin + n * tailles[k]
			quad(c0 - u - v, c0 + u - v, c0 + u + v, c0 - u + v, n, c, amb, emi)


## Panneau plat (un seul quad, 4 sommets) centré sur tf.origin, face lisible vers +Z de tf.
func panneau(tf: Transform3D, demi: Vector2, c: Color, amb: float, emi: float) -> void:
	var x := tf.basis.x.normalized() * demi.x
	var y := tf.basis.y.normalized() * demi.y
	var n := tf.basis.z.normalized()
	var o := tf.origin
	quad(o - x - y, o + x - y, o + x + y, o - x + y, n, c, amb, emi, Vector2.ZERO, demi * 2.0)


## Boîte « vue » : sans dessous ni face arrière (-Z de tf), 16 sommets au lieu de 24.
## Pour les objets plaqués contre un mur ou posés au sol.
func boite_vue(tf: Transform3D, demi: Vector3, c: Color, amb: float, emi: float) -> void:
	var bx := tf.basis.x.normalized()
	var by := tf.basis.y.normalized()
	var bz := tf.basis.z.normalized()
	var o := tf.origin
	var dx := bx * demi.x
	var dy := by * demi.y
	var dz := bz * demi.z
	# Face avant (+Z), dessus (+Y), côtés (±X).
	var f := o + dz
	quad(f - dx - dy, f + dx - dy, f + dx + dy, f - dx + dy, bz, c, amb, emi)
	var h := o + dy
	quad(h - dx - dz, h + dx - dz, h + dx + dz, h - dx + dz, by, c, amb, emi)
	for s in [-1.0, 1.0]:
		var sg: float = s
		var l := o + dx * sg
		quad(l - dz - dy, l + dz - dy, l + dz + dy, l - dz + dy, bx * sg, c, amb, emi)


## Disque plat (éventail de `segments` triangles) dans le plan (x, y) de tf, face vers +Z.
func disque(tf: Transform3D, rayon: float, segments: int, c: Color, amb: float, emi: float) -> void:
	var n := tf.basis.z.normalized()
	var centre := sommet(tf.origin, n, c, Vector2.ZERO, amb, emi)
	for i in segments:
		var ang := TAU * float(i) / float(segments)
		var p := tf.origin + (tf.basis.x.normalized() * cos(ang) + tf.basis.y.normalized() * sin(ang)) * rayon
		sommet(p, n, c, Vector2(cos(ang), sin(ang)) * rayon, amb, emi)
	for i in segments:
		indices.append(centre)
		indices.append(centre + 1 + i)
		indices.append(centre + 1 + (i + 1) % segments)


## Nombre de sommets d'un matériau donné (tests : pas de carrelage dans le tunnel).
func sommets_du_materiau(materiau: float) -> int:
	var n := 0
	for c in couleurs:
		if absf(c.a - materiau) < 0.03:
			n += 1
	return n


func nombre_sommets() -> int:
	return sommets.size()


func nombre_triangles() -> int:
	return indices.size() / 3


func vers_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if sommets.is_empty() or indices.is_empty():
		return mesh
	var tableaux := []
	tableaux.resize(Mesh.ARRAY_MAX)
	tableaux[Mesh.ARRAY_VERTEX] = sommets
	tableaux[Mesh.ARRAY_NORMAL] = normales
	tableaux[Mesh.ARRAY_COLOR] = couleurs
	tableaux[Mesh.ARRAY_TEX_UV] = uvs
	tableaux[Mesh.ARRAY_TEX_UV2] = uvs2
	tableaux[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux)
	return mesh
