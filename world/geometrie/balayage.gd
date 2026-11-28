class_name Balayage
extends RefCounted
## Extrusion de profils le long de l'axe de la ligne entre deux PK.
## Repère local d'une tranche : x = vers la droite (sens des PK croissants), y = haut.
## Les positions sont relatives à `origine` (origine du morceau) pour la précision.

var ctx: ContexteMorceau
var m: MaillageMonde
var plan: PlanLigne
var origine := Vector3.ZERO
var base_u := 0.0
var pk_a := 0.0
var pk_b := 0.0
var pks := PackedFloat64Array()
var o := PackedVector3Array()
var dr := PackedVector3Array()
var decal := PackedFloat32Array()
var amb := PackedFloat32Array()


func _init(p_ctx: ContexteMorceau, p_plan: PlanLigne, a: float, b: float, p_base_u: float) -> void:
	ctx = p_ctx
	m = p_ctx.m
	plan = p_plan
	origine = p_ctx.origine
	base_u = p_base_u
	pk_a = a
	pk_b = b
	var ligne := plan.ligne
	var pas := 5.0
	var rayon := ligne.rayon((a + b) * 0.5)
	if rayon > 0.0 and rayon < 250.0:
		pas = 2.5
	var n := maxi(1, ceili((b - a) / pas - 0.001))
	for i in n + 1:
		var pk := lerpf(a, b, float(i) / float(n))
		pks.append(pk)
		o.append(ligne.position_axe(pk) - origine)
		dr.append(ligne.droite(pk))
		decal.append(plan.ecart(pk))
		amb.append(plan.ambiance(pk))


## Repère d'un PK (relatif à `orig`) : x = droite, y = haut, z = vers les PK décroissants.
static func repere_de(ligne: LineData, orig: Vector3, pk: float) -> Transform3D:
	var d := ligne.droite(pk)
	return Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), ligne.position_axe(pk) - orig)


func repere(pk: float) -> Transform3D:
	return repere_de(plan.ligne, origine, pk)


## Repère centré sur l'axe d'une voie (sg = +1 : voie 1, à droite ; -1 : voie 2),
## écartement des quais centraux compris.
func repere_voie(pk: float, sg: float) -> Transform3D:
	var tf := repere(pk)
	tf.origin += tf.basis.x * (sg * (plan.ligne.entraxe * 0.5 + plan.ecart(pk)))
	return tf


## PK multiples de `pas` (décalés de `decalage`) compris dans [pk_a, pk_b[.
func multiples(pas: float, decalage: float = 0.0) -> PackedFloat64Array:
	var liste := PackedFloat64Array()
	var pk := ceilf((pk_a - decalage) / pas) * pas + decalage
	while pk < pk_b:
		liste.append(pk)
		pk += pas
	return liste


## Point de la tranche i ; `cote` (-1, 0, +1) applique l'écartement de la voie concernée.
func point(i: int, x: float, y: float, cote: float = 0.0) -> Vector3:
	return o[i] + dr[i] * (x + cote * decal[i]) + Vector3.UP * y


func _vec(i: int, n2: Vector2) -> Vector3:
	return (dr[i] * n2.x + Vector3.UP * n2.y).normalized()


## Bande plane entre deux points du profil a et b, de normale n2 (dans le profil).
func ruban(a: Vector2, b: Vector2, n2: Vector2, c: Color, k_amb: float = 1.0, emi: float = 0.0,
		cote: float = 0.0, va: float = 0.0) -> void:
	var vb := va + a.distance_to(b)
	var base := m.sommets.size()
	for i in pks.size():
		var nv := _vec(i, n2)
		var u := float(pks[i] - base_u)
		m.sommet(point(i, a.x, a.y, cote), nv, c, Vector2(u, va), amb[i] * k_amb, emi)
		m.sommet(point(i, b.x, b.y, cote), nv, c, Vector2(u, vb), amb[i] * k_amb, emi)
	for i in pks.size() - 1:
		var j := base + i * 2
		m.quad_idx(j, j + 1, j + 3, j + 2)


## Profilé rectangulaire posé sur la voie : dessus et deux flancs (le dessous est invisible).
func caisson(x0: float, x1: float, y0: float, y1: float, c: Color, k_amb: float = 1.0,
		emi: float = 0.0, cote: float = 0.0) -> void:
	ruban(Vector2(x0, y1), Vector2(x1, y1), Vector2(0, 1), c, k_amb, emi, cote)
	ruban(Vector2(x0, y0), Vector2(x0, y1), Vector2(-1, 0), c, k_amb, emi, cote)
	ruban(Vector2(x1, y0), Vector2(x1, y1), Vector2(1, 0), c, k_amb, emi, cote)


## Profil continu (voûte) ; normales lissées, orientées vers `centre`.
func profil(pts: PackedVector2Array, centre: Vector2, c: Color, k_amb: float = 1.0, emi: float = 0.0) -> void:
	var np := pts.size()
	if np < 2:
		return
	var normales2 := PackedVector2Array()
	var vs := PackedFloat32Array()
	var cumul := 0.0
	for j in np:
		var somme := Vector2.ZERO
		if j > 0:
			somme += normale_segment(pts[j - 1], pts[j], centre)
			cumul += pts[j].distance_to(pts[j - 1])
		if j < np - 1:
			somme += normale_segment(pts[j], pts[j + 1], centre)
		normales2.append(somme.normalized())
		vs.append(cumul)
	var base := m.sommets.size()
	for i in pks.size():
		var u := float(pks[i] - base_u)
		for j in np:
			m.sommet(point(i, pts[j].x, pts[j].y), _vec(i, normales2[j]), c, Vector2(u, vs[j]), amb[i] * k_amb, emi)
	for i in pks.size() - 1:
		for j in np - 1:
			var a0 := base + i * np + j
			m.quad_idx(a0, a0 + 1, a0 + 1 + np, a0 + np)


static func normale_segment(p: Vector2, q: Vector2, centre: Vector2) -> Vector2:
	var d := (q - p).normalized()
	var n := Vector2(-d.y, d.x)
	if n.dot(centre - (p + q) * 0.5) < 0.0:
		n = -n
	return n
