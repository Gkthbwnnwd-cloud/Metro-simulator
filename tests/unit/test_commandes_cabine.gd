extends "res://tests/test_case.gd"
## Commandes de cabine (disposition définitive du 04/12/2026) : conditions du carré rouge
## « Sortir », bouton jaune « Aiguille » qui agit tout de suite (Dévier / Normale, appui long =
## état), priorité de la radio dans la file des voix, retour au neutre au lever du doigt.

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


## Bouton jaune (décision du joueur du 05/12/2026) : il agit tout de suite à l'appui, sans
## confirmation ni écran bloquant : voix courte, moteur et lames, position contrôlée.
func test_bouton_aiguille() -> void:
	var s := _session_portes_fermees()
	_ecouter(s)
	var b := BranchementTerminus.new()
	b.brancher(s, null, null, null, {}, null, null)
	var pk := s.trajet.pk_de_r(s.dyn.position) + 60.0 * s.trajet.sens
	b.aiguilles = Aiguilles.creer([{"type": "simple", "voie": 1, "pk": pk}])
	b.aiguilles.position_changee.connect(b._sur_aiguille)
	verifier_egal(b.etat_aiguille_devant(), "devier", "aiguille normale devant : le bouton propose Dévier")
	b.bouton_aiguille()
	verifier(Aiguilles.en_mouvement(b.aiguilles.aiguille("A1")), "un seul appui : l'aiguille bouge tout de suite")
	verifier(messages.back().contains("position déviée"), "voix courte : la position visée")
	verifier(sons.has("chuintement_air"), "son du moteur d'aiguille")
	verifier_egal(b.etat_aiguille_devant(), "manoeuvre", "pendant le mouvement : Manœuvre")
	b.bouton_aiguille()
	verifier(messages.back().contains("en mouvement"), "appui pendant le mouvement : expliqué")
	b.aiguilles.avancer(Aiguilles.DUREE_MANOEUVRE + 0.1)
	verifier_egal(b.aiguilles.aiguille("A1")["position"], "deviee", "position déviée atteinte, sans confirmation")
	verifier(messages.back().contains("contrôlée"), "voix courte : aiguille contrôlée")
	verifier_egal(b.etat_aiguille_devant(), "remettre", "le bouton propose maintenant Normale")
	b.confirmer_aiguille()
	verifier(messages.back().contains("déviée"), "appui long : l'état est dit")
	b.bouton_aiguille()
	b.aiguilles.avancer(Aiguilles.DUREE_MANOEUVRE + 0.1)
	verifier_egal(b.aiguilles.aiguille("A1")["position"], "normale", "deuxième appui : retour en position normale")
	b.free()


## Itinéraire prévu (demi-tour, dépôt) : le bouton lance la manœuvre prévue.
func test_bouton_aiguille_itineraire_prevu() -> void:
	var s := _session_portes_fermees()
	var b := BranchementTerminus.new()
	b.brancher(s, null, null, null, {}, null, null)
	var pk := s.trajet.pk_de_r(s.dyn.position) + 60.0 * s.trajet.sens
	b.aiguilles = Aiguilles.creer([{"type": "simple", "voie": 1, "pk": pk}])
	b.voulu["A1"] = "deviee"
	verifier_egal(b.cible_bouton(b.aiguilles.aiguille("A1")), "deviee", "position prévue")
	b.aiguilles.forcer("A1", "deviee")
	verifier_egal(b.cible_bouton(b.aiguilles.aiguille("A1")), "normale", "déjà en place : bascule")
	b.free()


## En marche tout près de l'aiguille : enclenchée, refus (les lames ne bougent pas sous la rame).
func test_bouton_aiguille_refus_trop_pres() -> void:
	var s := _session_portes_fermees()
	_ecouter(s)
	var b := BranchementTerminus.new()
	b.brancher(s, null, null, null, {}, null, null)
	var pk := s.trajet.pk_de_r(s.dyn.position) + 15.0 * s.trajet.sens
	b.aiguilles = Aiguilles.creer([{"type": "simple", "voie": 1, "pk": pk}])
	s.dyn.vitesse = 4.0
	b.bouton_aiguille()
	verifier(messages.back().contains("Trop près"), "refus expliqué")
	verifier(not Aiguilles.en_mouvement(b.aiguilles.aiguille("A1")), "rien n'a bougé")
	b.aiguilles = Aiguilles.creer([{"type": "simple", "voie": 1, "pk": pk + 100.0}])
	b.bouton_aiguille()
	verifier(Aiguilles.en_mouvement(b.aiguilles.aiguille("A1")), "en marche, aiguille encore loin : elle bouge")
	b.free()


func test_etats_du_bouton_jaune() -> void:
	for e in ["aucune", "devier", "remettre", "manoeuvre", "locale"]:
		var d := ReglesCommandes.etat_aiguille(e)
		verifier(str(d["mot"]) != "" and str(d["libelle"]) != "", "%s : mot et étiquette" % e)
	verifier(not bool(ReglesCommandes.etat_aiguille("devier")["inactif"]), "Dévier : actif")
	verifier(not bool(ReglesCommandes.etat_aiguille("remettre")["inactif"]), "Normale : actif")
	verifier_egal(ReglesCommandes.etat_aiguille("inconnu")["mot"], "Aiguille", "état inconnu = aucune")


## Sortie de cabine permise rame arrêtée près d'une aiguille (manœuvre au levier).
func test_sortie_pres_d_une_aiguille() -> void:
	var s := _session_portes_fermees()
	s.dyn.position += 400.0
	# Consigne du joueur : sortir à tout moment une fois arrêté, même hors station (les dangers
	# du tunnel restent ceux du mode à pied).
	verifier_egal(ReglesCommandes.raison_sortie(s), "", "hors station, arrêté : sortie possible")
	s.set_meta("aiguille_proche", true)
	verifier_egal(ReglesCommandes.raison_sortie(s), "", "près d'une aiguille : sortie possible")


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
