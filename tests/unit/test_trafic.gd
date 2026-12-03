extends "res://tests/test_case.gd"
## Trafic : intervalles selon l'heure, rames du jeu (arrêts, signaux), rame devant le
## joueur (attente, alerte 300 / 200 / 100 m), perturbation.

const Fab := preload("res://tests/fixtures/fabrique.gd")

var messages: Array[String] = []


func _trafic(l: LineData = null, avec_entrees: bool = false) -> Trafic:
	if l == null:
		l = Fab.ligne()
	var t := Trafic.new(l, Signalisation.creer(l), Fab.spec())
	t.rng.seed = 6
	t.voies_actives = {1: avec_entrees, -1: avec_entrees}
	return t


func _joueur(pk: float, sens: int = 1) -> Dictionary:
	return {"id": "joueur", "sens": sens, "pk_tete": pk, "longueur": 90.0, "vitesse": 0.0}


func test_intervalles_selon_l_heure() -> void:
	verifier_egal(Trafic.intervalle_s(8.0), 120.0, "pointe du matin : 2 min")
	verifier_egal(Trafic.intervalle_s(18.5), 120.0, "pointe du soir : 2 min")
	verifier_egal(Trafic.intervalle_s(12.0), 240.0, "journée : 4 min")
	verifier_egal(Trafic.intervalle_s(9.6), 240.0, "fin de pointe à 9 h 30")
	verifier_egal(Trafic.intervalle_s(21.0), 360.0, "soir : 6 min")
	verifier_egal(Trafic.intervalle_s(19.6), 360.0, "fin de pointe à 19 h 30")
	verifier_egal(Trafic.intervalle_s(12.0, true), 360.0, "dimanche : +50 %")
	verifier_egal(Trafic.intervalle_s(8.0, true), 180.0, "dimanche matin : +50 %")


## Entrées de rames au bout de la ligne : une toutes les 2 min en pointe, 6 min le soir.
func test_entrees_suivent_l_heure() -> void:
	var comptes: Array[int] = []
	for h in [8.0, 21.0]:
		var t := _trafic(null, true)
		t.voies_actives[-1] = false
		t.heure_h = h
		var n := [0]
		t.rame_ajoutee.connect(func(_r): n[0] += 1)
		for i in 30 * 370:
			t.avancer(1.0 / 30.0, {})
		comptes.append(n[0])
	verifier_entre(float(comptes[0]), 3.0, 4.0, "pointe : une rame toutes les 2 min (370 s)")
	verifier_egal(comptes[1], 2, "soir : une rame toutes les 6 min (370 s)")


func test_rame_ia_s_arrete_en_station() -> void:
	var t := _trafic()
	var r := t.ajouter_rame(1, 100.0)
	var arretee := false
	for i in 60 * 120:
		t.avancer(1.0 / 60.0, {})
		if r.etat == RameTrafic.Etat.QUAI and not arretee:
			arretee = true
			verifier_proche(r.pk_tete(), 543.5, RameTrafic.TOLERANCE_REPERE, "arrêt au repère d'Alpha")
			verifier(r.dyn.est_arrete(), "rame arrêtée à quai")
		if r.stations_desservies.size() > 0 and r.etat == RameTrafic.Etat.ROULE and r.pk_tete() > 700.0:
			break
	verifier(arretee, "la rame s'est arrêtée en station")
	verifier(r.stations_desservies.has("Alpha"), "Alpha desservie puis départ")
	verifier(r.vitesse_kmh() <= 63.0, "limite respectée")


func test_rame_ia_respecte_signal_ferme() -> void:
	var t := _trafic()
	var devant := t.ajouter_rame(1, 1000.0)
	devant.bloquer(600.0)
	var derriere := t.ajouter_rame(1, 600.0)
	derriere.indice_arret = derriere.arrets.size() # aucune station avant le signal
	for i in 60 * 90:
		t.avancer(1.0 / 60.0, {})
	verifier(derriere.pk_tete() < 792.33, "arrêt avant le signal fermé (tête au pk %.1f)" % derriere.pk_tete())
	verifier(derriere.dyn.est_arrete(), "la rame attend au signal")
	verifier(devant.pk_tete() == 1000.0, "la rame bloquée ne bouge pas")


func test_peuplement_devant_le_joueur() -> void:
	var t := _trafic()
	t.voies_actives = {1: true, -1: true}
	t.heure_h = 8.0
	t.peupler(_joueur(543.5))
	for r in t.rames:
		if r.sens == 1:
			verifier(r.pk_tete() > 543.5 + Trafic.DISTANCE_MIN_JOUEUR, "aucune rame derrière ou contre le joueur")
		verifier_egal(r.etat, RameTrafic.Etat.QUAI, "rame placée à quai")
	verifier(t.rames.any(func(r): return r.sens == -1), "rames en sens inverse")
	verifier(not t.rame_devant(_joueur(543.5)).is_empty(), "une rame devant le joueur")


## Une rame bloquée devant (perturbation) : le joueur doit attendre au signal.
## Conduite libre : rien n'arrête le joueur à sa place devant le canton occupé ; s'il
## continue en traction, il franchit le signal fermé (faute au bilan).
func test_joueur_non_freine_devant_rame_arretee() -> void:
	var s := Fab.session()
	s.message.connect(func(m, _p, _c): messages.append(m))
	var t := _trafic(s.trajet.ligne)
	var ctrl := ControleSignaux.new(s, t.signalisation)
	t.annonce.connect(s.dire)
	t.ajouter_rame(1, 1150.0)
	var j := _joueur(ctrl.pk_tete())
	verifier(t.bloquer_rame_devant(j, 5.0) != "", "perturbation déclenchée")
	verifier(messages.any(func(m): return "PCC" in m), "le PCC prévient le joueur")
	Fab.avancer(s, s.trajet.temps_arret_s + 0.5)
	s.commande_portes()
	Fab.avancer(s, 6.0)
	s.placer_cran(Manipulateur.index_de("T1"))
	for i in 60 * 90:
		s.avancer(1.0 / 60.0)
		ctrl.verifier()
		t.avancer(1.0 / 60.0, _joueur(ctrl.pk_tete()))
		ctrl.annoncer()
	verifier(not s.dyn.urgence, "aucun freinage automatique")
	verifier(ctrl.pk_tete() > 1025.7, "le joueur peut entrer dans le canton occupé")
	verifier(s.erreurs.has("signal_ferme"), "signal fermé franchi : faute au bilan")


func test_alerte_300_200_100_une_seule_fois() -> void:
	var s := Fab.session()
	s.message.connect(func(m, _p, _c): messages.append(m))
	var t := _trafic(s.trajet.ligne)
	var r := t.ajouter_rame(1, 1200.0) # queue au pk 1110
	r.bloquer(600.0)
	var alerte := AlerteRameDevant.new(s, t)
	var pk := 700.0
	while pk < 1060.0: # approche, petit recul, puis nouvelle approche
		alerte.avancer(_joueur(pk))
		pk += 1.0
		if absf(pk - 815.0) < 0.5:
			for k in 10:
				alerte.avancer(_joueur(pk - k))
	for p in [300, 200, 100]:
		var n := messages.filter(func(m): return m == "Métro devant vous à %d mètres." % p).size()
		verifier_egal(n, 1, "alerte à %d m dite une fois" % p)
