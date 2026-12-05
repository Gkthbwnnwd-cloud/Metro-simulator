extends "res://tests/test_case.gd"
## Commandes de cabine (disposition définitive du 04/12/2026) : conditions du carré rouge
## « Sortir », états du bouton jaune « Aiguille » (demander, manœuvre, confirmer par appui
## long), priorité de la radio dans la file des voix, retour au neutre au lever du doigt.

const Fab := preload("res://tests/fixtures/fabrique.gd")

var messages: Array[String] = []
var sons: Array[String] = []


func _ecouter(s: SessionConduite) -> void:
	s.message.connect(func(t, _p, _c): messages.append(t))
	s.son.connect(func(n): sons.append(n))


## Session à la première station, portes fermées après le temps d'arrêt.
func _session_portes_fermees() -> SessionConduite:
	var s := Fab.session()
	Fab.avancer(s, s.trajet.temps_arret_s + 0.5)
	s.commande_portes()
	Fab.avancer(s, 6.0)
	return s


func test_sortir_conditions() -> void:
	# Demande du joueur : sortie permise dès que la rame est arrêtée (portes ouvertes ou non,
	# manipulateur, frein, à quai ou en ligne) ; en marche, une seule phrase.
	var s := Fab.session()
	verifier(ReglesCommandes.a_quai(s), "au départ, la rame est à quai")
	verifier_egal(ReglesCommandes.raison_sortie(s), "", "portes ouvertes : sortie possible")
	s = _session_portes_fermees()
	verifier_egal(ReglesCommandes.raison_sortie(s), "", "à quai, arrêté, portes fermées : sortie possible")
	s.placer_cran(Manipulateur.index_de("T1"))
	verifier_egal(ReglesCommandes.raison_sortie(s), "", "manipulateur hors neutre mais rame arrêtée : sortie possible")
	s.relacher_manipulateur()
	s.dyn.vitesse = 5.0
	verifier_egal(ReglesCommandes.raison_sortie(s), "Arrêtez la rame pour descendre.", "en marche : une seule phrase")
	s.dyn.vitesse = 0.0
	s.dyn.position += 400.0 # entre deux stations
	verifier(not ReglesCommandes.a_quai(s), "entre deux stations : pas à quai")
	verifier_egal(ReglesCommandes.raison_sortie(s), "", "en ligne, arrêté : sortie possible (coupure demandée d'office)")
	verifier_egal(ReglesCommandes.raison_sortie(null), "Aucun trajet en cours.", "sans session")


## Bouton jaune : demander au PCC (train arrêté), manœuvre, puis confirmer par appui long.
func test_bouton_aiguille() -> void:
	var s := _session_portes_fermees()
	_ecouter(s)
	var b := BranchementTerminus.new()
	b.session = s
	var pk := s.trajet.pk_de_r(s.dyn.position) + 60.0 * s.trajet.sens
	b.aiguilles = Aiguilles.creer([{"type": "simple", "voie": 1, "pk": pk}])
	verifier_egal(b.etat_aiguille_devant(), "aucune", "aiguille en position, rien demandé : rien à faire")
	b.aiguilles.forcer("A1", "deviee")
	verifier_egal(b.etat_aiguille_devant(), "demander", "aiguille mal placée : Demander")
	b.confirmer_aiguille()
	verifier(messages.back().contains("Rien à confirmer"), "appui long trop tôt : expliqué, rien ne change")
	b.bouton_aiguille()
	verifier(sons.has("radio_bip"), "la demande passe par la radio (bip)")
	verifier(messages.any(func(m): return m.contains("je demande l'aiguille A1")), "le conducteur demande au PCC")
	verifier_egal(b.etat_aiguille_devant(), "manoeuvre", "PCC d'accord : manœuvre")
	b.aiguilles.avancer(Aiguilles.DUREE_MANOEUVRE + 0.1)
	verifier_egal(b.etat_aiguille_devant(), "confirmer", "en position : à confirmer")
	b.bouton_aiguille()
	verifier(messages.back().contains("Gardez le doigt appuyé"), "appui court : comment confirmer")
	b.confirmer_aiguille()
	verifier_egal(b.etat_aiguille_devant(), "confirmee", "confirmée par l'appui long")
	verifier(messages.any(func(m): return m.contains("je confirme")), "confirmation dite à la radio")
	b.free()


func test_bouton_aiguille_refus_en_marche() -> void:
	var s := _session_portes_fermees()
	_ecouter(s)
	var b := BranchementTerminus.new()
	b.session = s
	var pk := s.trajet.pk_de_r(s.dyn.position) + 80.0 * s.trajet.sens
	b.aiguilles = Aiguilles.creer([{"type": "simple", "voie": 1, "pk": pk}])
	b.aiguilles.forcer("A1", "deviee")
	s.dyn.vitesse = 4.0
	b.bouton_aiguille()
	verifier(messages.any(func(m): return m.contains("Arrêtez d'abord")), "le PCC refuse si le train roule")
	verifier_egal(b.etat_aiguille_devant(), "demander", "rien n'a bougé")
	b.free()


func test_etats_du_bouton_jaune() -> void:
	for e in ["aucune", "demander", "manoeuvre", "confirmer", "confirmee"]:
		var d := ReglesCommandes.etat_aiguille(e)
		verifier(str(d["mot"]) != "" and str(d["libelle"]) != "", "%s : mot et étiquette" % e)
	verifier(not bool(ReglesCommandes.etat_aiguille("demander")["inactif"]), "Demander : actif")
	verifier(not bool(ReglesCommandes.etat_aiguille("confirmer")["inactif"]), "Confirmer : actif")
	verifier_egal(ReglesCommandes.etat_aiguille("inconnu")["mot"], "Aiguille", "état inconnu = aucune")


## Une seule voix : la radio du PCC passe avant le guidage, la sécurité avant tout.
func test_priorite_radio_et_securite() -> void:
	var dits: Array[String] = []
	var f := FileVoix.new()
	f.parler.connect(func(_id, t, _i): dits.append(t))
	f.demander("Conseil long", 1, "conseil")
	f.demander("PCC : message", 2, "radio")
	verifier_egal(dits.back(), "PCC : message", "la radio coupe le guidage")
	f.demander("Traction 2", 1, "cran")
	verifier_egal(dits.back(), "PCC : message", "le guidage ne coupe pas la radio")
	f.demander("Annonce voyageurs", 3, "annonce")
	f.demander("Guidage", 1, "x")
	f.demander("Freinage d'urgence.", 0, "urgence")
	verifier_egal(dits.back(), "Freinage d'urgence.", "la sécurité coupe la radio")
	while not f.en_cours.is_empty():
		f.fin(f.en_cours["id"])
	verifier_egal(dits.back(), "Annonce voyageurs", "les annonces passent en dernier")
	verifier(dits.find("Guidage") < dits.find("Annonce voyageurs"), "le guidage avant les annonces")
	verifier(FileVoix.rang(0) < FileVoix.rang(2) and FileVoix.rang(2) < FileVoix.rang(1) and FileVoix.rang(1) < FileVoix.rang(3), "ordre : sécurité, radio, guidage, annonces")


## Doigt levé = neutre, toujours (comportement par défaut, sans réglage).
func test_doigt_leve_neutre() -> void:
	var m := ManipulateurTactile.new()
	var d := DispositionConduite.calculer(Vector2(750, 390), {"taille_interface": "petite"})
	var r_manip: Rect2 = d["manip"]
	var bandes: Array[Rect2] = []
	for b in d["crans"]:
		bandes.append(Rect2((b as Rect2).position - r_manip.position, (b as Rect2).size))
	m.bandes = bandes
	var crans: Array[int] = []
	var relache := [0]
	m.cran_demande.connect(func(i: int) -> void: crans.append(i))
	m.relache.connect(func() -> void: relache[0] += 1)
	m.toucher_debut(Vector2(30, 100))
	m.toucher_glisse(Vector2(30, 100 - 3.0 * 40.0))
	verifier(crans.back() < Manipulateur.NEUTRE, "glisser vers le haut : traction")
	m.toucher_fin(Vector2(30, 0), true)
	verifier_egal(relache[0], 1, "doigt levé : retour au neutre demandé")
	m.toucher_debut(Vector2(30, 100))
	m.toucher_glisse(Vector2(30, 100 + 2.0 * 40.0))
	verifier(crans.back() > Manipulateur.NEUTRE, "glisser vers le bas : freinage")
	m.free()
	var s := Fab.session()
	s.placer_cran(Manipulateur.index_de("T2"))
	s.relacher_manipulateur()
	verifier(s.manip.est_neutre(), "la session revient au neutre")


## Aucune limite forcée : au-dessus de la limite, aucun freinage automatique (information seule).
func test_limite_information_seulement() -> void:
	var s := _session_portes_fermees()
	s.placer_cran(Manipulateur.index_de("T4"))
	Fab.avancer(s, 40.0)
	verifier(s.vitesse_kmh() > s.limite_kmh(), "le train peut dépasser la limite (%d > %d)" % [int(s.vitesse_kmh()), int(s.limite_kmh())])
	verifier(not s.dyn.urgence, "aucun freinage d'urgence automatique")
