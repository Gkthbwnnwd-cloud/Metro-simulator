extends "res://tests/test_case.gd"
## Station dépassée : le jeu ne ramène JAMAIS le train à la station. La faute est notée,
## le PCC dit « poursuivez jusqu'à la prochaine station » ; sur demande au PCC, le joueur
## peut reculer lui-même au levier jusqu'au repère.

const Fab := preload("res://tests/fixtures/fabrique.gd")


## Session en marche vers Bravo (2e station), portes fermées, avec la radio du PCC.
func _en_route() -> SessionConduite:
	var s := Fab.session()
	s.portes.etat = Portes.Etat.FERMEES
	s.arrets.embarquement = false
	s.arrets._passer_a(1)
	var r := RadioPcc.new(s)
	s.radio = r
	s.evenement.connect(r.sur_evenement)
	return s


func _repere(s: SessionConduite, i: int) -> float:
	return float(s.trajet.arrets[i]["r_repere"])


func test_station_depassee_sans_retour_automatique() -> void:
	var s := _en_route()
	var bravo := _repere(s, 1)
	s.dyn.position = bravo + 25.0
	s.dyn.vitesse = 30.0 / 3.6
	Fab.avancer(s, 2.0)
	verifier(s.dyn.position > bravo + 40.0, "le train continue : jamais ramené à la station")
	verifier(not s.bloquee(), "aucun écran bloquant : on peut continuer à conduire")
	verifier(s.erreurs.has("station_brulee"), "la faute est notée au bilan")
	verifier_egal(s.arrets.indice, 2, "la station visée est maintenant la suivante")
	verifier(s.radio.journal.has("pcc_rappel_station"), "le PCC dit : poursuivez jusqu'à la prochaine station")
	Fab.avancer(s, 3.0)
	verifier_egal(s.erreurs.count("station_brulee"), 1, "une seule faute pour cette station")


func test_arret_apres_le_repere_sans_retour_automatique() -> void:
	var s := _en_route()
	var bravo := _repere(s, 1)
	s.dyn.position = bravo + 12.0
	s.dyn.vitesse = 1.0
	s.manip.placer(Manipulateur.DERNIER_FREIN) # freinage fort
	Fab.avancer(s, 4.0)
	verifier(s.dyn.est_arrete(), "le train s'est arrêté")
	var arret := s.dyn.position
	verifier(arret > bravo + 5.0, "arrêté après le repère")
	verifier(s.erreurs.has("depassement_repere"), "faute « arrêt après le repère » notée")
	verifier(not s.bloquee(), "aucun écran bloquant")
	Fab.avancer(s, 3.0)
	verifier_proche(s.dyn.position, arret, 0.01, "le train n'est pas replacé")


func test_recul_demande_au_pcc_puis_au_levier() -> void:
	var s := _en_route()
	var bravo := _repere(s, 1)
	s.dyn.position = bravo + 25.0
	s.dyn.vitesse = 30.0 / 3.6
	Fab.avancer(s, 1.0)
	verifier_egal(s.arrets.indice, 2, "station dépassée")
	s.manip.placer(Manipulateur.DERNIER_FREIN)
	Fab.avancer(s, 8.0)
	verifier(s.dyn.est_arrete(), "arrêté après la station")
	var loin := s.dyn.position - bravo
	verifier(loin < Gestion.RECUL_MAX, "assez près pour reculer (%d m)" % int(loin))
	s.radio_bien_recu() # bouton Radio : demande de recul
	verifier(s.radio.journal.has("pcc_reponse_recul"), "le PCC autorise le recul")
	verifier(s.arrets.recul, "marche arrière")
	verifier_egal(s.arrets.indice, 1, "on vise de nouveau la station dépassée")
	verifier_egal(s.dyn.position - bravo, loin, "le PCC ne déplace pas le train")
	# Le joueur recule lui-même : levier en traction, puis freinage près du repère.
	s.manip.placer(Manipulateur.NEUTRE - 1)
	var vmax := 0.0
	var t := 0.0
	while t < 120.0 and s.dyn.position - bravo > 2.0:
		s.avancer(1.0 / 60.0)
		vmax = maxf(vmax, s.vitesse_kmh())
		t += 1.0 / 60.0
	verifier(s.dyn.position - bravo <= 2.0, "le train a reculé jusqu'au repère")
	verifier(vmax <= 10.5, "recul à 10 km/h au plus (%.1f)" % vmax)
	s.manip.placer(Manipulateur.DERNIER_FREIN)
	Fab.avancer(s, 4.0)
	verifier(not s.arrets.recul, "arrêté au repère : retour en marche avant")
	verifier_egal(s.dyn.sens, 1.0, "sens avant")
	verifier(absf(s.arrets.distance_repere()) < 3.0, "au repère de Bravo")


func test_recul_refuse_si_trop_loin() -> void:
	var s := _en_route()
	var bravo := _repere(s, 1)
	s.dyn.position = bravo + 25.0
	s.dyn.vitesse = 30.0 / 3.6
	Fab.avancer(s, 1.0)
	s.dyn.position = bravo + Gestion.RECUL_MAX + 50.0
	s.dyn.vitesse = 0.0
	s.radio_bien_recu()
	verifier(s.radio.journal.has("pcc_reponse_recul_refus"), "trop loin : le PCC refuse")
	verifier(not s.arrets.recul, "pas de marche arrière")
	verifier_egal(s.arrets.indice, 2, "on continue vers la station suivante")


const Gestion := preload("res://core/gestion_arrets.gd")
