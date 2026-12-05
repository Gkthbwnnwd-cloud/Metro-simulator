class_name VueVoyageurs
extends Node3D
## Dessin des voyageurs animés (VoyageursQuai) : silhouettes de world/station/voyageurs.gd
## (MultiMesh par variante, coût faible), tournées dans le sens de la marche, avec un
## léger balancement à chaque pas. La personne malvoyante a son propre maillage : manteau
## clair, et une canne blanche à pointe rouge qui balaie le sol devant elle.

const CAPACITE := VoyageursQuai.MAX_AGENTS + 120 # descendus + voyageurs qui attendent
const C_CANNE := Color(0.97, 0.97, 0.97, 1.0) # EMISSIF léger : bien visible
const C_POINTE := Color(0.8, 0.1, 0.1, 0.0)
const C_MANTEAU_MV := Color(0.55, 0.6, 0.66, 0.0)

var _mm: Array[MultiMeshInstance3D] = []
var _malvoyant: Node3D
var _canne: Node3D


func _init() -> void:
	name = "VueVoyageurs"
	for v in Voyageurs.PEAUX.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Voyageurs.maillage(v)
		mm.instance_count = CAPACITE
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = EclairageMonde.materiau()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mm.append(mmi)
	_malvoyant = Node3D.new()
	_malvoyant.name = "PersonneMalvoyante"
	var corps := MeshInstance3D.new()
	corps.mesh = maillage_malvoyant()
	corps.material_override = EclairageMonde.materiau()
	_malvoyant.add_child(corps)
	_canne = Node3D.new()
	_canne.position = Vector3(0.27, 0.82, 0.12) # main droite
	var c := MeshInstance3D.new()
	c.mesh = maillage_canne()
	c.material_override = EclairageMonde.materiau()
	_canne.add_child(c)
	_malvoyant.add_child(_canne)
	_malvoyant.visible = false
	add_child(_malvoyant)


## Silhouette de la personne malvoyante (pieds à l'origine, regard vers +Z).
static func maillage_malvoyant() -> ArrayMesh:
	var m := MaillageMonde.new()
	var id := Basis.IDENTITY
	var a := PlanLigne.AMB_STATION
	m.boite(Transform3D(id, Vector3(0, 0.42, 0)), Vector3(0.16, 0.42, 0.1), Voyageurs.JAMBES[0] as Color, a, 0.0)
	m.boite(Transform3D(id, Vector3(0, 1.15, 0)), Vector3(0.22, 0.32, 0.13), C_MANTEAU_MV, a, 0.0)
	m.boite(Transform3D(id, Vector3(0, 1.6, 0.01)), Vector3(0.09, 0.12, 0.1), Voyageurs.PEAUX[2] as Color, a, 0.0)
	m.boite(Transform3D(id, Vector3(0.24, 0.95, 0.06)), Vector3(0.05, 0.14, 0.05), C_MANTEAU_MV, a, 0.0) # bras tendu
	return m.vers_mesh()


## Canne blanche (1,25 m) : depuis la main (origine) vers le sol devant, pointe rouge.
static func maillage_canne() -> ArrayMesh:
	var m := MaillageMonde.new()
	var dir := Vector3(0.0, -0.82, 0.95).normalized()
	var longueur := 1.25
	var base := Basis(Vector3.RIGHT, dir, Vector3.RIGHT.cross(dir)) # axe y de la boîte = canne
	m.boite(Transform3D(base, dir * longueur * 0.5), Vector3(0.012, longueur * 0.5, 0.012), C_CANNE, PlanLigne.AMB_STATION, 0.6)
	m.boite(Transform3D(base, dir * (longueur - 0.06)), Vector3(0.016, 0.06, 0.016), C_POINTE, PlanLigne.AMB_STATION, 0.0)
	return m.vers_mesh()


func mettre_a_jour(vq: VoyageursQuai) -> void:
	var listes: Array = []
	for v in _mm.size():
		listes.append([])
	_malvoyant.visible = false
	if vq != null:
		for a in vq.agents:
			var tf := _transform(vq.geo, a)
			if bool(a["malvoyant"]):
				_malvoyant.visible = true
				_malvoyant.transform = tf
				var ang := vq.malvoyant.angle_canne() if vq.malvoyant != null else 0.0
				_canne.rotation = Vector3(0.0, ang, 0.0)
				continue
			(listes[int(a["variante"]) % _mm.size()] as Array).append(tf)
	for v in _mm.size():
		var mm := _mm[v].multimesh
		var l: Array = listes[v]
		var n := mini(l.size(), CAPACITE)
		for i in n:
			mm.set_instance_transform(i, l[i])
		mm.visible_instance_count = n


## Position et orientation d'un voyageur (repère du monde), petit rebond quand il marche.
static func _transform(geo: GeometriePieton, a: Dictionary) -> Transform3D:
	var pk := float(a["pk"])
	var p := geo.position_monde(pk, float(a["x"]), float(a["y"]))
	var d: Vector2 = a["dir"]
	var avant := (geo.ligne.tangente(pk) * d.x + geo.ligne.droite(pk) * d.y)
	avant.y = 0.0
	if avant.length() < 0.01:
		avant = geo.ligne.droite(pk)
	avant = avant.normalized()
	if bool(a["marche"]):
		p.y += absf(sin(float(a["phase"]))) * 0.03
	var base := Basis(Vector3.UP.cross(avant).normalized(), Vector3.UP, avant)
	return Transform3D(base, p)
