class_name MaillageMonde
extends RefCounted
## Accumulateur de géométrie pour un morceau du monde (tableaux bruts → ArrayMesh).
## Plus rapide que SurfaceTool en GDScript (important sur le web).
##
## Encodage des attributs, lu par world/environment/monde.gdshader :
## - COLOR.rgb : couleur de base (et couleur d'émission) ;
## - COLOR.a   : motif (UNI, MACONNERIE, CARRELAGE) ;
## - UV        : coordonnées du motif en mètres (u = le long de la voie, v = autour du profil) ;
## - UV2.x     : ambiance lumineuse de la zone (0 = aucune) ; UV2.y : force d'émission.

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
