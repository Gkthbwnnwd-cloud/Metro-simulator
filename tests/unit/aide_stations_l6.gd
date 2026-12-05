extends RefCounted
## Aides communes aux tests des stations souterraines de la ligne 6 (agent Nation) :
## plan de toute la ligne, zones souterraines, morceaux construits, sommets d'un morceau
## (repère du monde), hauteurs des faces horizontales au-dessus d'un point.

const M6 := "res://data/lines/M6.json"

static var _plan_cache: PlanLigne = null


## Plan de toute la ligne 6 (Nation → Denfert-Rochereau), mis en cache.
static func plan() -> PlanLigne:
	if _plan_cache == null:
		var l := LineData.charger(M6)
		var ids: Array = []
		for s in l.stations:
			ids.append(str((s as Dictionary).get("id", "")))
		var def := {"nom": "essai", "sens": 1, "stations": [ids[0], ids[ids.size() - 1]]}
		_plan_cache = PlanLigne.new(Trajet.creer("test_l6_nation", def, l, 75.4))
	return _plan_cache


## Zones des stations souterraines (voûtées) de la ligne.
static func zones_souterraines(p: PlanLigne) -> Array:
	var liste: Array = []
	for z in p.zones:
		var zd: Dictionary = z
		if not bool(zd["air_libre"]) and p.ligne.section(float(zd["pk"])) == "tunnel":
			liste.append(zd)
	return liste


static func id_de(z: Dictionary) -> String:
	return str((z["station"] as Dictionary).get("id", ""))


## Numéros des morceaux de 50 m couvrant la zone (voûte comprise).
static func morceaux(z: Dictionary) -> Array[int]:
	var liste: Array[int] = []
	for k in range(floori(float(z["debut"]) / 50.0), floori(float(z["fin"]) / 50.0) + 1):
		if k >= 0:
			liste.append(k)
	return liste


## Tableaux du maillage principal d'un morceau construit (ou [] s'il est vide).
static func tableaux(n: Node3D) -> Array:
	var mi := n.get_node_or_null("Maillage") as MeshInstance3D
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return []
	return mi.mesh.surface_get_arrays(0)


## Faces presque horizontales (normale vers le haut) d'un morceau : liste de
## [a, b, c] (Vector3, repère du monde).
static func faces_horizontales(n: Node3D) -> Array:
	var t := tableaux(n)
	var liste: Array = []
	if t.is_empty():
		return liste
	var v: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	var no: PackedVector3Array = t[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = t[Mesh.ARRAY_INDEX]
	var o := n.position
	for i in range(0, idx.size(), 3):
		if absf(no[idx[i]].y) < 0.9:
			continue
		liste.append([v[idx[i]] + o, v[idx[i + 1]] + o, v[idx[i + 2]] + o])
	return liste


## Hauteurs des faces horizontales au-dessus du point (x, z) du monde.
static func hauteurs(faces: Array, x: float, z: float) -> Array:
	var ys := []
	var p := Vector2(x, z)
	for f in faces:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var c: Vector3 = f[2]
		if not Geometry2D.point_is_inside_triangle(p, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
			continue
		ys.append((a.y + b.y + c.y) / 3.0)
	return ys
