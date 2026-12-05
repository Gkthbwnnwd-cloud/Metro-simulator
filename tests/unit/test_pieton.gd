extends "res://tests/test_case.gd"
## Tests du conducteur à pied (game/pieton/, docs/contrats/pieton.md) : sortie de cabine,
## collisions, montée dans la rame, bord du quai, voie sous tension, coupure du courant.
## Ligne de test : station Alpha (pk 500, quais latéraux de 90 m, x de ±3 à ±7 m) ; la rame
## du joueur est à quai sur la voie 1 (x = 1,65 m), portes ouvertes à droite.

const Fab := preload("res://tests/fixtures/fabrique.gd")
const PK_QUAI := 500.0
const DT := 1.0 / 60.0


## [session, géométrie, contrôleur, courant, dangers]
func _scene() -> Array:
	var s: SessionConduite = Fab.session()
	var geo := GeometriePieton.new(PlanLigne.new(s.trajet))
	geo.rame.regler(s.trajet.pk_de_r(s.dyn.position), s.trajet.sens, s.trajet.longueur_train, ReglesPieton.cote_ouvert(s))
	var c := ControleurPieton.new(geo)
	var courant := CourantTraction.new()
	var dangers := DangersPieton.new(courant)
	c.juge_descente = dangers.juger_descente
	return [s, geo, c, courant, dangers]


## Marche (avant, côté) pendant `duree` s en surveillant les dangers.
func _marcher(c: ControleurPieton, d: DangersPieton, avant: float, cote: float, duree: float, rames: Array = []) -> void:
	var t := 0.0
	while t < duree:
		c.marcher(avant, cote, DT)
		d.surveiller(c, DT, rames)
		t += DT


func test_sortie_refusee_en_mouvement() -> void:
	# Demande du joueur : on descend à tout moment une fois arrêté (portes ouvertes comprises).
	var s: SessionConduite = Fab.session()
	verifier_egal(ReglesPieton.raison_refus(s), "", "à quai, arrêté, portes ouvertes : sortie possible")
	s.portes.etat = Portes.Etat.FERMEES
	verifier_egal(ReglesPieton.raison_refus(s), "", "à quai, arrêté, au neutre, portes fermées : sortie possible")
	s.dyn.vitesse = 5.0
	verifier_egal(ReglesPieton.raison_refus(s), "Arrêtez la rame pour descendre.", "en mouvement : une seule phrase")
	s.dyn.vitesse = 0.0
	s.manip.placer(Manipulateur.index_de("T2"))
	verifier_egal(ReglesPieton.raison_refus(s), "", "manipulateur hors neutre, rame arrêtée : sortie possible")


func test_point_de_sortie_sur_le_quai() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[1]
	var p := ReglesPieton.point_sortie(geo, false)
	verifier(not p.is_empty(), "un point de sortie existe à quai")
	verifier(float(p["x"]) > 3.0, "le pied est posé sur le quai de droite")
	verifier_egal(str(geo.sol(float(p["pk"]), float(p["x"]))["type"]), "quai", "sol du point de sortie")


func test_marche_bloquee_par_un_mur() -> void:
	var sc := _scene()
	var c: ControleurPieton = sc[2]
	var d: DangersPieton = sc[4]
	var butees: Array[String] = []
	c.bute.connect(func(r: String) -> void: butees.append(r))
	c.placer(470.0, 5.0)
	_marcher(c, d, 0.0, 1.0, 6.0) # pas de côté vers le mur (x croissants)
	verifier(c.x > 6.0, "le piéton a avancé jusqu'au mur (x = %.2f)" % c.x)
	verifier(c.x <= 7.0 - GeometriePieton.MARGE_MUR - ControleurPieton.RAYON + 0.001, "le mur arrête le piéton (x = %.2f)" % c.x)
	verifier("mur" in butees, "butée sur le mur signalée")
	# Vitesse de marche réaliste : 1,3 m/s.
	c.placer(470.0, 5.0)
	var fait := 0.0
	for i in 60:
		fait += c.marcher(1.0, 0.0, DT)
	verifier_proche(fait, ControleurPieton.VITESSE, 0.05, "1,3 m parcourus en 1 s")


func test_monter_par_une_porte_ouverte() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[1]
	var c: ControleurPieton = sc[2]
	var d: DangersPieton = sc[4]
	var pk_porte := geo.rame.pk_tete - EmpriseRame.LONG_CAISSE * 0.5 # porte du milieu, voiture 1
	c.placer(pk_porte, 3.6)
	_marcher(c, d, 0.0, -1.0, 2.0)
	verifier(c.dans_rame, "le piéton est monté dans la voiture")
	verifier_egal(c.lieu, "rame", "lieu")
	verifier_proche(c.y, GeometriePieton.Y_PLANCHER, 0.001, "sur le plancher")
	# Entre deux portes, la caisse bloque.
	c.placer(pk_porte - 2.3, 3.6)
	_marcher(c, d, 0.0, -1.0, 2.0)
	verifier(not c.dans_rame, "la paroi entre deux portes bloque")


func test_danger_bord_de_quai() -> void:
	var sc := _scene()
	var c: ControleurPieton = sc[2]
	var d: DangersPieton = sc[4]
	var cles: Array[String] = []
	var sons: Array[String] = []
	var questions: Array[String] = []
	d.message.connect(func(_t: String, _p: int, k: String) -> void: cles.append(k))
	d.son.connect(func(n: String) -> void: sons.append(n))
	d.confirmation.connect(func(q: String) -> void: questions.append(q))
	c.placer(PK_QUAI, -4.5) # quai de gauche, sans rame : bord en x = -3
	_marcher(c, d, 0.0, 1.0, 3.0) # vers la voie
	verifier("bord_quai" in cles, "avertissement vocal du bord du quai")
	verifier("alerte" in sons, "bip d'alerte près du bord")
	verifier(not questions.is_empty(), "mode facile : confirmation demandée avant de descendre")
	verifier_egal(c.lieu, "quai", "sans réponse Oui, on reste sur le quai")


func test_accident_sur_la_voie_sans_coupure_mode_realiste() -> void:
	var sc := _scene()
	var c: ControleurPieton = sc[2]
	var d: DangersPieton = sc[4]
	d.mode = "realiste"
	var causes: Array[String] = []
	var fautes: Array[String] = []
	d.accident.connect(func(cause: String, _t: String, _x: String) -> void: causes.append(cause))
	d.faute.connect(func(code: String, _t: String) -> void: fautes.append(code))
	c.placer(PK_QUAI, -4.5)
	_marcher(c, d, 0.0, 1.0, 3.0)
	verifier_egal(",".join(causes), "electrocution", "accident : courant de traction")
	verifier("voie_sans_coupure" in fautes, "la radio crie (faute grave)")
	verifier(not d.actif, "dangers figés jusqu'à la reprise")


func test_mode_facile_electrocution_evitee() -> void:
	var sc := _scene()
	var c: ControleurPieton = sc[2]
	var d: DangersPieton = sc[4]
	var causes: Array[String] = []
	d.accident.connect(func(cause: String, _t: String, _x: String) -> void: causes.append(cause))
	c.placer(PK_QUAI, -4.5)
	_marcher(c, d, 0.0, 1.0, 2.0)
	d.confirme = true # le joueur insiste (Oui)
	_marcher(c, d, 0.0, 1.0, 1.0)
	verifier(causes.is_empty(), "mode facile : pas d'accident")
	verifier(c.lieu != "voie", "remis sur le quai après l'alarme (lieu : %s)" % c.lieu)


func test_voie_sure_apres_coupure() -> void:
	var sc := _scene()
	var c: ControleurPieton = sc[2]
	var courant: CourantTraction = sc[3]
	var d: DangersPieton = sc[4]
	d.mode = "realiste"
	var causes: Array[String] = []
	d.accident.connect(func(cause: String, _t: String, _x: String) -> void: causes.append(cause))
	verifier(courant.demander(), "demande de coupure transmise")
	courant.avancer(2.0)
	verifier(not courant.coupe, "pas encore confirmé par le PCC")
	courant.avancer(CourantTraction.DELAI_CONFIRMATION)
	verifier(courant.coupe, "coupure confirmée")
	c.placer(PK_QUAI, -4.5)
	_marcher(c, d, 0.0, 1.0, 3.0)
	verifier_egal(c.lieu, "voie", "descendu sur la voie")
	verifier(causes.is_empty(), "courant coupé : la voie est sûre")
	verifier(not courant.retablir(true), "rétablissement refusé depuis la voie")
	# Une rame qui arrive reste un danger, même courant coupé.
	var rame := {"sens": -1, "pk_tete": c.pk - 10.0, "longueur": 75.4, "vitesse": 3.0}
	d.surveiller(c, DT, [rame])
	verifier_egal(",".join(causes), "rame", "rame sur la voie : accident")


func test_remonter_sur_le_quai() -> void:
	var sc := _scene()
	var c: ControleurPieton = sc[2]
	var courant: CourantTraction = sc[3]
	var d: DangersPieton = sc[4]
	courant.demander()
	courant.avancer(10.0)
	c.placer(PK_QUAI, -4.5)
	_marcher(c, d, 0.0, 1.0, 3.0)
	verifier_egal(c.lieu, "voie", "sur la voie")
	_marcher(c, d, 0.0, -1.0, 4.0) # pousser vers le quai
	verifier_egal(c.lieu, "quai", "remonté sur le quai")
	verifier(courant.retablir(false), "courant rétabli depuis le quai")
	verifier(not courant.coupe, "courant rétabli")
