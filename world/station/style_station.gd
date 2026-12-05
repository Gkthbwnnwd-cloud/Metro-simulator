class_name StyleStation
extends RefCounted
## Style (décor) d'une station, lu dans data/lines/<ligne>_stations_style.json
## (ex. M6_stations_style.json, d'après les fiches docs/ligne6/stations/*.md).
## Une ligne sans fichier (ligne 1) garde le style historique : DecorsStation.decor().
##
## Style résolu (toutes les clés sont toujours présentes) :
## nom, demi_largeur (0 = calculée), voute ("carrelage"/"peinte"), c_voute, h_carrelage,
## c_carrelage (matériau CARRELAGE ou CARRELAGE_ALIGNE), bandeau ("classique", "motte",
## "gaudin", "mouton", "tubes"), c_bandeau, lumiere, force_lumiere, frise, bordure,
## bande_quai (Color ou null), sieges ("coques", "akiko", "banc"), couleur_sieges, c_socle,
## assis_debout, c_debouche, plans, publicites, sorties [{f, cote, type, texte}],
## correspondances [{f, cote, texte}], tremies, horloges, details, rats, central (null :
## données), largeur_quai_central, directions {1: "...", -1: "..."}, temps [t1, t2].

const DOSSIER := "res://data/lines/"
const SUFFIXE := "_stations_style.json"

static var _fichiers := {} # id de ligne → Dictionary (vide si pas de fichier)


static func fichier(ligne_id: String) -> Dictionary:
	if not _fichiers.has(ligne_id):
		var d: Variant = {}
		var chemin := DOSSIER + ligne_id + SUFFIXE
		if ligne_id != "" and FileAccess.file_exists(chemin):
			d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		_fichiers[ligne_id] = d if typeof(d) == TYPE_DICTIONARY else {}
	return _fichiers[ligne_id]


## Vrai si la ligne a un fichier de style (sinon : comportement de la ligne 1).
static func a_un_style(ligne_id: String) -> bool:
	return not fichier(ligne_id).is_empty()


static func couleur(v: Variant, materiau: float, defaut: Variant = null) -> Variant:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 3:
		var a: Array = v
		return Color(float(a[0]), float(a[1]), float(a[2]), materiau)
	return defaut


## Style complet d'une station de la ligne `ligne_id`.
static func pour(ligne_id: String, station: Dictionary) -> Dictionary:
	var f := fichier(ligne_id)
	if f.is_empty():
		return _historique(station)
	var brut: Dictionary = (f.get("defaut", {}) as Dictionary).duplicate(true)
	var propre: Variant = (f.get("stations", {}) as Dictionary).get(str(station.get("id", "")), {})
	if typeof(propre) == TYPE_DICTIONARY:
		brut.merge(propre, true)
	var carrelage := MaillageMonde.CARRELAGE_ALIGNE if str(brut.get("carrelage", "")) == "aligne" else MaillageMonde.CARRELAGE
	var voute := str(brut.get("voute", "carrelage"))
	var c_carrelage: Color = couleur(brut.get("couleur_carrelage"), carrelage, SectionStation.C_CARREAU)
	var sieges := str(brut.get("sieges", "coques"))
	# Bancs à lattes compris : couleur apparente du vernis ou de la peinture (matériau uni). La
	# texture de bois, faite pour les traverses encrassées, rendait les bancs presque noirs
	# (0,28 × couleur) au lieu du bois verni de Bercy ou du rouge bordeaux de Nationale.
	var mat_sieges := MaillageMonde.UNI
	var s := {
		"historique": false,
		"nom": str(brut.get("nom_affiche", station.get("nom", ""))),
		"demi_largeur": float(brut.get("demi_largeur", 0.0)),
		"voute": voute,
		"c_voute": couleur(brut.get("couleur_voute"), MaillageMonde.UNI, c_carrelage) if voute == "peinte" else c_carrelage, # peinture lisse (photos), plus de béton rugueux
		"h_carrelage": float(brut.get("hauteur_carrelage", 2.7)) if voute == "peinte" else 99.0,
		"c_carrelage": c_carrelage,
		"bandeau": str(brut.get("bandeau", "classique")),
		"c_bandeau": couleur(brut.get("couleur_bandeau"), MaillageMonde.ACIER, SectionStation.C_BANDEAU),
		"lumiere": couleur(brut.get("lumiere"), MaillageMonde.EMISSIF, SectionStation.C_LUMIERE),
		"force_lumiere": float(brut.get("force_lumiere", 1.5)),
		"frise": couleur(brut.get("frise"), MaillageMonde.CARRELAGE),
		"bordure": couleur(brut.get("bordure"), MaillageMonde.CARRELAGE),
		"bande_quai": couleur(brut.get("bande_quai"), MaillageMonde.DALLES),
		"sieges": sieges,
		"couleur_sieges": couleur(brut.get("couleur_sieges"), mat_sieges, Color(0.9, 0.9, 0.88, 0.0)),
		"c_socle": couleur(brut.get("couleur_socle"), MaillageMonde.CARRELAGE, MobilierStation.C_SOCLE),
		"assis_debout": bool(brut.get("assis_debout", false)),
		"c_debouche": couleur(brut.get("couleur_debouche"), MaillageMonde.CARRELAGE, c_carrelage),
		"plans": brut.get("plans", []),
		"publicites": bool(brut.get("publicites", true)),
		"sorties": _liste(brut.get("sorties", []), "Sortie"),
		"correspondances": _liste(brut.get("correspondances", []), "Correspondance"),
		"tremies": brut.get("tremies", []),
		"horloges": bool(brut.get("horloges", false)),
		"details": bool(brut.get("details", false)),
		"rats": int(brut.get("rats", 0)),
		"central": brut.get("quai_central", null),
		"largeur_quai_central": float(brut.get("largeur_quai_central", 0.0)),
		"directions": f.get("directions", {}),
		"temps": [],
	}
	var temps: Array = f.get("temps_passages", [])
	if not temps.is_empty():
		s["temps"] = temps[absi(hash(str(station.get("id", "")))) % temps.size()]
	return s


## Ligne sans fichier : reprend exactement le décor historique (ligne 1).
static func _historique(station: Dictionary) -> Dictionary:
	var d := DecorsStation.decor(station)
	var sorties: Array = []
	for e in DecorsStation.sorties(station, d):
		var ent: Array = e
		sorties.append({"f": float(ent[0]), "cote": str(ent[1]), "type": "simple", "texte": "Sortie"})
	return {
		"historique": true, "nom": str(station.get("nom", "")), "demi_largeur": 0.0,
		"voute": "carrelage", "c_voute": SectionStation.C_CARREAU, "h_carrelage": 99.0,
		"c_carrelage": SectionStation.C_CARREAU, "bandeau": "classique", "c_bandeau": SectionStation.C_BANDEAU,
		"lumiere": SectionStation.C_LUMIERE, "force_lumiere": 1.5, "frise": d["frise"], "bordure": null,
		"bande_quai": null, "sieges": str(d["sieges"]), "couleur_sieges": d["couleur_sieges"],
		"c_socle": MobilierStation.C_SOCLE, "assis_debout": false, "c_debouche": null,
		"plans": d["plans"], "publicites": bool(d["publicites"]), "sorties": sorties, "correspondances": [],
		"tremies": [], "horloges": false, "details": false, "rats": 0, "central": null,
		"largeur_quai_central": 0.0, "directions": {}, "temps": [],
	}


static func _liste(v: Variant, texte: String) -> Array:
	var liste: Array = []
	if typeof(v) != TYPE_ARRAY:
		return liste
	for e in v:
		if typeof(e) == TYPE_DICTIONARY:
			var d: Dictionary = e
			liste.append({"f": clampf(float(d.get("f", 0.0)), -0.95, 0.95), "cote": str(d.get("cote", "deux")),
					"type": str(d.get("type", "couloir")), "texte": str(d.get("texte", texte)),
					"pictos": d.get("pictos", []), "fleche": str(d.get("fleche", ""))})
	return liste


## Style d'une zone de station (mis en cache dans la zone : z["style"]).
static func de_zone(ligne_id: String, z: Dictionary) -> Dictionary:
	if not z.has("style"):
		z["style"] = pour(ligne_id, z["station"])
	return z["style"]


## Applique les styles au plan : à appeler juste après PlanLigne.new() (avant tout
## découpage). Rend « central » une station dont le style l'exige (Nation, ligne 6) et
## règle l'écartement des voies pour la largeur de quai central du style.
static func ajuster_plan(plan: PlanLigne) -> void:
	var entraxe := plan.ligne.entraxe
	for zone in plan.zones:
		var z: Dictionary = zone
		var st := de_zone(plan.ligne.id, z)
		var central: Variant = st["central"]
		if typeof(central) == TYPE_BOOL and bool(central) != bool(z["central"]):
			z["central"] = bool(central)
			var marge := PlanLigne.MARGE_CENTRAL if bool(central) else PlanLigne.MARGE_ZONE
			z["debut"] = float(z["pk"]) - float(z["demi_quai"]) - marge
			z["fin"] = float(z["pk"]) + float(z["demi_quai"]) + marge
			if not bool(central):
				z["ecart"] = 0.0
		if bool(z["central"]):
			var demi := PlanLigne.DEMI_QUAI_CENTRAL
			if float(st["largeur_quai_central"]) > 0.0:
				demi = float(st["largeur_quai_central"]) * 0.5
			z["ecart"] = maxf(demi + PlanLigne.DEGAGEMENT - entraxe * 0.5, 0.0)


## Tunnel de la ligne : {c_mur, c_radier, suintements} ou {} (tunnel historique).
static func tunnel(ligne_id: String) -> Dictionary:
	var t: Variant = fichier(ligne_id).get("tunnel", {})
	if typeof(t) != TYPE_DICTIONARY or (t as Dictionary).is_empty():
		return {}
	var td: Dictionary = t
	return {
		"c_mur": couleur(td.get("couleur_mur"), MaillageMonde.MACONNERIE, SectionTunnel.C_MUR),
		"c_radier": couleur(td.get("couleur_radier"), MaillageMonde.BETON, SectionTunnel.C_RADIER),
		"suintements": bool(td.get("suintements", false)),
	}
