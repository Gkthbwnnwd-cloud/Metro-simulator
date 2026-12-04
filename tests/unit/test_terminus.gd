extends "res://tests/test_case.gd"
## Tests du terminus : proposition à l'arrivée, changement de cabine complet, trajet inverse
## sur la même session (horloge et bilan cumulés), « Terminer », marche Piéton, boucle de Nation.

const Fab := preload("res://tests/fixtures/fabrique.gd")
const DT := 1.0 / 60.0

const TRAJETS := {
	"aller": {"nom": "Alpha → Charlie", "sens": 1, "stations": ["a", "b", "c"], "voyageurs": 300, "temps_arret_s": 10},
	"retour": {"nom": "Charlie → Alpha", "sens": -1, "stations": ["c", "b", "a"], "voyageurs": 300, "temps_arret_s": 10},
}

var etapes: Array[String] = []


## Session de test posée au dernier arrêt, portes ouvertes, comme à l'arrivée.
func _session_au_terminus(l: LineData, trajets: Dictionary, id: String, depart: String = "") -> SessionConduite:
	var t := Trajet.creer(id, trajets[id], l, 75.4, depart)
	var s := SessionConduite.new(t, Fab.spec())
	s.demarrer()
	var dernier := t.arrets.size() - 1
	s.arrets.embarquement = false
	s.portes.etat = Portes.Etat.FERMEES
	s.arrets.indice = dernier
	s.dyn.position = t.arrets[dernier]["r_repere"]
	s.arrets.notes.append({"station": "Bravo", "ecart_m": 0.2, "note": 90, "mention": "Très bien"})
	s.portes.ouvrir(t.arrets[dernier]["cote"])
	s.portes.etat = Portes.Etat.OUVERTES
	s.arrets.embarquement = true
	return s


func _pas(s: SessionConduite, tm: Terminus, duree: float) -> void:
	for i in int(duree / DT):
		s.avancer(DT)
		tm.avancer(DT)


## Appuie sur le bouton contextuel dès qu'il est disponible, jusqu'à la fin de la séquence.
func _tout_faire(s: SessionConduite, tm: Terminus, max_s: float = 120.0) -> void:
	var t := 0.0
	while tm.actif() and t < max_s:
		if tm.libelle() != "Patientez":
			tm.action()
		_pas(s, tm, 0.25)
		t += 0.25


func test_trouver_inverse() -> void:
	var t := Trajet.creer("aller", TRAJETS["aller"], Fab.ligne(), 75.4)
	verifier_egal(Terminus.trouver_inverse(TRAJETS, t), "retour", "trajet inverse de la ligne de test")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var m6 := LineData.charger("res://data/lines/M6.json")
	var t6 := Trajet.creer("nation_place_italie", d["nation_place_italie"], m6, 75.4)
	verifier_egal(Terminus.trouver_inverse(d, t6), "place_italie_nation", "ligne 6 : retour vers Nation")
	var td := Trajet.creer("nation_denfert_rochereau", d["nation_denfert_rochereau"], m6, 75.4)
	verifier_egal(Terminus.trouver_inverse(d, td), "denfert_rochereau_nation", "Denfert-Rochereau : retour vers Nation")
	var tn := Trajet.creer("denfert_rochereau_nation", d["denfert_rochereau_nation"], m6, 75.4)
	verifier_egal(Terminus.trouver_inverse(d, tn), "nation_denfert_rochereau", "Nation : on repart vers Denfert-Rochereau, pas vers Place d'Italie")


func test_arrivee_propose_changement() -> void:
	var s := _session_au_terminus(Fab.ligne(), TRAJETS, "aller")
	var tm := Terminus.new(s, TRAJETS)
	s.terminer()
	verifier(not s.termine, "la session continue au terminus")
	verifier_egal(tm.etape, "proposition", "proposition de changement de cabine")
	verifier_egal(tm.libelle(), "Changer de cabine", "libellé du bouton")
	verifier(tm.conseil().contains("Changer de cabine"), "l'aide dit quoi faire")


func test_sans_inverse_fin_normale() -> void:
	var s := _session_au_terminus(Fab.ligne(), TRAJETS, "aller")
	var tm := Terminus.new(s, {"aller": TRAJETS["aller"]})
	s.terminer()
	verifier(s.termine, "pas de trajet retour : le trajet se termine")
	verifier(not tm.actif(), "pas de proposition")


func test_sequence_complete_changement_de_cabine() -> void:
	var s := _session_au_terminus(Fab.ligne(), TRAJETS, "aller")
	var tm := Terminus.new(s, TRAJETS)
	etapes.clear()
	tm.etape_changee.connect(func(e: String) -> void: etapes.append(e))
	var heure := s.heure_jeu_s
	s.terminer()
	# Pendant la marche, clé retirée : la traction est impossible.
	while tm.etape != "marche":
		if tm.libelle() != "Patientez":
			tm.action()
		_pas(s, tm, 0.25)
	verifier(not s.cabine_active, "clé retirée avant de marcher")
	verifier(s.portes.fermees(), "portes fermées avant de quitter la cabine")
	s.placer_cran(Manipulateur.index_de("T3"))
	_pas(s, tm, 1.0)
	verifier_proche(s.dyn.vitesse, 0.0, 0.01, "pas de traction cabine coupée")
	s.placer_cran(Manipulateur.NEUTRE)
	_tout_faire(s, tm)
	var attendu: Array[String] = ["proposition", "vidage", "fermeture", "coupure", "marche", "prise",
		"essai_portes", "essai_frein", "essai_radio", "essai_vigilance", "depart", ""]
	verifier_egal(etapes, attendu, "ordre des étapes")
	verifier_egal(s.trajet.id, "retour", "trajet inverse installé")
	verifier_egal(s.trajet.sens, -1, "autre sens")
	verifier(s.cabine_active, "cabine active au départ")
	verifier(s.portes.ouvertes() or s.portes.etat == Portes.Etat.OUVERTURE, "portes ouvertes au quai de départ")
	verifier(not s.termine, "même session")
	verifier(s.heure_jeu_s > heure + 20.0, "même horloge, qui a avancé")
	verifier_egal(s.arrets.notes.size(), 1, "notes de l'aller gardées")
	verifier(str(s.resume()["trajet"]).contains("puis"), "bilan cumulé des deux trajets")
	var faits: Array = s.vers_dict()["trajets_faits"]
	verifier(faits.size() == 1 and str(faits[0]) == "Alpha → Charlie", "trajets faits sauvegardés")


func test_terminer_pendant_la_sequence() -> void:
	var s := _session_au_terminus(Fab.ligne(), TRAJETS, "aller")
	var tm := Terminus.new(s, TRAJETS)
	var fins: Array = []
	s.trajet_termine.connect(func(r: Dictionary) -> void: fins.append(r))
	s.terminer()
	tm.action()
	tm.terminer()
	verifier(s.termine, "« Terminer » finit vraiment la session")
	verifier_egal(fins.size(), 1, "bilan envoyé une fois")
	verifier(not tm.actif(), "terminus inactif")


func test_marche_par_le_pieton() -> void:
	var s := _session_au_terminus(Fab.ligne(), TRAJETS, "aller")
	var tm := Terminus.new(s, TRAJETS)
	tm.marche_automatique = false
	var marches: Array = []
	tm.marche_demandee.connect(func(d: float) -> void: marches.append(d))
	s.terminer()
	while tm.etape != "marche":
		if tm.libelle() != "Patientez":
			tm.action()
		_pas(s, tm, 0.25)
	tm.commencer_marche_vers_autre_cabine()
	_pas(s, tm, 20.0)
	verifier_egal(tm.etape, "marche", "on attend que le Piéton arrive")
	verifier_egal(marches.size(), 1, "la caméra est prévenue")
	tm.arrivee_autre_cabine()
	verifier_egal(tm.etape, "prise", "arrivée dans l'autre cabine")
	verifier_egal(s.trajet.id, "retour", "trajet inverse dès l'arrivée en cabine")


func test_bouton_patientez_pendant_action() -> void:
	var s := _session_au_terminus(Fab.ligne(), TRAJETS, "aller")
	var tm := Terminus.new(s, TRAJETS)
	s.terminer()
	tm.action() # proposition → vidage
	tm.action() # annonce « ne prend plus de voyageurs »
	verifier_egal(tm.libelle(), "Patientez", "action en cours")
	tm.action()
	verifier_egal(tm.etape, "vidage", "un appui pendant l'attente ne saute pas d'étape")


func test_boucle_de_nation() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var brut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lines/M6.json"))
	var m6 := LineData.charger("res://data/lines/M6.json")
	var s := _session_au_terminus(m6, d, "place_italie_nation", "picpus")
	var tm := Terminus.new(s, d)
	tm.mode = "boucle"
	tm.boucle.configurer(brut.get("boucle_nation", {}))
	verifier_proche(tm.boucle.longueur, 650.0, 1.0, "longueur de la boucle d'après OSM")
	etapes.clear()
	tm.etape_changee.connect(func(e: String) -> void: etapes.append(e))
	var heure := s.heure_jeu_s
	s.terminer()
	verifier_egal(tm.libelle(), "Boucle de Nation", "bouton de la boucle")
	verifier(tm.note_reelle().contains("boucle"), "note sur la vraie ligne")
	_tout_faire(s, tm)
	var attendu: Array[String] = ["proposition", "vidage", "fermeture", "boucle", "depart", ""]
	verifier_egal(etapes, attendu, "étapes de la boucle")
	verifier_egal(s.trajet.id, "nation_place_italie", "retour au quai de départ de Nation")
	verifier(s.heure_jeu_s - heure > 150.0, "l'horloge compte le temps réel de la boucle")


func test_note_place_d_italie() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var m6 := LineData.charger("res://data/lines/M6.json")
	var s := _session_au_terminus(m6, d, "nation_place_italie", "nationale")
	var tm := Terminus.new(s, d)
	s.terminer()
	verifier(tm.note_reelle().contains("terminus partiel"), "Place d'Italie : terminus partiel pour le jeu")


func test_reglage_par_defaut() -> void:
	var texte := FileAccess.get_file_as_string("res://core/reglages.gd")
	verifier(texte.contains("\"retournement_nation\": \"changement_cabine\""), "réglage retournement_nation par défaut")
