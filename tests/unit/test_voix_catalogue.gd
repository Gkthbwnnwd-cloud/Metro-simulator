extends "res://tests/test_case.gd"
## Voix pré-enregistrées : chaque id du catalogue a son fichier, les phrases fréquentes
## de la conduite sont couvertes, et la file de voix connaît la durée réelle des clips.

const STATIONS_L6 := ["Nation", "Picpus", "Bel-Air", "Daumesnil", "Dugommier", "Bercy",
	"Quai de la Gare", "Chevaleret", "Nationale", "Place d'Italie"]

var cat := CatalogueVoix.new()


func test_catalogue_charge() -> void:
	verifier(cat.messages.size() >= 250, "catalogue trop petit : %d" % cat.messages.size())


func test_chaque_id_a_son_fichier() -> void:
	for id in cat.messages:
		var chemin := cat.chemin_clip(id)
		var present := FileAccess.file_exists(chemin) or ResourceLoader.exists(chemin)
		verifier(present, "clip manquant : " + chemin)
		verifier(cat.duree(id) > 0.2, "durée absente : " + id)


func test_crans_du_manipulateur_couverts() -> void:
	for c in Manipulateur.CRANS: # y compris « Urgence »
		verifier(cat.id_pour(c["libelle"]) != "", "cran sans clip : " + c["libelle"])
	verifier(cat.id_pour("Manipulateur relâché") != "", "« Manipulateur relâché »")


func test_paliers_de_distance_couverts() -> void:
	for p in GestionArrets.PALIERS:
		var premier: bool = p == GestionArrets.PALIERS[0]
		var t := ("Repère dans %d mètres" % int(p)) if premier else ("%d mètres" % int(p))
		verifier(cat.id_pour(t) != "", "palier sans clip : " + t)


func test_phrases_frequentes_de_la_session() -> void:
	for t in ["Fermeture des portes.", "Vous pouvez fermer les portes.", "Ouverture à gauche.",
			"Ouverture à droite.", "Freinage d'urgence.", "Les portes sont en mouvement, patientez.",
			"Freinage d'urgence réarmé. Vous pouvez repartir.", "C'est la fin du trajet.",
			"Lâchez le manipulateur pour réarmer le freinage d'urgence.",
			"Trop vite ! Limite 40. Freinez.", "Fin de limitation. Limite 60.",
			"Arrêtez complètement le train avant d'ouvrir les portes."]:
		verifier(cat.id_pour(t) != "", "phrase sans clip : " + t)


func test_texte_normalise() -> void:
	verifier_egal(cat.id_pour("  traction 2 "), cat.id_pour("Traction 2"), "casse et espaces ignorés")
	var sans_point := cat.id_pour("Fermeture des portes")
	verifier_egal(sans_point, cat.id_pour("Fermeture des portes."), "point final ignoré")
	verifier_egal(cat.id_pour("Phrase qui n'existe pas"), "", "texte inconnu : synthèse")


func test_stations_et_annonces() -> void:
	for nom in STATIONS_L6:
		verifier(cat.id_pour(nom) != "", "station sans clip : " + nom)
		verifier(cat.id_pour("Prochaine station : %s." % nom) != "", "prochaine station : " + nom)
	for id in ["terminus_place_d_italie", "terminus_nation", "quai_train_entre", "quai_bordure",
			"descente_gauche", "descente_droite", "corresp_bercy", "prochaine_station", "terminus"]:
		verifier(cat.contient(id), "annonce absente : " + id)


func test_radio_pcc() -> void:
	var radio := 0
	var cris := 0
	for id in cat.messages:
		var e: Dictionary = cat.messages[id]
		if str(e["effet"]).begins_with("radio"):
			radio += 1
			verifier(e["voix"] in ["pcc", "pcc2", "pcc_cri"], "voix radio : " + id)
		if e["voix"] == "pcc_cri":
			cris += 1
			verifier_egal(int(e["priorite"]), 0, "un cri passe en priorité sécurité : " + id)
	verifier(radio >= 50, "au moins 50 messages radio (%d)" % radio)
	verifier(cris >= 5, "cris en cas de faute grave (%d)" % cris)
	verifier(cat.contient("pcc_bien_recu") and cat.contient("conducteur_bien_recu"), "« Bien reçu »")


func test_duree_reelle_dans_la_file() -> void:
	var f := FileVoix.new()
	var id := cat.id_pour("Fermeture des portes.")
	f.demander("Fermeture des portes.", 1, "portes", [id], 7.5)
	f.avancer(8.0)
	verifier(not f.en_cours.is_empty(), "le clip de 7,5 s n'est pas coupé avant sa fin")
	f.avancer(2.0)
	verifier(f.en_cours.is_empty(), "chien de garde après la durée réelle + 2 s")


func test_repeter_garde_le_clip() -> void:
	var f := FileVoix.new()
	f.demander("Traction 2", 1, "conseil", ["g_traction_2"], 0.9)
	f.fin(f.en_cours["id"])
	f.repeter()
	verifier_egal(f.en_cours.get("clips", []), ["g_traction_2"], "Répéter rejoue le même clip")
