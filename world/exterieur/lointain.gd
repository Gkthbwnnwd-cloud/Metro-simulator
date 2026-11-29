class_name LointainExterieur
extends RefCounted
## Décor construit une fois pour toute la ligne : la Seine (polygones des données, puis
## prolongée en amont et en aval au-delà des 250 m de l'emprise), ses quais hauts en
## pierre, les péniches amarrées, les ponts voisins en silhouettes (pont Charles-de-Gaulle,
## pont d'Austerlitz en aval ; passerelle Simone-de-Beauvoir, pont de Tolbiac en amont),
## des rangées d'immeubles lointains sur les deux rives ; un anneau de toits très loin
## (horizon de la ville) qui suit la caméra.

const LONGUEUR_SEINE := 1700.0
const DEMI_SEINE := 75.0
## Ponts voisins : distance le long de la Seine depuis le pont de Bercy (+ : amont, vers le
## sud-est), type. Distances approximatives (carte), silhouettes simplifiées.
const PONTS := [[-450.0, "poutre"], [-1150.0, "arches"], [650.0, "passerelle"], [1250.0, "arches"]]
const AMB := PlanLigne.AMB_AIR

static var _materiau_eau: ShaderMaterial = null


static func materiau_eau() -> ShaderMaterial:
	if _materiau_eau == null:
		_materiau_eau = ShaderMaterial.new()
		_materiau_eau.shader = load("res://world/exterieur/eau.gdshader") as Shader
		MeteoMonde.inscrire(_materiau_eau)
	return _materiau_eau


## Centre et direction (vers l'amont) de la Seine d'après le plus grand polygone d'eau.
static func axe_seine(d: DonneesExterieur) -> Array:
	var p := PackedVector2Array()
	for e in d.eau:
		if e.size() > p.size():
			p = e
	if p.is_empty():
		return []
	var c := Vector2.ZERO
	for v in p:
		c += v
	c /= float(p.size())
	var sxx := 0.0
	var sxz := 0.0
	var szz := 0.0
	for v in p:
		var q := v - c
		sxx += q.x * q.x
		sxz += q.x * q.y
		szz += q.y * q.y
	var ang := 0.5 * atan2(2.0 * sxz, sxx - szz)
	var dir := Vector2(cos(ang), sin(ang))
	if dir.x + dir.y < 0.0:
		dir = -dir # amont = sud-est (x croissant, z croissant)
	return [c, dir]


static func construire(d: DonneesExterieur, materiau: Material) -> Node3D:
	var racine := Node3D.new()
	racine.name = "Lointain"
	var eau := MaillageMonde.new()
	for p in d.eau:
		var tri := Geometry2D.triangulate_polygon(p)
		var base := eau.sommets.size()
		for v in p:
			eau.sommet(Vector3(v.x, d.y_eau, v.y), Vector3.UP, Color(1, 1, 1, 0), v, AMB, 0.0)
		for k in tri:
			eau.indices.append(base + k)
	var axe := axe_seine(d)
	var m := MaillageMonde.new()
	var facades := MaillageMonde.new()
	if not axe.is_empty():
		var c: Vector2 = axe[0]
		var dir: Vector2 = axe[1]
		var nrm := Vector2(-dir.y, dir.x)
		for sens in [-1.0, 1.0]:
			var s: float = sens
			var a := c + dir * s * 200.0
			var b := c + dir * s * LONGUEUR_SEINE
			var y := d.y_eau - 0.03
			eau.quad(_v(a - nrm * DEMI_SEINE, y), _v(a + nrm * DEMI_SEINE, y), _v(b + nrm * DEMI_SEINE, y),
					_v(b - nrm * DEMI_SEINE, y), Vector3.UP, Color(1, 1, 1, 0), AMB, 0.0)
			for rive in [-1.0, 1.0]:
				var r: float = rive
				_rive(m, facades, d, a, b, nrm * r, s * r)
		for pont in PONTS:
			var pt: Array = pont
			_pont(m, d, c + dir * float(pt[0]), nrm, str(pt[1]))
		_peniches(m, d, c, dir)
	_ajouter(racine, "Eau", eau, materiau_eau())
	_ajouter(racine, "Decor", m, materiau)
	_ajouter(racine, "Rives", facades, TuileExterieur.materiau_facade())
	return racine


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _ajouter(parent: Node3D, nom: String, m: MaillageMonde, mat: Material) -> void:
	if m.nombre_sommets() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m.vers_mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Quai haut en pierre, chaussée, alignement d'arbres et immeubles le long d'une rive.
static func _rive(m: MaillageMonde, f: MaillageMonde, d: DonneesExterieur, a: Vector2, b: Vector2, cote: Vector2,
		graine: float) -> void:
	var y_quai := d.y_eau + 7.0
	var a0 := a + cote * DEMI_SEINE
	var b0 := b + cote * DEMI_SEINE
	var n3 := Vector3(-cote.x, 0.0, -cote.y)
	m.quad(_v(a0, d.y_eau - 1.0), _v(b0, d.y_eau - 1.0), _v(b0, y_quai), _v(a0, y_quai), n3, OutilsAirLibre.C_PIERRE,
			AMB, 0.0, Vector2.ZERO, Vector2(a0.distance_to(b0), 8.0))
	var a1 := a0 + cote * 60.0
	var b1 := b0 + cote * 60.0
	m.quad(_v(a0, y_quai), _v(b0, y_quai), _v(b1, y_quai), _v(a1, y_quai), Vector3.UP, TuileExterieur.C_RUE, AMB, 0.0)
	var lg := a.distance_to(b)
	var dir := (b - a) / lg
	var k := 0.0
	var i := 0
	while k < lg - 30.0:
		var h := 18.0 + 14.0 * fposmod(sin((k + graine * 97.0) * 0.37) * 43.7, 1.0)
		var w := 22.0 + 18.0 * fposmod(cos((k + graine * 31.0) * 0.21) * 17.3, 1.0)
		var p0 := a0 + cote * 32.0 + dir * k
		var poly := PackedVector2Array([p0, p0 + dir * w, p0 + dir * w + cote * 20.0, p0 + cote * 20.0])
		BatimentsExterieur.ajouter(f, {"p": poly, "h": h, "sol": y_quai, "type": "apartments", "nom": "",
				"id": "loin_%d_%d" % [int(graine * 10.0), i], "h_min": 0.0, "toit": ""})
		if i % 2 == 0:
			var arbre := a0 + cote * 8.0 + dir * (k + 6.0)
			_arbre_simple(m, _v(arbre, y_quai))
		k += w + 3.0
		i += 1


static func _arbre_simple(m: MaillageMonde, pied: Vector3) -> void:
	OutilsAirLibre.colonne(m, pied, 5.0, 0.25, 0.2, 5, Color(0.6, 0.56, 0.46, 0.0), AMB)
	m.boite(Transform3D(Basis.IDENTITY, pied + Vector3.UP * 8.0), Vector3(3.2, 3.0, 3.2), Color(0.28, 0.4, 0.2, 0.0), AMB, 0.0)


## Pont voisin en travers de la Seine (silhouette) au point c.
static func _pont(m: MaillageMonde, d: DonneesExterieur, c: Vector2, nrm: Vector2, type: String) -> void:
	var y := d.y_eau + (8.0 if type != "passerelle" else 10.0)
	var dir := Vector2(nrm.y, -nrm.x)
	var demi_l := 14.0 if type != "passerelle" else 6.0
	var a := c - nrm * (DEMI_SEINE + 8.0)
	var b := c + nrm * (DEMI_SEINE + 8.0)
	var col := OutilsAirLibre.C_PIERRE if type == "arches" else Color(0.55, 0.56, 0.57, 0.5)
	var ep := 1.6 if type == "arches" else 1.0
	# Tablier : dessus, deux rives, dessous.
	for s in [-1.0, 1.0]:
		var sg: float = s
		var o := dir * demi_l * sg
		m.quad(_v(a + o, y - ep), _v(b + o, y - ep), _v(b + o, y + 1.1), _v(a + o, y + 1.1),
				Vector3(dir.x, 0, dir.y) * sg, col, AMB, 0.0, Vector2.ZERO, Vector2(a.distance_to(b), ep + 1.1))
	m.quad(_v(a - dir * demi_l, y), _v(b - dir * demi_l, y), _v(b + dir * demi_l, y), _v(a + dir * demi_l, y),
			Vector3.UP, TuileExterieur.C_RUE, AMB, 0.0)
	m.quad(_v(a - dir * demi_l, y - ep), _v(b - dir * demi_l, y - ep), _v(b + dir * demi_l, y - ep),
			_v(a + dir * demi_l, y - ep), Vector3.DOWN, col, AMB, 0.0)
	# Piles en rivière.
	var nb := 4 if type == "arches" else 2
	for i in nb:
		var t := (float(i) + 1.0) / float(nb + 1) * 2.0 - 1.0
		var p := c + nrm * DEMI_SEINE * t
		m.boite(Transform3D(Basis(Vector3(nrm.x, 0, nrm.y), Vector3.UP, Vector3(dir.x, 0, dir.y)),
				_v(p, (d.y_eau + y - ep) * 0.5 - 0.5)), Vector3(1.8, (y - ep - d.y_eau) * 0.5 + 1.0, demi_l + 0.8),
				col, AMB, 0.0)
	if type == "passerelle":
		# Lentille de la passerelle Simone-de-Beauvoir : arc métallique au-dessus du tablier.
		for k in 12:
			var t0 := float(k) / 12.0
			var t1 := float(k + 1) / 12.0
			var p0 := _v(a.lerp(b, t0), y + sin(t0 * PI) * 6.0)
			var p1 := _v(a.lerp(b, t1), y + sin(t1 * PI) * 6.0)
			for s in [-1.0, 1.0]:
				var o := Vector3(dir.x, 0, dir.y) * demi_l * float(s)
				OutilsAirLibre.poutre(m, p0 + o, p1 + o, Vector2(0.25, 0.25), col, AMB)


## Péniches et bateaux-logements amarrés le long des deux rives, près du pont de Bercy.
static func _peniches(m: MaillageMonde, d: DonneesExterieur, c: Vector2, dir: Vector2) -> void:
	var nrm := Vector2(-dir.y, dir.x)
	var couleurs := [Color(0.15, 0.2, 0.35, 0.0), Color(0.45, 0.12, 0.1, 0.0), Color(0.12, 0.25, 0.18, 0.0),
			Color(0.2, 0.2, 0.22, 0.0)]
	var positions := [[-160.0, 1.0], [-95.0, 1.0], [120.0, 1.0], [185.0, 1.0], [-140.0, -1.0], [90.0, -1.0],
			[150.0, -1.0], [-230.0, -1.0], [260.0, 1.0]]
	for i in positions.size():
		var ps: Array = positions[i]
		var centre := c + dir * float(ps[0]) + nrm * float(ps[1]) * (DEMI_SEINE - 8.0)
		var base := Basis(Vector3(dir.x, 0, dir.y), Vector3.UP, Vector3(nrm.x, 0, nrm.y))
		var lg := 30.0 + float(i % 3) * 8.0
		var coque: Color = couleurs[i % couleurs.size()]
		var p := _v(centre, d.y_eau)
		m.boite(Transform3D(base, p + Vector3.UP * 0.6), Vector3(lg * 0.5, 1.0, 2.6), coque, AMB, 0.0)
		m.boite(Transform3D(base, p + Vector3.UP * 2.3), Vector3(lg * 0.32, 0.8, 2.1), Color(0.85, 0.83, 0.78, 0.0), AMB, 0.0)
		m.boite(Transform3D(base, p + Vector3.UP * 2.35 + base.z * 2.12), Vector3(lg * 0.3, 0.3, 0.02),
				Color(1.0, 0.82, 0.55, 1.0), AMB, OutilsAirLibre.LAMPE_NUIT * 0.5)


## Anneau de toits très loin (horizon de la ville), centré sur l'origine : l'extérieur le
## déplace sous la caméra. Silhouettes dans la brume, fenêtres éclairées la nuit.
static func horizon() -> MeshInstance3D:
	var f := MaillageMonde.new()
	var n := 90
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * (float(i) + 0.85) / float(n)
		var r := 1150.0 + 120.0 * fposmod(sin(float(i) * 12.9898) * 43758.5, 1.0)
		var r2 := r + 30.0
		var poly := PackedVector2Array([Vector2(cos(a0), sin(a0)) * r, Vector2(cos(a1), sin(a1)) * r,
				Vector2(cos(a1), sin(a1)) * r2, Vector2(cos(a0), sin(a0)) * r2])
		var h := 20.0 + 25.0 * fposmod(cos(float(i) * 78.233) * 4375.85, 1.0)
		BatimentsExterieur.ajouter(f, {"p": poly, "h": h, "sol": -6.0, "type": "apartments", "nom": "",
				"id": "horizon_%d" % i, "h_min": 0.0, "toit": ""})
	var mi := MeshInstance3D.new()
	mi.name = "Horizon"
	mi.mesh = f.vers_mesh()
	mi.material_override = TuileExterieur.materiau_facade()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2000.0
	return mi
