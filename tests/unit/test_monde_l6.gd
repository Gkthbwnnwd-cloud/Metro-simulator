extends "res://tests/test_case.gd"
## Stations souterraines de la ligne 6 (data/lines/M6.json + M6_stations_style.json) :
## morceaux non vides et légers, quai central à Nation, noms affichés, styles distincts,
## rats, carreaux alignés, tunnel ; la ligne 1 (sans fichier de style) reste historique.

const IDS := ["nation", "picpus", "daumesnil", "dugommier", "bercy", "place_d_italie"]
const MAX_SOMMETS := 7000


func _plan() -> PlanLigne:
	var l := LineData.charger("res://data/lines/M6.json")
	var def := {"nom": "Nation → Place d'Italie", "sens": 1, "stations": ["nation", "place_d_italie"]}
	var plan := PlanLigne.new(Trajet.creer("test_l6", def, l, 75.4))
	StyleStation.ajuster_plan(plan)
	return plan


func _zone(plan: PlanLigne, id: String) -> Dictionary:
	for z in plan.zones:
		if str((z["station"] as Dictionary).get("id", "")) == id:
			return z
	return {}


## Numéros des morceaux de 50 m qui couvrent la zone (voûte comprise).
func _morceaux(z: Dictionary) -> Array[int]:
	var liste: Array[int] = []
	for k in range(floori(float(z["debut"]) / 50.0), floori(float(z["fin"]) / 50.0) + 1):
		if k >= 0:
			liste.append(k)
	return liste


func test_styles_lus() -> void:
	verifier(StyleStation.a_un_style("M6"), "la ligne 6 a un fichier de style")
	verifier(not StyleStation.a_un_style("M1"), "la ligne 1 n'en a pas")
	var plan := _plan()
	for id in IDS:
		var z := _zone(plan, id)
		verifier(not z.is_empty(), "zone de %s" % id)
		if z.is_empty():
			continue
		var st := StyleStation.de_zone("M6", z)
		verifier(not bool(st["historique"]), "%s : style ligne 6" % id)
		verifier(str(st["nom"]) != "", "%s : nom affiché" % id)
		verifier((st["sorties"] as Array).size() > 0, "%s : au moins une sortie" % id)
		verifier_proche(SectionStation.demi_largeur(z, plan.ligne.entraxe), 7.07, 0.15, "%s : voûte de 14,14 m" % id)


func test_ligne1_historique() -> void:
	var st := StyleStation.pour("M1", {"id": "berault", "nom": "Bérault", "longueur_quai_m": 90.0})
	verifier(bool(st["historique"]), "ligne 1 : style historique")
	verifier_egal(str(st["bandeau"]), "classique", "ligne 1 : bandeau historique")
	verifier_egal(str(st["sieges"]), "banc", "Bérault garde son banc")
	verifier_egal(int(st["rats"]), 0, "pas de nouveaux détails sur la ligne 1")


func test_quai_central_nation() -> void:
	var plan := _plan()
	var entraxe := plan.ligne.entraxe
	var z := _zone(plan, "nation")
	verifier(bool(z["central"]), "Nation : quai central")
	verifier(float(z["ecart"]) > 2.0, "Nation : voies écartées autour du quai (%.2f m)" % float(z["ecart"]))
	var q := SectionStation.quais(z, entraxe)
	verifier_egal(q.size(), 1, "Nation : une seule plateforme")
	if q.size() == 1:
		var largeur := float((q[0] as Array)[1]) - float((q[0] as Array)[0])
		# 6,5 m : polygone OSM du quai (way 616555532), voir docs/ligne6/stations/nation.md.
		verifier_proche(largeur, 6.5, 0.1, "Nation : quai central de 6,5 m")
		verifier_egal(((q[0] as Array)[2] as Array).size(), 2, "Nation : deux bords de quai")
	verifier_proche(plan.ecart(float(z["pk"])), float(z["ecart"]), 0.01, "écartement plein au milieu du quai")
	for id in IDS.slice(1):
		var zl := _zone(plan, id)
		verifier(not bool(zl["central"]), "%s : quais latéraux" % id)
		verifier_egal(SectionStation.quais(zl, entraxe).size(), 2, "%s : deux quais" % id)


func test_morceaux_des_stations() -> void:
	var plan := _plan()
	var mat := EclairageMonde.materiau()
	for id in IDS:
		var z := _zone(plan, id)
		var nom := str(StyleStation.de_zone("M6", z)["nom"])
		var noms := 0
		var rats := 0
		var alignes := 0
		for k in _morceaux(z):
			var n := ConstructeurMorceau.construire(plan, k, mat)
			var sommets: int = n.get_meta("sommets", 0)
			verifier(sommets > 300, "%s, morceau %d : maillage non vide (%d)" % [id, k, sommets])
			verifier(sommets < MAX_SOMMETS, "%s, morceau %d : < %d sommets (%d)" % [id, k, MAX_SOMMETS, sommets])
			var mi := n.get_node_or_null("Maillage") as MeshInstance3D
			verifier(mi != null and mi.mesh != null and mi.mesh.get_surface_count() == 1, "%s, morceau %d : une surface" % [id, k])
			for l in n.find_children("*", "Label3D", true, false):
				if (l as Label3D).text == nom:
					noms += 1
			var r := n.get_node_or_null("Rats") as RatsVoie
			if r != null:
				rats += r.nombre()
			if id == "nation" and mi != null and mi.mesh != null and mi.mesh.get_surface_count() == 1:
				var couleurs: PackedColorArray = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				for c in couleurs:
					if absf(c.a - MaillageMonde.CARRELAGE_ALIGNE) < 0.02:
						alignes += 1
			n.free()
		verifier(noms >= 4, "%s : plaques « %s » (Label3D) sur les murs (%d)" % [id, nom, noms])
		verifier_egal(rats, int(StyleStation.de_zone("M6", z)["rats"]), "%s : rats sur la voie" % id)
		if id == "nation":
			verifier(alignes > 0, "Nation : carreaux beiges alignés (matériau CARRELAGE_ALIGNE)")


func test_couleurs_distinctes() -> void:
	var plan := _plan()
	var signatures := {}
	var styles := {}
	for id in IDS:
		var st := StyleStation.de_zone("M6", _zone(plan, id))
		styles[id] = st
		var sig := "%s|%s|%s|%s|%s" % [st["bandeau"], str(st["c_bandeau"]), str(st["couleur_sieges"]),
				str(st["c_carrelage"]), st["voute"]]
		signatures[sig] = id
	verifier_egal(signatures.size(), IDS.size(), "six styles différents")
	var rouge: Color = styles["daumesnil"]["c_bandeau"]
	verifier(rouge.r > rouge.g + 0.4, "Daumesnil : rampes rouges")
	var bleu: Color = styles["place_d_italie"]["c_bandeau"]
	verifier(bleu.b > bleu.r + 0.4, "Place d'Italie : rampes bleues")
	var vert: Color = styles["dugommier"]["couleur_sieges"]
	verifier(vert.g > vert.r + 0.25, "Dugommier : sièges verts")
	verifier_egal(str(styles["bercy"]["sieges"]), "banc", "Bercy : bancs en bois")
	verifier_egal(str(styles["bercy"]["voute"]), "carrelage", "Bercy : voûte carrelée")
	verifier_egal(str(styles["picpus"]["voute"]), "peinte", "Picpus : voûte peinte")
	var beige: Color = styles["nation"]["c_carrelage"]
	verifier_proche(beige.a, MaillageMonde.CARRELAGE_ALIGNE, 0.001, "Nation : carreaux alignés")
	verifier(beige.r > beige.b + 0.15, "Nation : carreaux beiges")


func test_tunnel_ligne6() -> void:
	var t := StyleStation.tunnel("M6")
	verifier(not t.is_empty(), "style de tunnel de la ligne 6")
	verifier(StyleStation.tunnel("M1").is_empty(), "tunnel historique pour la ligne 1")
	var plan := _plan()
	var n := ConstructeurMorceau.construire(plan, 6, EclairageMonde.materiau()) # PK 300-350 : tunnel
	var sommets: int = n.get_meta("sommets", 0)
	verifier(sommets > 300 and sommets < 6000, "tunnel ligne 6 : maillage léger (%d)" % sommets)
	verifier_egal(int(n.get_meta("carrelage", -1)), 0, "pas de carrelage dans le tunnel")
	n.free()
