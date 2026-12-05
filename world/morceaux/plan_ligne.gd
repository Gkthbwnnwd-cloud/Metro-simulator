class_name PlanLigne
extends RefCounted
## Plan de la ligne pour le monde 3D : zones de station, écartement des voies
## (quai central), ambiance lumineuse, lampes de tunnel, signaux, aiguillages,
## plage de PK à construire.

const MARGE_ZONE := 10.0 # m de « station » (voûte) au-delà de chaque bout de quai
const MARGE_CENTRAL := 35.0 # plus long : les voies s'écartent pour le quai central
const DEGAGEMENT := 1.35 # axe d'une voie → bord du quai
const LARGEUR_QUAI := 4.0 # quai latéral
const DEMI_QUAI_CENTRAL := 2.0
const ESPACE_LAMPES := 25.0
const RAMPE_LUMIERE := 40.0 # m de tunnel éclairés en dégradé aux abords d'une station
const MARGE_SIGNAL := 14.0 # m entre le bout du quai et le signal de sortie
const AMB_STATION := 1.0
const AMB_TUNNEL := 0.0
## Air libre (contrat rendu : UV2.x > 1) : 1 → 2 = part de la lumière du jour (sortie de
## tunnel), 2 = plein air, 2 → 3 = sous un abri (verrière, marquise) éclairé en plus.
const AMB_AIR := 2.0
## Sous une verrière (3 = abri complet) ou une marquise : la nuit, les quais reçoivent presque
## l'éclairage d'une station souterraine (0,8 × LUM_STATION ; avant 2,75 et 2,4 donnaient
## 0,6 et 0,32 : quais aériens sombres la nuit, Bel-Air presque noir, captures du 05/12/2026).
const AMB_ABRI := 3.0
const AMB_MARQUISE := 2.85
const RAMPE_PORTAIL := 60.0 # m de tunnel éclairés par le jour derrière une tête de tunnel

var trajet: Trajet
var ligne: LineData
## Une entrée par station : station, pk, demi_quai, central, debut, fin, ecart.
var zones: Array[Dictionary] = []
## Signaux de sortie : {pk, sens (+1/-1), station (id), etat ("voie_libre")}.
var signaux: Array[Dictionary] = []
## Aiguillages (si les données en ont) : {pk, type ("bretelle"/"simple"), voie (0 = les deux,
## 1, 2), cote ("droite"/"gauche"), pointe ("sens1"/"sens2"), pk_voie1, pk_voie2}.
var aiguillages: Array[Dictionary] = []
## Têtes de tunnel : {pk, vers_ext (+1 : l'air libre est du côté des PK croissants)}.
var portails: Array[Dictionary] = []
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
			"air_libre": ligne.air_libre(pk), "situation": str(st.get("situation", "souterraine")),
		})
		for sens in [1, -1]:
			var sn: int = sens
			var pk_sig: float = pk + float(sn) * (demi + MARGE_SIGNAL)
			if pk_sig > 1.0 and pk_sig < longueur - 1.0:
				signaux.append({"pk": pk_sig, "sens": sn, "station": str(st.get("id", "")), "etat": "voie_libre"})
	_lire_aiguillages()
	for i in range(1, ligne.sections.size()):
		var t0 := str(ligne.sections[i - 1].get("type", "tunnel"))
		var t1 := str(ligne.sections[i].get("type", "tunnel"))
		if (t0 == "tunnel") != (t1 == "tunnel"):
			portails.append({"pk": float(ligne.sections[i]["pk_debut"]), "vers_ext": 1.0 if t0 == "tunnel" else -1.0})
	StyleStation.ajuster_plan(self) # styles des stations (Nation : quai central), agent Stations


## Le champ « aiguillages » est facultatif (ajouté par l'agent Données) : rien s'il manque.
## Si LineData ne le transporte pas encore, il est relu dans data/lines/<id>.json.
func _lire_aiguillages() -> void:
	var brut: Variant = null
	if "aiguillages" in ligne:
		brut = ligne.get("aiguillages")
	else:
		var chemin := "res://data/lines/%s.json" % ligne.id
		if ligne.id != "" and FileAccess.file_exists(chemin):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
			if typeof(d) == TYPE_DICTIONARY:
				brut = (d as Dictionary).get("aiguillages", [])
	if typeof(brut) != TYPE_ARRAY:
		return
	for e in brut:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = e
		if bool(d.get("hors_axe", false)):
			continue
		var pk: float = float(d.get("pk", 0.0))
		var entree := {"pk": pk, "type": str(d.get("type", "")), "voie": int(d.get("voie", 0)),
				"cote": str(d.get("cote", "droite")), "pointe": str(d.get("pointe", "sens1"))}
		var longueur: float = float(d.get("longueur_m", 30.0))
		entree["pk_voie1"] = float(d.get("pk_voie1", pk - longueur * 0.5))
		entree["pk_voie2"] = float(d.get("pk_voie2", pk + longueur * 0.5))
		aiguillages.append(entree)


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


## PK du point d'arrêt de la tête dans un sens (+1 / -1).
static func pk_repere(z: Dictionary, sens: float) -> float:
	return float(z["pk"]) + sens * (float(z["demi_quai"]) - Trajet.MARGE_REPERE)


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


## Ambiance de zone (UV2.x) : 1 dans la station, 0 dans le tunnel, rampe progressive
## sur RAMPE_LUMIERE m aux abords (la lumière de la station déborde dans le tunnel).
## Les lampes du tunnel sont éclairées par le shader (EclairageMonde.regler_lampes).
func ambiance(pk: float) -> float:
	var za := zone_a(pk)
	if ligne.air_libre(pk):
		if za.is_empty():
			return AMB_AIR
		return AMB_MARQUISE if str(za["situation"]) == "tranchee" else AMB_ABRI
	if not za.is_empty():
		return AMB_STATION
	var jour := lumiere_portail(pk)
	if jour > 0.0:
		return 1.001 + 0.85 * jour * jour
	var dz := INF
	for z in zones:
		dz = minf(dz, minf(absf(pk - float(z["debut"])), absf(pk - float(z["fin"]))))
	var t := clampf(1.0 - dz / RAMPE_LUMIERE, 0.0, 1.0)
	return AMB_TUNNEL + (AMB_STATION - AMB_TUNNEL) * t * t * 0.85


## Vrai si une lampe de tunnel est posée à ce PK (multiple de 25 m, hors station).
func lampe_a(pk: float) -> bool:
	if ligne.air_libre(pk) or lumiere_portail(pk) > 0.6:
		return false
	for z in zones:
		if pk >= float(z["debut"]) - 3.0 and pk <= float(z["fin"]) + 3.0:
			return false
	return true


## PK de toutes les lampes du tunnel dans la plage construite (ordre croissant).
func pk_lampes() -> PackedFloat64Array:
	var liste := PackedFloat64Array()
	var pk := ceilf(pk_min / ESPACE_LAMPES) * ESPACE_LAMPES
	while pk <= pk_max:
		if lampe_a(pk):
			liste.append(pk)
		pk += ESPACE_LAMPES
	return liste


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
	for sec in ligne.sections:
		var cs: float = float(sec["pk_debut"])
		if cs > a + 0.01 and cs < b - 0.01:
			coupes.append(cs)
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
		var sec := ligne.section(milieu)
		var sur_quai := not z.is_empty() and absf(milieu - float(z["pk"])) < float(z["demi_quai"])
		if sec != "tunnel":
			type = "station_aerienne" if not z.is_empty() else sec
		elif not z.is_empty() and not (bool(z["air_libre"]) and not sur_quai):
			# Station à l'air libre (Saint-Jacques) : au-delà de la tête de tunnel, simple
			# tunnel, sans bout de voûte de station plus large que le portail.
			type = "quai" if sur_quai else "station"
		pieces.append({"a": pa, "b": pb, "type": type, "zone": z, "quai": sur_quai, "section": sec})
	return pieces


## Lumière du jour qui entre dans le tunnel près d'une tête (1 au portail, 0 à 60 m).
func lumiere_portail(pk: float) -> float:
	var t := 0.0
	for p in portails:
		var d: float = (pk - float(p["pk"])) * -float(p["vers_ext"]) # > 0 : dans le tunnel
		if d >= 0.0 and d < RAMPE_PORTAIL:
			t = maxf(t, 1.0 - d / RAMPE_PORTAIL)
	return t


## Distance (m, le long de la ligne) jusqu'à la partie à l'air libre la plus proche
## (0 si pk y est ; INF si la ligne n'en a pas).
func distance_air_libre(pk: float) -> float:
	var d := INF
	for sec in ligne.sections:
		if str(sec.get("type", "tunnel")) == "tunnel":
			continue
		var a: float = float(sec["pk_debut"])
		var b: float = float(sec["pk_fin"])
		d = minf(d, maxf(0.0, maxf(a - pk, pk - b)))
	return d
