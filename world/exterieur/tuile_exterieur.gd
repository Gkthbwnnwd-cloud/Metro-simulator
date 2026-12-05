class_name TuileExterieur
extends RefCounted
## Une tuile de 200 m de l'extérieur, construite par étapes (quelques ms par image) :
## sol (grille IGN au pas de 12,5 m, creusé au droit des tranchées, enfoncé sous l'eau),
## rues (chaussée, trottoirs), espaces verts, voies ferrées, berges, réverbères, bâtiments
## (un seul maillage, shader des façades), arbres (MultiMesh). Les détails (arbres,
## réverbères, trottoirs) ne sont affichés qu'à moins de DISTANCE_DETAILS m (niveau de détail).

const PAS_SOL := 12.5
## Toute maille de sol qui touche la tranchée (±4,75 m) a ses sommets à moins de
## 4,75 + 12,5·√2 ≈ 22,4 m de l'axe : ils sont tous abaissés (murs et abords les cachent).
const RAYON_TRANCHEE := 22.5
const RAYON_TUNNEL := 13.0 # m de part et d'autre de l'axe d'un tunnel : sol au-dessus de la voûte
const COUVERTURE_MIN := 0.8 # m de terre au moins au-dessus de la clé de voûte
const DISTANCE_DETAILS := 450.0
const DISTANCE_BATIMENTS := 1600.0
const PAR_ETAPE := 30 # bâtiments ou rues par étape
const AMB := PlanLigne.AMB_AIR
const C_SOL := Color(0.6, 0.58, 0.55, 0.375) # BETON clair : sol de la ville
const C_RUE := Color(0.38, 0.38, 0.39, 0.375)
const C_TROTTOIR := Color(0.68, 0.66, 0.62, 0.75)
const C_CYCLABLE := Color(0.55, 0.3, 0.26, 0.375)
const C_VERTS := {"grass": Color(0.33, 0.45, 0.22, 0.0), "park": Color(0.3, 0.43, 0.2, 0.0),
		"garden": Color(0.32, 0.46, 0.22, 0.0), "pitch": Color(0.3, 0.5, 0.25, 0.0),
		"playground": Color(0.72, 0.62, 0.45, 0.0), "scrub": Color(0.25, 0.35, 0.18, 0.0)}

static var _materiau_facade: ShaderMaterial = null
static var _arbres_mesh: Array[ArrayMesh] = []

var cle := Vector2i.ZERO
var noeud: Node3D
var batiments_construits := 0
var sommets := 0
var fini := false
var _d: DonneesExterieur
var _materiau: Material
var _sol := MaillageMonde.new()
var _proche := MaillageMonde.new()
var _facades := MaillageMonde.new()
var _phase := 0
var _i := 0


static func materiau_facade() -> ShaderMaterial:
	if _materiau_facade == null:
		_materiau_facade = ShaderMaterial.new()
		_materiau_facade.shader = load("res://world/exterieur/facade.gdshader") as Shader
		MeteoMonde.inscrire(_materiau_facade)
	return _materiau_facade


func _init(p_d: DonneesExterieur, p_cle: Vector2i, materiau: Material) -> void:
	_d = p_d
	cle = p_cle
	_materiau = materiau
	noeud = Node3D.new()
	noeud.name = "Tuile_%d_%d" % [cle.x, cle.y]


## Avance la construction pendant au plus `budget_us` µs. Renvoie vrai quand c'est fini.
func etape(budget_us: int) -> bool:
	var debut := Time.get_ticks_usec()
	var t: Dictionary = _d.tuiles.get(cle, {})
	while not fini and Time.get_ticks_usec() - debut < budget_us:
		match _phase:
			0:
				_construire_sol()
				_phase = 1
			1:
				var r: PackedInt32Array = t.get("rues", PackedInt32Array())
				var fin := mini(_i + PAR_ETAPE * 2, r.size())
				while _i < fin:
					_segment(int(r[_i]), int(r[_i + 1]))
					_i += 2
				if _i >= r.size():
					_phase = 2
					_i = 0
			2:
				_verts_rails_berges(t)
				_phase = 3
			3:
				var bl: PackedInt32Array = t.get("bat", PackedInt32Array())
				var fin := mini(_i + PAR_ETAPE, bl.size())
				while _i < fin:
					var bat: Dictionary = _d.batiments[bl[_i]]
					if not bat.has("bas_min"):
						bat["bas_min"] = EmpriseLigne.bas_batiment(_d, bat, -INF)
					BatimentsExterieur.ajouter(_facades, bat)
					batiments_construits += 1
					_i += 1
				if _i >= bl.size():
					_phase = 4
			_:
				_arbres(t.get("arbres", PackedInt32Array()))
				_finir()
	return fini


func _finir() -> void:
	_instance(noeud, "Sol", _sol, _materiau, DISTANCE_BATIMENTS)
	_instance(noeud, "Details", _proche, _materiau, DISTANCE_DETAILS)
	_instance(noeud, "Batiments", _facades, materiau_facade(), DISTANCE_BATIMENTS)
	sommets = _sol.nombre_sommets() + _proche.nombre_sommets() + _facades.nombre_sommets()
	noeud.set_meta("sommets", sommets)
	noeud.set_meta("batiments", batiments_construits)
	fini = true


static func _instance(parent: Node3D, nom: String, m: MaillageMonde, mat: Material, portee: float) -> void:
	if m.nombre_sommets() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m.vers_mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = portee
	parent.add_child(mi)


func _h(x: float, z: float) -> float:
	return _d.hauteur(x, z, 0.0)


## Grille du sol : altitude IGN ; sous l'eau, 2 m plus bas (l'eau la recouvre) ; au droit
## d'une tranchée ou d'une rampe, sous le rail (les murs et abords de la ligne la couvrent).
func _construire_sol() -> void:
	var x0 := float(cle.x) * DonneesExterieur.TAILLE_TUILE
	var z0 := float(cle.y) * DonneesExterieur.TAILLE_TUILE
	var n := int(DonneesExterieur.TAILLE_TUILE / PAS_SOL) + 1
	var base := _sol.sommets.size()
	var dedans := PackedByteArray()
	_genre_sol = PackedByteArray()
	for j in n:
		for i in n:
			var x := x0 + float(i) * PAS_SOL
			var z := z0 + float(j) * PAS_SOL
			var y := _d.hauteur(x, z, NAN)
			dedans.append(0 if is_nan(y) else 1)
			var genre := 0
			if is_nan(y):
				y = 0.0
			elif _d.sur_eau(x, z):
				y = minf(y, _d.y_eau - 2.0)
			else:
				y = _sol_pres_de_la_ligne(x, z, y)
				genre = _dernier_genre
			_genre_sol.append(genre)
			_sol.sommet(Vector3(x, y, z), Vector3.UP, C_SOL, Vector2(x, z), AMB, 0.0)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			if dedans[a] and dedans[a + 1] and dedans[a + n] and dedans[a + n + 1] \
					and not _a_cheval(PackedInt32Array([a, a + 1, a + n, a + n + 1])):
				_sol.quad_idx(base + a, base + a + 1, base + a + n + 1, base + a + n)


## Genre de chaque sommet du sol : 0 normal, 1 relevé au-dessus d'un tunnel, 2 abaissé
## sous le rail d'une tranchée. Une maille qui relie un sommet relevé à un sommet abaissé
## est à cheval sur une tête de tunnel : sa pente boucherait la sortie (écran gris à
## Bel-Air). On ne la construit pas : le portail et les murs de la tranchée cachent le vide.
var _genre_sol := PackedByteArray()


func _a_cheval(idx: PackedInt32Array) -> bool:
	var releve := false
	var abaisse := false
	for i in idx:
		releve = releve or _genre_sol[i] == 1
		abaisse = abaisse or _genre_sol[i] == 2
	return releve and abaisse


## Sol au droit de la ligne :
## - tranchée ou rampe (air libre, rail sous le sol) : TOUS les sommets à moins de
##   RAYON_TRANCHEE de l'axe passent sous le rail, pour qu'aucune maille ne recouvre la
##   tranchée (sinon : « couvercle » d'herbe au-dessus des voies, caméra qui le traverse) ;
## - tunnel peu profond (Bel-Air → Daumesnil, rampe de Bercy) : le sol remonte au-dessus de
##   la voûte, sinon il la traverse (herbe dans le tunnel, écran gris dans la cabine).
func _sol_pres_de_la_ligne(x: float, z: float, y: float) -> float:
	_dernier_genre = 0
	var ax := _d.axe_proche(x, z, RAYON_TRANCHEE)
	if ax.is_empty():
		return y
	var rail := float(ax["rail"])
	if _d.ligne.air_libre(float(ax["pk"])):
		if rail < y + 1.0:
			_dernier_genre = 2
			return minf(y, rail - 0.6)
		return y
	_dernier_genre = 1 # au-dessus d'un tunnel (relevé ou non) : voir _a_cheval()
	if float(ax["d"]) < RAYON_TUNNEL:
		return maxf(y, rail + EmpriseLigne.hauteur_ouvrage(_d.ligne, float(ax["pk"])) + COUVERTURE_MIN)
	return y


var _dernier_genre := 0 # genre du dernier sommet calculé par _sol_pres_de_la_ligne


## Un segment de rue : chaussée (ou allée), trottoirs des rues à voitures, réverbères.
func _segment(ir: int, s: int) -> void:
	var r: Dictionary = _d.rues[ir]
	if bool(r["pont_bercy"]):
		return # chaussée du pont construite avec la ligne (PontBercyRoutier)
	var p: PackedVector2Array = r["p"]
	var ys: PackedFloat32Array = r["y"]
	var a := p[s]
	var b := p[s + 1]
	var t: String = r["type"]
	var l: float = r["l"]
	var voitures := t in DonneesExterieur.RUES_VOITURES
	var c := C_RUE
	var dy := 0.08 if t.begins_with("primary") else 0.06
	if t in ["footway", "pedestrian", "path"]:
		c = C_TROTTOIR
		dy = 0.1
		l = maxf(l, 2.0)
	elif t == "cycleway":
		c = C_CYCLABLE
	# Emprise de la ligne : rues remontées au-dessus des tunnels, omises dans la tranchée.
	EmpriseLigne.bande(_sol, _d, a, b, ys[s] + dy, ys[s + 1] + dy, -l * 0.5, l * 0.5, c)
	if voitures and not bool(r["pont"]):
		for sg in [-1.0, 1.0]:
			var g: float = sg
			EmpriseLigne.bande(_proche, _d, a, b, ys[s] + dy + 0.12, ys[s + 1] + dy + 0.12, g * l * 0.5, g * (l * 0.5 + 2.6), C_TROTTOIR)
		# Réverbères tous les ≈ 25 m (un côté sur deux).
		var lg := a.distance_to(b)
		var d := (b - a) / maxf(lg, 0.01)
		var nrm := Vector2(-d.y, d.x)
		var k := 12.0
		while k < lg:
			var sg := 1.0 if int(k / 25.0 + float(s)) % 2 == 0 else -1.0
			var pt := a + d * k + nrm * sg * (l * 0.5 + 0.6)
			var y := lerpf(ys[s], ys[s + 1], k / lg) + dy + 0.12
			y = maxf(y, EmpriseLigne.dessus_souterrain(_d, pt.x, pt.y))
			if EmpriseLigne.conflit_air_libre(_d, pt.x, pt.y, y, 1.5) != 0:
				k += 25.0
				continue
			OutilsAirLibre.reverbere(_proche, Vector3(pt.x, y, pt.y), -Vector3(nrm.x, 0, nrm.y) * sg, 6.0, AMB)
			k += 25.0


## Bande plate de a vers b entre les décalages latéraux o0 et o1 (m), altitudes ya → yb.
static func _bande(m: MaillageMonde, a: Vector2, b: Vector2, ya: float, yb: float, o0: float, o1: float, c: Color) -> void:
	var lg := a.distance_to(b)
	if lg < 0.05:
		return
	var d := (b - a) / lg
	var nrm := Vector2(-d.y, d.x)
	var pa0 := a + nrm * o0
	var pa1 := a + nrm * o1
	var pb0 := b + nrm * o0
	var pb1 := b + nrm * o1
	m.quad(Vector3(pa0.x, ya, pa0.y), Vector3(pa1.x, ya, pa1.y), Vector3(pb1.x, yb, pb1.y), Vector3(pb0.x, yb, pb0.y),
			Vector3.UP, c, AMB, 0.0, Vector2.ZERO, Vector2(absf(o1 - o0), lg))


func _verts_rails_berges(t: Dictionary) -> void:
	for iv in (t.get("verts", PackedInt32Array()) as PackedInt32Array):
		var v: Dictionary = _d.verts[iv]
		var p: PackedVector2Array = v["p"]
		var c: Color = C_VERTS.get(str(v["type"]), Color(0.32, 0.44, 0.22, 0.0))
		var tri := Geometry2D.triangulate_polygon(p)
		var base := _sol.sommets.size()
		for q in p:
			_sol.sommet(Vector3(q.x, _h(q.x, q.y) + 0.1, q.y), Vector3.UP, c, q, AMB, 0.0)
		for k in tri:
			_sol.indices.append(base + k)
	for ir in (t.get("rails", PackedInt32Array()) as PackedInt32Array):
		var p: PackedVector2Array = _d.rails[ir]
		for i in p.size() - 1:
			var ya := _h(p[i].x, p[i].y) + 0.05
			var yb := _h(p[i + 1].x, p[i + 1].y) + 0.05
			_bande(_sol, p[i], p[i + 1], ya, yb, -1.6, 1.6, OutilsAirLibre.C_BALLAST)
			for o in [-0.72, 0.72]:
				var of: float = o
				_bande(_proche, p[i], p[i + 1], ya + 0.15, yb + 0.15, of - 0.04, of + 0.04, Color(0.4, 0.36, 0.33, 0.5))
	for ib in (t.get("berges", PackedInt32Array()) as PackedInt32Array):
		var p: PackedVector2Array = _d.berges[ib]
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var ya := maxf(_h(a.x, a.y), _d.y_eau + 1.0)
			var yb := maxf(_h(b.x, b.y), _d.y_eau + 1.0)
			var d := (b - a).normalized()
			var nrm := Vector3(-d.y, 0.0, d.x)
			_sol.quad(Vector3(a.x, _d.y_eau - 1.0, a.y), Vector3(b.x, _d.y_eau - 1.0, b.y), Vector3(b.x, yb + 0.6, b.y),
					Vector3(a.x, ya + 0.6, a.y), nrm, OutilsAirLibre.C_PIERRE, AMB, 0.0, Vector2(0, _d.y_eau),
					Vector2(a.distance_to(b), ya - _d.y_eau))


## Arbres (platanes surtout) : deux modèles en MultiMesh, taille d'après les données.
func _arbres(liste: PackedInt32Array) -> void:
	if liste.is_empty():
		return
	var par_modele: Array = [[], []]
	for ia in liste:
		var a := _d.arbres[ia]
		var h := a.y if a.y > 1.0 else 11.0 + float(ia % 7)
		var y := _h(a.x, a.z)
		var k_lib := EmpriseLigne.echelle_arbre(_d, a.x, a.z, y, 3.6 * h / 12.0)
		if k_lib < 0.5:
			continue # pied dans l'emprise de la ligne (tranchée, viaduc) ou trop serré contre elle
		# Arbre serré : plus petit en entier (un houppier étiré en fuseau paraît suspendu).
		var basis := Basis(Vector3.UP, float(ia) * 2.4).scaled(Vector3.ONE * (h / 12.0 * k_lib))
		(par_modele[ia % 2] as Array).append(Transform3D(basis, Vector3(a.x, y, a.z)))
	for k in 2:
		var l: Array = par_modele[k]
		if l.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = modele_arbre(k)
		mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, l[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Arbres_%d" % k
		mmi.multimesh = mm
		mmi.material_override = _materiau
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = DISTANCE_DETAILS + 150.0
		noeud.add_child(mmi)
	noeud.set_meta("arbres", liste.size())


## Arbre de 12 m : tronc clair (platane) et houppier en deux masses à facettes.
static func modele_arbre(k: int) -> ArrayMesh:
	while _arbres_mesh.size() <= k:
		var m := MaillageMonde.new()
		var v := _arbres_mesh.size()
		OutilsAirLibre.colonne(m, Vector3.ZERO, 5.0, 0.25, 0.18, 6, Color(0.62, 0.58, 0.48, 0.0), AMB)
		var vert := Color(0.27, 0.4, 0.18, 0.0) if v == 0 else Color(0.34, 0.44, 0.2, 0.0)
		for masse in [[Vector3(0, 7.5, 0), 3.6], [Vector3(0.8, 9.6, 0.4), 2.7]]:
			var ms: Array = masse
			_boule(m, ms[0], float(ms[1]) * (1.0 if v == 0 else 0.85), vert)
		_arbres_mesh.append(m.vers_mesh())
	return _arbres_mesh[k]


## Masse à facettes (octaèdre étiré, 8 faces) : légère, lisible de loin.
static func _boule(m: MaillageMonde, c: Vector3, r: float, couleur: Color) -> void:
	var pts := [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
	var haut := c + Vector3.UP * r * 0.95
	var bas := c - Vector3.UP * r * 0.7
	for i in 4:
		var a: Vector3 = c + pts[i]
		var b: Vector3 = c + pts[(i + 1) % 4]
		for sommet in [haut, bas]:
			var s: Vector3 = sommet
			var n := (a - c + b - c + s - c).normalized()
			var i0 := m.sommet(a, n, couleur, Vector2.ZERO, AMB, 0.0)
			m.sommet(b, n, couleur, Vector2.ONE, AMB, 0.0)
			m.sommet(s, n, couleur, Vector2(0.5, 1.0), AMB, 0.0)
			m.indices.append_array(PackedInt32Array([i0, i0 + 1, i0 + 2]))
