class_name CirculationExterieur
extends Node3D
## Voitures simples qui roulent sur les rues à voitures proches de la caméra (à droite de
## la chaussée, sens unique respecté), et quelques piétons sur les trottoirs et allées.
## Quatre MultiMesh de voitures (couleurs), un de piétons. Phares et feux arrière allumés
## la nuit (lampes « de nuit » du shader commun).

const NB_VOITURES := 64
const NB_PIETONS := 36
const RAYON := 380.0
const PERIODE_CHOIX := 2.0
const COULEURS := [Color(0.82, 0.82, 0.8, 0.0), Color(0.12, 0.12, 0.13, 0.0), Color(0.55, 0.08, 0.07, 0.0),
		Color(0.18, 0.28, 0.45, 0.0)]
const AMB := PlanLigne.AMB_AIR

var _d: DonneesExterieur
var _mm: Array[MultiMesh] = []
var _mm_pietons: MultiMesh
var _mobiles: Array[Dictionary] = [] # {rue, s (m le long), sens, v, pieton}
var _candidats_v := PackedInt32Array()
var _candidats_p := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _minuterie := 0.0
var _centre := Vector3.ZERO


func _init(p_d: DonneesExterieur, materiau: Material) -> void:
	name = "Circulation"
	_d = p_d
	_rng.seed = 6
	for k in COULEURS.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _voiture(COULEURS[k])
		mm.instance_count = NB_VOITURES / COULEURS.size()
		_mm.append(mm)
		_ajouter(mm, materiau, "Voitures_%d" % k)
	_mm_pietons = MultiMesh.new()
	_mm_pietons.transform_format = MultiMesh.TRANSFORM_3D
	_mm_pietons.mesh = Voyageurs.maillage(1)
	_mm_pietons.instance_count = NB_PIETONS
	_ajouter(_mm_pietons, materiau, "Pietons")
	for i in NB_VOITURES + NB_PIETONS:
		_mobiles.append({"rue": -1, "s": 0.0, "sens": 1.0, "v": 0.0, "pieton": i >= NB_VOITURES})


func _ajouter(mm: MultiMesh, materiau: Material, nom: String) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nom
	mmi.multimesh = mm
	mmi.material_override = materiau
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = RAYON
	add_child(mmi)


static func _voiture(c: Color) -> ArrayMesh:
	var m := MaillageMonde.new()
	var id := Basis.IDENTITY
	m.boite(Transform3D(id, Vector3(0, 0.62, 0)), Vector3(0.88, 0.38, 2.15), c, AMB, 0.0)
	m.boite(Transform3D(id, Vector3(0, 1.22, 0.15)), Vector3(0.8, 0.26, 1.15), Color(0.1, 0.12, 0.14, 0.0), AMB, 0.0)
	for x in [-0.6, 0.6]:
		var xf: float = x
		m.boite(Transform3D(id, Vector3(xf, 0.7, -2.16)), Vector3(0.16, 0.08, 0.02), Color(1.0, 0.95, 0.8, 1.0),
				AMB, OutilsAirLibre.LAMPE_NUIT)
		m.boite(Transform3D(id, Vector3(xf, 0.75, 2.16)), Vector3(0.14, 0.06, 0.02), Color(0.9, 0.05, 0.03, 1.0),
				AMB, OutilsAirLibre.LAMPE_NUIT * 0.6)
		for z in [-1.35, 1.35]:
			m.boite(Transform3D(id, Vector3(xf * 1.3, 0.3, float(z))), Vector3(0.1, 0.3, 0.3), Color(0.05, 0.05, 0.05, 0.0),
					AMB, 0.0)
	return m.vers_mesh()


## À chaque image : avance les mobiles ; toutes les 2 s, revoit les rues proches de `pos`.
func mettre_a_jour(pos: Vector3, delta: float) -> void:
	_minuterie -= delta
	if _minuterie <= 0.0 or _centre.distance_to(pos) > 120.0:
		_minuterie = PERIODE_CHOIX
		_centre = pos
		_choisir_rues(pos)
	var comptes := [0, 0, 0, 0]
	var np := 0
	for i in _mobiles.size():
		var mo: Dictionary = _mobiles[i]
		var pieton: bool = mo["pieton"]
		var cands := _candidats_p if pieton else _candidats_v
		if int(mo["rue"]) < 0 or float(mo["s"]) < 0.0 or float(mo["s"]) > _longueur(int(mo["rue"])):
			if cands.is_empty():
				continue
			_placer(mo, cands[_rng.randi() % cands.size()])
		mo["s"] = float(mo["s"]) + float(mo["v"]) * float(mo["sens"]) * delta
		var tf := _repere(mo)
		if pieton:
			if np < NB_PIETONS:
				_mm_pietons.set_instance_transform(np, tf)
				np += 1
		else:
			var k := i % COULEURS.size()
			if comptes[k] < _mm[k].instance_count:
				_mm[k].set_instance_transform(comptes[k], tf)
				comptes[k] += 1
	for k in _mm.size():
		_mm[k].visible_instance_count = comptes[k]
	_mm_pietons.visible_instance_count = np


func _choisir_rues(pos: Vector3) -> void:
	_candidats_v = PackedInt32Array()
	_candidats_p = PackedInt32Array()
	var vus := {}
	var c := DonneesExterieur.cle(pos.x, pos.z)
	for dj in range(-2, 3):
		for di in range(-2, 3):
			var t: Dictionary = _d.tuiles.get(c + Vector2i(di, dj), {})
			var r: PackedInt32Array = t.get("rues", PackedInt32Array())
			for k in range(0, r.size(), 2):
				var ir := r[k]
				if vus.has(ir):
					continue
				vus[ir] = true
				var rue: Dictionary = _d.rues[ir]
				var p0: Vector2 = (rue["p"] as PackedVector2Array)[0]
				if Vector2(pos.x, pos.z).distance_to(p0) > RAYON + 150.0:
					continue
				var t_rue: String = rue["type"]
				if t_rue in DonneesExterieur.RUES_VOITURES:
					_candidats_v.append(ir)
				elif t_rue in ["footway", "pedestrian"]:
					_candidats_p.append(ir)


func _longueur(ir: int) -> float:
	var rue: Dictionary = _d.rues[ir]
	if not rue.has("_lg"):
		var p: PackedVector2Array = rue["p"]
		var lg := 0.0
		for i in range(1, p.size()):
			lg += p[i].distance_to(p[i - 1])
		rue["_lg"] = lg
	return float(rue["_lg"])


func _placer(mo: Dictionary, ir: int) -> void:
	var rue: Dictionary = _d.rues[ir]
	var pieton: bool = mo["pieton"]
	var sens := 1.0 if bool(rue["sens_unique"]) or _rng.randf() < 0.5 else -1.0
	mo["rue"] = ir
	mo["sens"] = sens
	mo["s"] = _rng.randf() * _longueur(ir)
	mo["v"] = _rng.randf_range(1.0, 1.6) if pieton else _rng.randf_range(7.0, 13.0)
	mo["decal"] = _rng.randf_range(-1.0, 1.0) if pieton else maxf(float(rue["l"]) * 0.25, 1.4)


## Position et orientation d'un mobile le long de sa rue (à droite dans son sens).
func _repere(mo: Dictionary) -> Transform3D:
	var rue: Dictionary = _d.rues[int(mo["rue"])]
	var p: PackedVector2Array = rue["p"]
	var ys: PackedFloat32Array = rue["y"]
	var s := clampf(float(mo["s"]), 0.0, _longueur(int(mo["rue"])))
	var i := 0
	var t := 0.0
	while i < p.size() - 1:
		var lg := p[i].distance_to(p[i + 1])
		if s <= lg or i == p.size() - 2:
			t = clampf(s / maxf(lg, 0.01), 0.0, 1.0)
			break
		s -= lg
		i += 1
	var a := p[i]
	var b := p[mini(i + 1, p.size() - 1)]
	var d := (b - a).normalized() * float(mo["sens"])
	var droite := Vector2(-d.y, d.x)
	var q := a.lerp(b, t) + droite * float(mo.get("decal", 1.5))
	var y := lerpf(ys[i], ys[mini(i + 1, ys.size() - 1)], t) + 0.08
	# Comme la chaussée (EmpriseLigne.bande) : au-dessus des voûtes, jamais sur les voies.
	y = maxf(y, EmpriseLigne.dessus_souterrain(_d, q.x, q.y, 1.0) + 0.08)
	if EmpriseLigne.conflit_air_libre(_d, q.x, q.y, y, 1.0) == 1:
		y -= 1000.0 # rue coupée par la tranchée ou le viaduc : mobile caché
	var avant := Vector3(d.x, 0.0, d.y)
	if avant.length() < 0.01:
		avant = Vector3.FORWARD
	return Transform3D(Basis.looking_at(avant, Vector3.UP), Vector3(q.x, y, q.y))
