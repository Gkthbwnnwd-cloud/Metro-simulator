extends "res://tests/test_case.gd"
## Tests d'un trajet complet : départ, arrêts, portes, erreurs expliquées, fin.

const Fab := preload("res://tests/fixtures/fabrique.gd")

var messages: Array[String] = []
var sons: Array[String] = []


func _ecouter(s: SessionConduite) -> void:
	s.message.connect(func(t, _p, _c): messages.append(t))
	s.son.connect(func(n): sons.append(n))


## Petit conducteur automatique pour les tests : roule et s'arrête au repère.
func _conduire_jusqu_au_repere(s: SessionConduite, duree_max: float = 200.0) -> void:
	var t := 0.0
	var parti := false
	while t < duree_max:
		var d := s.arrets.distance_repere()
		var v := s.dyn.vitesse
		var besoin := v * v / (2.0 * 0.8) + v * 0.6
		var cible := s.limite_kmh()
		var baisse := s.trajet.prochaine_baisse(s.dyn.position, 200.0)
		if not baisse.is_empty():
			cible = minf(cible, float(baisse["kmh"]))
		if d < 1.0 and v < 0.6:
			s.placer_cran(Manipulateur.index_de("F4"))
		elif d <= besoin + 2.0 or v * 3.6 > cible - 2.0:
			s.placer_cran(Manipulateur.index_de("F2"))
		elif v * 3.6 < cible - 6.0:
			s.placer_cran(Manipulateur.index_de("T3"))
		else:
			s.placer_cran(Manipulateur.index_de("N"))
		s.avancer(1.0 / 60.0)
		t += 1.0 / 60.0
		if v > 1.0:
			parti = true
		if parti and s.dyn.est_arrete():
			s.relacher_manipulateur()
			return


func _quitter_quai(s: SessionConduite) -> void:
	Fab.avancer(s, s.trajet.temps_arret_s + 0.5)
	s.commande_portes()
	Fab.avancer(s, 6.0)


func test_depart_portes_ouvertes_bloque() -> void:
	var s := Fab.session()
	_ecouter(s)
	s.placer_cran(Manipulateur.index_de("T4"))
	Fab.avancer(s, 3.0)
	verifier_proche(s.dyn.vitesse, 0.0, 0.01, "pas de départ portes ouvertes")
	verifier(messages.any(func(m): return "traction est bloquée" in m), "explication donnée")


## Demande du joueur du 05/12/2026 : fermer les portes quand il veut, sans attente imposée.
func test_fermeture_quand_on_veut() -> void:
	var s := Fab.session()
	_ecouter(s)
	s.commande_portes()
	verifier(not s.portes.ouvertes(), "fermeture tout de suite, pendant le temps d'arrêt")
	verifier(not messages.any(func(m): return "Attendez encore" in m or "montent encore" in m), "aucune attente demandée")
	Fab.avancer(s, 10.0)
	verifier(s.portes.fermees(), "portes fermées")
	verifier(s.erreurs.is_empty(), "aucune faute")


func test_trajet_complet() -> void:
	var s := Fab.session()
	_ecouter(s)
	var fini := [false]
	s.trajet_termine.connect(func(_r): fini[0] = true)
	_quitter_quai(s)
	verifier(s.portes.fermees(), "portes fermées après la sonnerie")
	verifier(sons.has("sonnerie_fermeture"), "sonnerie avant fermeture")
	for station in ["Bravo", "Charlie"]:
		_conduire_jusqu_au_repere(s)
		verifier(s.erreur_en_cours.is_empty(), "pas d'erreur en arrivant à " + station)
		verifier(absf(s.arrets.distance_repere()) < 3.0, "arrêt près du repère à " + station)
		s.commande_portes()
		Fab.avancer(s, 3.0)
		verifier(s.portes.ouvertes(), "portes ouvertes à " + station)
		if station == "Bravo":
			verifier_egal(s.portes.cote, "gauche", "quai central : ouverture à gauche")
			_quitter_quai(s)
	Fab.avancer(s, 8.0)
	verifier(fini[0], "le trajet se termine à la dernière station")
	verifier_egal(s.resume()["arrets"].size(), 2, "deux arrêts notés")


func test_portes_hors_quai_refusees() -> void:
	var s := Fab.session()
	_ecouter(s)
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T3"))
	Fab.avancer(s, 12.0)
	s.placer_cran(Manipulateur.index_de("F4"))
	Fab.avancer(s, 25.0)
	s.commande_portes()
	verifier(s.portes.fermees(), "pas d'ouverture entre deux stations")
	verifier(messages.any(func(m): return "pas au repère" in m), "refus expliqué")


## Conduite libre : rouler trop vite est une faute (bilan, voix), jamais un freinage.
func test_survitesse_faute_sans_freinage() -> void:
	var s := Fab.session()
	_ecouter(s)
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T4"))
	var t := 0.0
	var vmax := 0.0
	while s.erreurs.is_empty() and t < 60.0:
		s.avancer(1.0 / 60.0)
		t += 1.0 / 60.0
		vmax = maxf(vmax, s.vitesse_kmh())
		verifier(not s.dyn.urgence, "jamais de freinage d'urgence automatique")
	verifier(vmax > s.limite_kmh() + Consequences.MARGE_FAUTE_KMH, "le train dépasse la limite si le joueur le veut")
	verifier(s.erreurs.has("survitesse") or s.erreurs.has("station_trop_vite"), "faute comptée dans le bilan")
	verifier(s.erreur_en_cours.is_empty() and s.erreur_differee.is_empty(), "aucune fenêtre bloquante")
	verifier_egal(s.dyn.consigne_traction, s.manip.traction(), "la traction reste celle du joueur")


func test_sauvegarde_reprise() -> void:
	var s := Fab.session()
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T3"))
	Fab.avancer(s, 8.0)
	var d := s.vers_dict()
	var s2 := SessionConduite.new(Fab.trajet(), Fab.spec())
	s2.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	verifier_proche(s2.dyn.position, s.dyn.position, 0.01, "position reprise")
	verifier_proche(s2.dyn.vitesse, s.dyn.vitesse, 0.01, "vitesse reprise")
	verifier(s2.manip.est_neutre(), "reprise au neutre (doigt absent)")
	verifier_egal(s2.arrets.indice, s.arrets.indice, "prochain arrêt repris")


func test_conseil_toujours_disponible() -> void:
	var s := Fab.session()
	verifier("voyageurs" in Conseiller.conseil(s), "conseil à quai")
	_quitter_quai(s)
	verifier("Accélérez" in Conseiller.conseil(s), "conseil pour partir")
	s.mode_simple = true
	verifier("Avancer" in Conseiller.conseil(s), "conseil adapté au mode simple")


func test_mode_simple_sans_limiteur() -> void:
	var s := Fab.session()
	s.mode_simple = true
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T4"))
	var vmax := 0.0
	for i in 40 * 60:
		s.avancer(1.0 / 60.0)
		vmax = maxf(vmax, s.vitesse_kmh())
		if s.termine or not s.erreurs.is_empty():
			break
	verifier(vmax > 60.0, "mode simple : aucun limiteur, le joueur garde la main")
	verifier(not s.dyn.urgence, "aucun freinage automatique")


func _session_depuis_bravo() -> SessionConduite:
	var l := Fab.ligne()
	var def := {"nom": "Bravo → Charlie", "sens": 1, "stations": ["b", "c"], "voyageurs": 300, "temps_arret_s": 10}
	var s := SessionConduite.new(Trajet.creer("t2", def, l, 90.0), Fab.spec())
	s.demarrer()
	return s


func test_limitation_annoncee_une_fois() -> void:
	var s := _session_depuis_bravo()
	_ecouter(s)
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T1"))
	Fab.avancer(s, 30.0)
	var n := messages.filter(func(m): return m.begins_with("Limitation")).size()
	verifier_entre(float(n), 1.0, 1.0, "une seule annonce de la limitation à 30")


func test_zone_30_sans_freinage_automatique() -> void:
	var s := _session_depuis_bravo()
	s.mode_simple = true
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T3"))
	for i in 45 * 60:
		s.avancer(1.0 / 60.0)
		verifier(not s.dyn.urgence, "pas de freinage d'urgence automatique")
		if s.dyn.position > 520.0 or s.termine:
			break
	verifier(s.erreurs.has("survitesse"), "zone à 30 traversée trop vite : faute au bilan")


func test_phrases_distances() -> void:
	verifier_egal(EvaluationArret.distance_parlee(1.0), "1 mètre", "un mètre au singulier")
	verifier_egal(EvaluationArret.distance_parlee(2.5), "2,5 mètres", "virgule française")
	verifier_egal(EvaluationArret.distance_parlee(0.3), "30 centimètres", "centimètres")


func test_bilan_lisible() -> void:
	var s := Fab.session()
	var b := Bilan.lignes(s)
	verifier_egal(b.size(), 4, "quatre rubriques (pas d'accident)")
	verifier(str(b[0]["titre"]).begins_with("Note des arrêts"), "la note vient en premier")


## Manipulateur MP89CC : 4 crans de traction, neutre, 4 de freinage, puis l'urgence à part.
func test_crans_manipulateur() -> void:
	var m := Manipulateur.new()
	verifier_egal(Manipulateur.CRANS.size(), 10, "T4…T1, N, F1…F4, Urgence")
	verifier_egal(Manipulateur.CRANS[Manipulateur.NEUTRE]["code"], "N", "index du neutre")
	verifier_egal(Manipulateur.index_de("T4"), 0, "pleine puissance tout en haut")
	verifier_egal(Manipulateur.index_de("U"), Manipulateur.URGENCE, "urgence tout en bas")
	m.placer(0)
	verifier_proche(m.traction(), 1.0, 0.001, "T4 = pleine puissance")
	m.relacher()
	verifier(m.est_neutre(), "doigt levé = neutre")
	var avant := -1.0
	for i in range(Manipulateur.NEUTRE + 1, Manipulateur.URGENCE):
		var f: float = Manipulateur.CRANS[i]["frein"]
		verifier(f > avant, "freinage croissant vers le bas")
		avant = f


func test_cran_urgence_declenche_le_freinage() -> void:
	var s := Fab.session()
	_ecouter(s)
	_quitter_quai(s)
	s.placer_cran(Manipulateur.index_de("T3"))
	Fab.avancer(s, 6.0)
	s.placer_cran(Manipulateur.URGENCE)
	verifier(s.dyn.urgence, "cran Urgence = freinage d'urgence")
	verifier(sons.has("urgence"), "son d'urgence")
	s.relacher_manipulateur()
	Fab.avancer(s, 20.0)
	verifier(not s.dyn.urgence, "réarmé à l'arrêt, manette au neutre")


## Menu de départ : le trajet commence à la station choisie (repère à r = 0).
func test_station_de_depart() -> void:
	var def := {"nom": "Alpha → Charlie", "sens": 1, "stations": ["a", "b", "c"], "voyageurs": 300, "temps_arret_s": 10}
	var t := Trajet.creer("test", def, Fab.ligne(), 90.0, "b")
	verifier_egal(t.arrets.size(), 2, "arrêts à partir de Bravo")
	verifier_egal(t.arrets[0]["nom"], "Bravo", "départ à Bravo")
	verifier_proche(t.arrets[0]["r_repere"], 0.0, 0.01, "r = 0 au repère de départ")
	verifier(t.arrets[1]["dernier"], "Charlie reste le dernier arrêt")
	verifier_egal(Trajet.creer("test", def, Fab.ligne(), 90.0).arrets.size(), 3, "sans station : trajet entier")
	verifier_egal(Trajet.creer("test", def, Fab.ligne(), 90.0, "c").arrets.size(), 3, "terminus d'arrivée ignoré")
	verifier_egal(Trajet.creer("test", def, Fab.ligne(), 90.0, "z").arrets.size(), 3, "station inconnue ignorée")
	var s := SessionConduite.new(t, Fab.spec())
	_ecouter(s)
	s.demarrer()
	verifier(messages.any(func(m): return "à quai à Bravo" in m), "accueil à la station de départ")
	verifier_egal(s.arrets.arret_vise()["nom"], "Bravo", "arrêt en cours : la station de départ")


## Heure du jeu : avance avec le temps de jeu (pas en pause), passe minuit, est sauvegardée.
func test_heure_et_meteo() -> void:
	var s := Fab.session()
	s.heure_jeu_s = 86400.0 - 2.0
	s.meteo = "pluie"
	Fab.avancer(s, 3.0)
	verifier_proche(s.heure_jeu_s, 1.0, 0.05, "l'heure avance et passe minuit")
	s.en_pause = true
	Fab.avancer(s, 2.0)
	verifier_proche(s.heure_jeu_s, 1.0, 0.05, "l'heure s'arrête en pause")
	var s2 := SessionConduite.new(Fab.trajet(), Fab.spec())
	s2.depuis_dict(JSON.parse_string(JSON.stringify(s.vers_dict())))
	verifier_proche(s2.heure_jeu_s, s.heure_jeu_s, 0.01, "heure reprise")
	verifier_egal(s2.meteo, "pluie", "météo reprise")
	var s3 := SessionConduite.new(Fab.trajet(), Fab.spec())
	s3.depuis_dict({})
	verifier_egal(s3.meteo, "soleil", "ancienne sauvegarde : météo par défaut")
