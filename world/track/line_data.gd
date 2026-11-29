class_name LineData
extends RefCounted
## Données d'une ligne (voir docs/contrats/donnees_ligne.md).
## Coordonnées Godot : x = est, y = altitude du rail, z = -nord.
## PK = distance cumulée le long de l'axe depuis le premier point.

var id := ""
var nom := ""
var entraxe := 3.3
var points := PackedVector3Array()
var pk_points := PackedFloat64Array()
var stations: Array = []
var limites: Array = []
var courbes: Array = []
var profil: Array = []
var extremites: Array = []
var vitesse_defaut_kmh := 70.0
## Ligne 6 (facultatif, voir docs/contrats/donnees_ligne.md) : sections contiguës
## {pk_debut, pk_fin, type ∈ tunnel/tranchee/rampe/viaduc/pont, …}, rues et cours d'eau
## franchis, stations sur viaduc, altitude du sol au droit de chaque point de l'axe.
## Sans « sections » (ligne 1), toute la ligne est en tunnel.
var sections: Array = []
var franchissements: Array = []
var stations_aeriennes: Array = []
var sol_points := PackedFloat32Array()
var altitude_reference_ngf := 0.0


static func charger(chemin: String) -> LineData:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Données de ligne illisibles : " + chemin)
		return LineData.new()
	return depuis_dict(d)


static func depuis_dict(d: Dictionary) -> LineData:
	var l := LineData.new()
	l.id = d.get("id", "")
	l.nom = d.get("nom", "")
	l.entraxe = d.get("entraxe_voies_m", 3.3)
	var cumul := 0.0
	for p in d.get("axe", {}).get("points", []):
		var v := Vector3(float(p[0]), float(p[2]), -float(p[1]))
		if l.points.size() > 0:
			cumul += v.distance_to(l.points[l.points.size() - 1])
		l.points.append(v)
		l.pk_points.append(cumul)
	l.stations = d.get("stations", [])
	l.stations.sort_custom(func(a, b): return a["pk"] < b["pk"])
	l.limites = d.get("limites_vitesse", [])
	l.courbes = d.get("courbes", [])
	l.profil = d.get("profil", [])
	l.extremites = d.get("voies_extremites", [])
	l.sections = d.get("sections", [])
	l.sections.sort_custom(func(a, b): return float(a["pk_debut"]) < float(b["pk_debut"]))
	l.franchissements = d.get("franchissements", [])
	l.stations_aeriennes = d.get("stations_aeriennes", [])
	l.altitude_reference_ngf = float(d.get("altitude_reference_ngf_m", 0.0))
	var sol: Array = d.get("axe", {}).get("sol", [])
	if sol.size() == l.points.size():
		for v in sol:
			l.sol_points.append(float(v) if v != null else NAN)
	return l


func longueur() -> float:
	return pk_points[pk_points.size() - 1] if pk_points.size() > 0 else 0.0


func _indice(pk: float) -> int:
	# Recherche dichotomique du segment [i, i+1] contenant pk.
	var bas := 0
	var haut := pk_points.size() - 1
	while haut - bas > 1:
		var m := (bas + haut) >> 1
		if pk_points[m] <= pk:
			bas = m
		else:
			haut = m
	return bas


## Position sur l'axe (milieu entre les deux voies).
func position_axe(pk: float) -> Vector3:
	if points.size() < 2:
		return Vector3.ZERO
	pk = clampf(pk, 0.0, longueur())
	var i := _indice(pk)
	var longueur_seg := pk_points[i + 1] - pk_points[i]
	var t := 0.0 if longueur_seg <= 0.0 else (pk - pk_points[i]) / longueur_seg
	return points[i].lerp(points[i + 1], t)


## Direction de l'axe dans le sens des PK croissants (lissée sur ± 5 m).
func tangente(pk: float) -> Vector3:
	var a := position_axe(pk - 5.0)
	var b := position_axe(pk + 5.0)
	var t := b - a
	return t.normalized() if t.length() > 0.001 else Vector3.FORWARD


## Vecteur horizontal vers la droite, dans le sens des PK croissants.
func droite(pk: float) -> Vector3:
	var t := tangente(pk)
	var d := t.cross(Vector3.UP)
	return d.normalized() if d.length() > 0.001 else Vector3.RIGHT


## Repère 3D d'un point de la voie empruntée dans un sens donné (+1 ou -1).
## Circulation à droite : sens +1 → voie 1 à droite de l'axe ; sens -1 → voie 2.
## Le -Z local du repère pointe dans le sens de marche.
func transform_voie(pk: float, sens: int, decalage_lateral: float = 0.0) -> Transform3D:
	var cote := entraxe * 0.5 * float(sens)
	var origine := position_axe(pk) + droite(pk) * (cote + decalage_lateral * float(sens))
	var avant := tangente(pk) * float(sens)
	var base := Basis.looking_at(avant, Vector3.UP)
	return Transform3D(base, origine)


func limite_kmh(pk: float) -> float:
	for l in limites:
		if pk >= l["pk_debut"] and pk < l["pk_fin"]:
			return float(l["kmh"])
	return vitesse_defaut_kmh


## Pente en ‰ dans le sens des PK croissants.
func pente(pk: float) -> float:
	for p in profil:
		if pk >= p["pk_debut"] and pk < p["pk_fin"]:
			return float(p["pente_pour_mille"])
	return 0.0


## Rayon de courbe en m (0 = alignement droit).
func rayon(pk: float) -> float:
	for c in courbes:
		if pk >= c["pk_debut"] and pk < c["pk_fin"]:
			return float(c["rayon_m"])
	return 0.0


## Section de la ligne contenant pk ({} si la ligne n'a pas de sections).
func section_a(pk: float) -> Dictionary:
	var n := sections.size()
	if n == 0:
		return {}
	var bas := 0
	var haut := n - 1
	while bas < haut: # dernière section dont pk_debut <= pk
		var m := (bas + haut + 1) >> 1
		if float(sections[m]["pk_debut"]) <= pk:
			bas = m
		else:
			haut = m - 1
	return sections[bas]


## Type de section au PK : "tunnel", "tranchee", "rampe", "viaduc" ou "pont".
func section(pk: float) -> String:
	var s := section_a(pk)
	return str(s.get("type", "tunnel")) if not s.is_empty() else "tunnel"


## Vrai si la voie est à ciel ouvert (tout sauf "tunnel").
func air_libre(pk: float) -> bool:
	return section(pk) != "tunnel"


## Altitude du sol (même repère que le rail) au droit de l'axe ; sans donnée :
## 6 m au-dessus du rail (souterrain).
func sol(pk: float) -> float:
	if sol_points.size() != points.size() or points.size() < 2:
		return position_axe(pk).y + 6.0
	pk = clampf(pk, 0.0, longueur())
	var i := _indice(pk)
	var longueur_seg := pk_points[i + 1] - pk_points[i]
	var t := 0.0 if longueur_seg <= 0.0 else (pk - pk_points[i]) / longueur_seg
	var a := sol_points[i]
	var b := sol_points[i + 1]
	if is_nan(a) or is_nan(b):
		return position_axe(pk).y + 6.0
	return lerpf(a, b, t)


func station(id_station: String) -> Dictionary:
	for s in stations:
		if s["id"] == id_station:
			return s
	return {}
