class_name BatimentsExterieur
extends RefCounted
## Extrusion des emprises OSM des bâtiments à leur hauteur, pour world/exterieur/facade.gdshader.
## Encodage (propre aux façades) : UV = mètres (u le long du mur, v au-dessus du pied) ;
## UV2.x = 0 mur, 1 toit ; UV2.y = graine (fenêtres éclairées) ; COLOR.rgb = teinte ;
## COLOR.a = style (0 haussmannien, 0,33 pierre / brique, 0,66 moderne 1960-1980, 1 verre).
## Toits mansardés (brisis en zinc) sur les immeubles haussmanniens ; Accor Arena : pentes
## gazonnées. Le pied des murs descend 3 m sous le sol (pas de jour sur les pentes).

const HAUSSMANN := 0.0
const PIERRE := 0.33
const MODERNE := 0.66
const VERRE := 1.0
const TEINTES := {
	HAUSSMANN: [Color(0.86, 0.8, 0.68), Color(0.9, 0.85, 0.74), Color(0.82, 0.76, 0.64)],
	PIERRE: [Color(0.72, 0.5, 0.38), Color(0.8, 0.74, 0.64), Color(0.66, 0.44, 0.34)],
	MODERNE: [Color(0.82, 0.81, 0.78), Color(0.72, 0.7, 0.66), Color(0.9, 0.88, 0.84), Color(0.62, 0.6, 0.58)],
	VERRE: [Color(0.55, 0.62, 0.66), Color(0.5, 0.56, 0.6)],
}


## Style d'un bâtiment (heuristique : hauteur, type OSM, quartier, hasard stable).
static func style(b: Dictionary, x: float) -> float:
	var h: float = b["h"]
	var t: String = b["type"]
	var hasard := float(hash(str(b["id"])) % 1000) / 1000.0
	if h > 45.0 or t == "tower" or (t == "office" and h > 22.0):
		return VERRE
	if t in ["hospital", "school", "college", "church", "chapel", "government", "industrial"]:
		return PIERRE
	if t in ["apartments", "yes", "residential", "hotel", "house"] and h >= 12.0 and h <= 27.0:
		# Bel-Air (12e, x > 1000) : surtout haussmannien ; 13e : plus d'immeubles modernes.
		var part := 0.7 if x > 1000.0 else 0.35
		return HAUSSMANN if hasard < part else MODERNE
	return MODERNE if hasard < 0.75 else PIERRE


## Ajoute le bâtiment b (DonneesExterieur.batiments[i]) au maillage. Renvoie le nombre de sommets.
static func ajouter(m: MaillageMonde, b: Dictionary) -> int:
	var p: PackedVector2Array = b["p"]
	var n := p.size()
	var avant := m.nombre_sommets()
	var centre := Vector2.ZERO
	for v in p:
		centre += v
	centre /= float(n)
	var st := style(b, centre.x)
	var graine := float(hash(str(b["id"])) % 997) / 997.0
	var liste: Array = TEINTES[st]
	var teinte: Color = liste[hash(str(b["id"]) + "t") % liste.size()]
	var c := Color(teinte.r, teinte.g, teinte.b, st)
	var sol: float = b["sol"]
	var h: float = maxf(float(b["h"]), 3.0)
	var bas := sol - 3.0 + float(b["h_min"])
	# Jamais dans un tunnel ou une station souterraine (EmpriseLigne.bas_batiment).
	bas = maxf(bas, float(b.get("bas_min", -INF)))
	var arena := str(b["nom"]) == "Accor Arena"
	if arena:
		h = 30.0 # ~30 m : grandes pentes gazonnées presque depuis le sol, sommet vitré et métal
	var mansarde := (st == HAUSSMANN and n <= 40) or arena
	var h_brisis := 21.0 if arena else 3.0
	var h_mur := h - (h_brisis if mansarde else 0.0)
	var retrait := 17.0 if arena else 1.3
	var haut := PackedVector2Array()
	for v in p:
		haut.append(v + (centre - v).limit_length(retrait) if mansarde else v)
	# Sens des normales : polygone horaire ou antihoraire.
	var signe := 1.0 if _aire(p) > 0.0 else -1.0
	var u := 0.0
	for i in n:
		var a := p[i]
		var q := p[(i + 1) % n]
		var lg := a.distance_to(q)
		if lg < 0.05:
			continue
		var d := (q - a) / lg
		var nrm := Vector3(d.y, 0.0, -d.x) * signe
		var i0 := m.sommet(Vector3(a.x, bas, a.y), nrm, c, Vector2(u, bas - sol), 0.0, graine)
		m.sommet(Vector3(q.x, bas, q.y), nrm, c, Vector2(u + lg, bas - sol), 0.0, graine)
		m.sommet(Vector3(q.x, sol + h_mur, q.y), nrm, c, Vector2(u + lg, h_mur), 0.0, graine)
		m.sommet(Vector3(a.x, sol + h_mur, a.y), nrm, c, Vector2(u, h_mur), 0.0, graine)
		m.quad_idx(i0, i0 + 1, i0 + 2, i0 + 3)
		if mansarde:
			var ha := haut[i]
			var hq := haut[(i + 1) % n]
			var nb := (nrm + Vector3.UP * (retrait / h_brisis)).normalized()
			var cz := Color(0.42, 0.52, 0.3, st) if arena else c
			var j0 := m.sommet(Vector3(a.x, sol + h_mur, a.y), nb, cz, Vector2(u, 0.0), 1.0, graine)
			m.sommet(Vector3(q.x, sol + h_mur, q.y), nb, cz, Vector2(u + lg, 0.0), 1.0, graine)
			m.sommet(Vector3(hq.x, sol + h, hq.y), nb, cz, Vector2(u + lg, h_brisis), 1.0, graine)
			m.sommet(Vector3(ha.x, sol + h, ha.y), nb, cz, Vector2(u, h_brisis), 1.0, graine)
			m.quad_idx(j0, j0 + 1, j0 + 2, j0 + 3)
		u += lg
	_toit(m, haut, sol + h, Color(c.r, c.g, c.b, st), graine)
	return m.nombre_sommets() - avant


static func _aire(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func _toit(m: MaillageMonde, p: PackedVector2Array, y: float, c: Color, graine: float) -> void:
	var tri := Geometry2D.triangulate_polygon(p)
	var base := m.sommets.size()
	for v in p:
		m.sommet(Vector3(v.x, y, v.y), Vector3.UP, c, v, 1.0, graine)
	if tri.size() >= 3:
		for k in tri:
			m.indices.append(base + k)
	else:
		for i in range(1, p.size() - 1):
			m.indices.append_array(PackedInt32Array([base, base + i, base + i + 1]))
