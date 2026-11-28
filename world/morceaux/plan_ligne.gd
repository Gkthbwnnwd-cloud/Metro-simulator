class_name PlanLigne
extends RefCounted
## Plan de la ligne pour le monde 3D : zones de station, écartement des voies
## (quai central), ambiance lumineuse, plage de PK à construire.

const MARGE_ZONE := 10.0 # m de « station » au-delà de chaque bout de quai
const MARGE_CENTRAL := 35.0 # plus long : les voies s'écartent pour le quai central
const DEGAGEMENT := 1.35 # axe d'une voie → bord du quai
const LARGEUR_QUAI := 4.0 # quai latéral
const DEMI_QUAI_CENTRAL := 2.0
const ESPACE_LAMPES := 25.0
const AMB_STATION := 0.62
const AMB_TUNNEL := 0.2

var trajet: Trajet
var ligne: LineData
## Une entrée par station : station, pk, demi_quai, central, debut, fin, ecart.
var zones: Array[Dictionary] = []
var pk_min := 0.0
var pk_max := 0.0


func _init(p_trajet: Trajet) -> void:
	trajet = p_trajet
	ligne = p_trajet.ligne
	var longueur := ligne.longueur()
	var a := trajet.pk_de_r(-200.0)
	var b := trajet.pk_de_r(trajet.r_fin() + 250.0)
	pk_min = clampf(minf(a, b), 0.0, longueur)
	pk_max = clampf(maxf(a, b), 0.0, longueur)
	for s in ligne.stations:
		var st: Dictionary = s
		var pk: float = float(st["pk"])
		var demi: float = float(st.get("longueur_quai_m", 90.0)) * 0.5
		var central: bool = str(st.get("type_quai", "lateral")) == "central"
		var marge: float = MARGE_CENTRAL if central else MARGE_ZONE
		var ecart_max: float = 0.0
		if central:
			ecart_max = maxf(DEMI_QUAI_CENTRAL + DEGAGEMENT - ligne.entraxe * 0.5, 0.0)
		zones.append({
			"station": st, "pk": pk, "demi_quai": demi, "central": central,
			"debut": pk - demi - marge, "fin": pk + demi + marge, "ecart": ecart_max,
		})


## Zone de station (géométrie) contenant pk, ou {} en tunnel.
func zone_a(pk: float) -> Dictionary:
	for z in zones:
		if pk >= float(z["debut"]) and pk <= float(z["fin"]):
			return z
	return {}


## Vrai si pk est le long d'un quai (± MARGE_ZONE) : sens du contrat zone().
func en_station(pk: float) -> bool:
	for z in zones:
		if absf(pk - float(z["pk"])) <= float(z["demi_quai"]) + MARGE_ZONE:
			return true
	return false


## Écartement supplémentaire de chaque voie vers l'extérieur (quai central seulement).
func ecart(pk: float) -> float:
	var z := zone_a(pk)
	if z.is_empty() or not bool(z["central"]):
		return 0.0
	var qd: float = float(z["pk"]) - float(z["demi_quai"])
	var qf: float = float(z["pk"]) + float(z["demi_quai"])
	var montee := smoothstep(float(z["debut"]), qd - 5.0, pk)
	var descente := 1.0 - smoothstep(qf + 5.0, float(z["fin"]), pk)
	return float(z["ecart"]) * montee * descente


## Ambiance lumineuse de zone (avant luminosite_tunnel) : forte en station,
## faible en tunnel avec des flaques de lumière autour des lampes et vers les stations.
func ambiance(pk: float) -> float:
	if not zone_a(pk).is_empty():
		return AMB_STATION
	var m := fposmod(pk, ESPACE_LAMPES)
	var d := minf(m, ESPACE_LAMPES - m)
	var amb := AMB_TUNNEL + 0.16 * exp(-d * d / 10.0)
	var dz := INF
	for z in zones:
		dz = minf(dz, minf(absf(pk - float(z["debut"])), absf(pk - float(z["fin"]))))
	amb += 0.45 * exp(-dz / 12.0)
	return minf(amb, AMB_STATION)


## Découpe [a, b] en morceaux homogènes : "tunnel", "station" (hors quai) ou "quai".
func decouper(a: float, b: float) -> Array[Dictionary]:
	var coupes: Array[float] = [a, b]
	for z in zones:
		var pk: float = float(z["pk"])
		var demi: float = float(z["demi_quai"])
		for c in [float(z["debut"]), float(z["fin"]), pk - demi, pk + demi]:
			var cf: float = c
			if cf > a + 0.01 and cf < b - 0.01:
				coupes.append(cf)
	coupes.sort()
	var pieces: Array[Dictionary] = []
	for i in coupes.size() - 1:
		var pa: float = coupes[i]
		var pb: float = coupes[i + 1]
		if pb - pa < 0.01:
			continue
		var milieu := (pa + pb) * 0.5
		var z := zone_a(milieu)
		var type := "tunnel"
		if not z.is_empty():
			type = "quai" if absf(milieu - float(z["pk"])) < float(z["demi_quai"]) else "station"
		pieces.append({"a": pa, "b": pb, "type": type, "zone": z})
	return pieces
