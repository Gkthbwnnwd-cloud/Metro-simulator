class_name DonneesExterieur
extends RefCounted
## Données de l'extérieur (data/lines/<ID>_environnement.json, contrat donnees_ligne.md),
## converties dans le repère de Godot (x = est, z = -nord) et rangées par tuiles de 200 m :
## bâtiments, rues, arbres, espaces verts, berges, voies ferrées ; eau de la Seine ; grilles
## d'altitude IGN (hauteur(x, z)) ; axe de la ligne (pour creuser le sol des tranchées).
## Chargé une seule fois par ligne (cache).

const TAILLE_TUILE := 200.0
const RUES_VOITURES := ["primary", "secondary", "tertiary", "residential", "unclassified", "living_street",
		"primary_link", "secondary_link", "tertiary_link"]

static var _cache := {}

var batiments: Array = [] # {p: PackedVector2Array, h, sol, type, toit, nom, id, h_min}
var rues: Array = [] # {p: PackedVector2Array, l, type, nom, pont: bool, sens_unique: bool, y: PackedFloat32Array}
var eau: Array[PackedVector2Array] = []
var berges: Array[PackedVector2Array] = []
var verts: Array = [] # {p: PackedVector2Array, type}
var rails: Array[PackedVector2Array] = []
var arbres := PackedVector3Array() # (x, hauteur, z)
var grilles: Array[Dictionary] = []
var tuiles := {} # Vector2i → {bat, rues (paires rue/segment), arbres, verts, rails, berges : PackedInt32Array}
var y_eau := -16.1
var y_pont := -10.2
var ligne: LineData
var _axe_tuiles := {} # Vector2i (cases de 25 m) → PackedInt32Array d'indices de points de l'axe


static func pour(p_ligne: LineData) -> DonneesExterieur:
	if p_ligne == null or p_ligne.id == "":
		return null
	if _cache.has(p_ligne.id):
		return _cache[p_ligne.id]
	var chemin := "res://data/lines/%s_environnement.json" % p_ligne.id
	var d: DonneesExterieur = null
	if FileAccess.file_exists(chemin):
		var brut: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		if typeof(brut) == TYPE_DICTIONARY:
			d = DonneesExterieur.new()
			d._lire(brut, p_ligne)
	_cache[p_ligne.id] = d
	return d


static func cle(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TAILLE_TUILE), floori(z / TAILLE_TUILE))


static func _poly(plat: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	var n := plat.size() >> 1
	p.resize(n)
	for i in n:
		p[i] = Vector2(float(plat[i * 2]), -float(plat[i * 2 + 1]))
	return p


func _ranger(k: Vector2i, champ: String, i: int) -> void:
	_ajouter(k, champ, [i])


## Ajoute des entiers à la liste `champ` de la tuile k (créée au besoin). Les PackedInt32Array
## sont copiés à la lecture : on relit, on complète, on réécrit.
func _ajouter(k: Vector2i, champ: String, valeurs: Array) -> void:
	if not tuiles.has(k):
		tuiles[k] = {"bat": PackedInt32Array(), "rues": PackedInt32Array(), "arbres": PackedInt32Array(),
				"verts": PackedInt32Array(), "rails": PackedInt32Array(), "berges": PackedInt32Array()}
	var t: PackedInt32Array = tuiles[k][champ]
	for v in valeurs:
		t.append(int(v))
	tuiles[k][champ] = t


func _lire(d: Dictionary, p_ligne: LineData) -> void:
	ligne = p_ligne
	for g in d.get("terrain", []):
		var gd: Dictionary = g
		grilles.append({"x0": float(gd["est0"]), "n0": float(gd["nord0"]), "pas": float(gd["pas_m"]),
				"nx": int(gd["nx"]), "ny": int(gd["ny"]), "z": PackedFloat32Array(gd["z"])})
	for s in p_ligne.sections:
		if str(s.get("type", "")) == "pont":
			var ref := p_ligne.altitude_reference_ngf
			y_eau = _f(s.get("altitude_eau_ngf_m"), ref - 16.1) - ref
			var pk_m := (float(s["pk_debut"]) + float(s["pk_fin"])) * 0.5
			y_pont = p_ligne.position_axe(pk_m).y - PontBercy.RAIL_SUR_ROUTE
	for b in d.get("batiments", []):
		var bd: Dictionary = b
		var p := _poly(bd.get("p", []))
		if p.size() < 3:
			continue
		batiments.append({"p": p, "h": _f(bd.get("h"), 12.0), "sol": _f(bd.get("sol"), 0.0),
				"type": str(bd.get("type", "yes")), "toit": str(bd.get("toit", "")), "nom": str(bd.get("nom", "")),
				"id": str(bd.get("id", "")), "h_min": _f(bd.get("h_min"), 0.0)})
		var c := Vector2.ZERO
		for v in p:
			c += v
		c /= float(p.size())
		_ranger(cle(c.x, c.y), "bat", batiments.size() - 1)
	for r in d.get("rues", []):
		_lire_rue(r)
	for e in d.get("eau", []):
		var p := _poly((e as Dictionary).get("p", []))
		if p.size() >= 3:
			eau.append(p)
	_lire_lignes(d.get("berges", []), berges, "berges")
	for v in d.get("espaces_verts", []):
		var p := _poly((v as Dictionary).get("p", []))
		if p.size() >= 3:
			verts.append({"p": p, "type": str((v as Dictionary).get("type", "grass"))})
			_ranger(cle(p[0].x, p[0].y), "verts", verts.size() - 1)
	for vf in d.get("voies_ferrees", []):
		var vd: Dictionary = vf
		if str(vd.get("layer", "0")).begins_with("-"):
			continue
		var p := _poly(vd.get("p", []))
		if p.size() >= 2:
			rails.append(p)
			_ranger(cle(p[0].x, p[0].y), "rails", rails.size() - 1)
	var a: Array = d.get("arbres", [])
	for i in a.size() / 3:
		var h: Variant = a[i * 3 + 2]
		arbres.append(Vector3(float(a[i * 3]), float(h) if h != null else 0.0, -float(a[i * 3 + 1])))
		_ranger(cle(float(a[i * 3]), -float(a[i * 3 + 1])), "arbres", arbres.size() - 1)
	for al in d.get("alignements_arbres", []):
		var p := _poly((al as Dictionary).get("p", []))
		for v in p:
			arbres.append(Vector3(v.x, 0.0, v.y))
			_ranger(cle(v.x, v.y), "arbres", arbres.size() - 1)
	_indexer_axe()


func _lire_rue(r: Dictionary) -> void:
	var p := _poly(r.get("p", []))
	if p.size() < 2 or str(r.get("type", "")) == "steps":
		return
	var pont := str(r.get("pont", "")) == "yes"
	var nom := str(r.get("nom", ""))
	var rue := {"p": p, "l": _f(r.get("l"), 6.0), "type": str(r.get("type", "")), "nom": nom, "pont": pont,
			"sens_unique": str(r.get("sens_unique", "")) == "yes"}
	# Altitude de chaque point : sol IGN ; sur un pont, interpolée entre les deux bouts
	# (le pont de Bercy, construit avec la ligne, a sa chaussée à y_pont).
	var y := PackedFloat32Array()
	var y0 := hauteur(p[0].x, p[0].y, 0.0)
	var y1 := hauteur(p[p.size() - 1].x, p[p.size() - 1].y, y0)
	var total := 0.0
	for i in range(1, p.size()):
		total += p[i].distance_to(p[i - 1])
	var cumul := 0.0
	for i in p.size():
		if i > 0:
			cumul += p[i].distance_to(p[i - 1])
		if not pont:
			y.append(hauteur(p[i].x, p[i].y, y0))
		elif nom.contains("Pont de Bercy"):
			y.append(y_pont)
		else:
			y.append(lerpf(y0, y1, cumul / maxf(total, 0.01)))
	rue["y"] = y
	rue["pont_bercy"] = pont and nom.contains("Pont de Bercy")
	rues.append(rue)
	var ir := rues.size() - 1
	for i in p.size() - 1:
		var m := (p[i] + p[i + 1]) * 0.5
		_ajouter(cle(m.x, m.y), "rues", [ir, i])


func _lire_lignes(source: Array, cible: Array[PackedVector2Array], champ: String) -> void:
	for e in source:
		var p := _poly((e as Dictionary).get("p", []))
		if p.size() >= 2:
			cible.append(p)
			_ranger(cle(p[0].x, p[0].y), champ, cible.size() - 1)


## Altitude du sol (repère du rail) en (x, z) d'après les grilles IGN ; `defaut` hors grilles.
func hauteur(x: float, z: float, defaut: float = 0.0) -> float:
	var nord := -z
	for g in grilles:
		var pas: float = g["pas"]
		var fi := (x - float(g["x0"])) / pas
		var fj := (nord - float(g["n0"])) / pas
		var nx: int = g["nx"]
		var ny: int = g["ny"]
		if fi < 0.0 or fj < 0.0 or fi > float(nx - 1) or fj > float(ny - 1):
			continue
		var i := mini(floori(fi), nx - 2)
		var j := mini(floori(fj), ny - 2)
		var tx := fi - float(i)
		var ty := fj - float(j)
		var zz: PackedFloat32Array = g["z"]
		var a := lerpf(zz[j * nx + i], zz[j * nx + i + 1], tx)
		var b := lerpf(zz[(j + 1) * nx + i], zz[(j + 1) * nx + i + 1], tx)
		return lerpf(a, b, ty)
	return defaut


## Vrai si (x, z) est sur l'eau de la Seine.
func sur_eau(x: float, z: float) -> bool:
	for p in eau:
		if Geometry2D.is_point_in_polygon(Vector2(x, z), p):
			return true
	return false


func _indexer_axe() -> void:
	for i in ligne.points.size():
		var v := ligne.points[i]
		var k := Vector2i(floori(v.x / 25.0), floori(v.z / 25.0))
		if not _axe_tuiles.has(k):
			_axe_tuiles[k] = PackedInt32Array()
		var t: PackedInt32Array = _axe_tuiles[k]
		t.append(i)
		_axe_tuiles[k] = t


## Point de l'axe le plus proche de (x, z) à moins de `rayon` m : {i, d, pk} ou {}.
func axe_proche(x: float, z: float, rayon: float) -> Dictionary:
	var meilleur := {}
	var dmin := rayon
	var k0 := Vector2i(floori(x / 25.0), floori(z / 25.0))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var k := k0 + Vector2i(di, dj)
			if not _axe_tuiles.has(k):
				continue
			for i in (_axe_tuiles[k] as PackedInt32Array):
				var v := ligne.points[i]
				var d := Vector2(v.x - x, v.z - z).length()
				if d < dmin:
					dmin = d
					meilleur = {"i": i, "d": d, "pk": ligne.pk_points[i], "rail": v.y}
	return meilleur


## Nombre lu dans les données OSM : la valeur peut être absente (null) ou mal formée.
static func _f(v: Variant, defaut: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return (v as String).to_float()
	return defaut
