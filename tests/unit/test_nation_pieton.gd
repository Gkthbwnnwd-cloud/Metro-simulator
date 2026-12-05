extends "res://tests/test_case.gd"
## Nation à pied (quai central entre les deux voies de la boucle, OSM 616555532) : traverser
## le quai jusqu'à l'autre bord, descendre sur l'autre voie courant coupé, la longer et
## remonter ; trémies entourées de parapets (pas de trou, pas de mur invisible) dont on
## descend l'escalier par l'entrée ; escalier montant de bout de quai praticable.

const Aide := preload("res://tests/unit/aide_stations_l6.gd")
const DT := 1.0 / 60.0


func _nation() -> Dictionary:
	for z in Aide.plan().zones:
		if Aide.id_de(z) == "nation":
			return z
	return {}


## [géométrie, contrôleur, courant, dangers] ; rame du joueur à quai sur la voie 1 (x > 0).
func _scene() -> Array:
	var z := _nation()
	var geo := GeometriePieton.new(Aide.plan())
	geo.rame.regler(float(z["pk"]) + 37.7, 1, 75.4, 0)
	var c := ControleurPieton.new(geo)
	var courant := CourantTraction.new()
	var d := DangersPieton.new(courant)
	c.juge_descente = d.juger_descente
	return [geo, c, courant, d]


func _marcher(c: ControleurPieton, d: DangersPieton, avant: float, cote: float, duree: float) -> void:
	var t := 0.0
	while t < duree:
		c.marcher(avant, cote, DT)
		d.surveiller(c, DT, [])
		t += DT


## pk du quai hors trémies et escaliers.
func _pk_libre(geo: GeometriePieton, z: Dictionary) -> float:
	var st := StyleStation.de_zone(geo.ligne.id, z)
	for f in [0.05, -0.1, 0.15, -0.2, 0.6, -0.65]:
		var pk := float(z["pk"]) + float(f) * float(z["demi_quai"])
		if not AccesStation.dans_tremie(z, st, pk, 0.0, 1.0):
			return pk
	return float(z["pk"])


func test_traverser_le_quai_central_jusqu_a_l_autre_voie() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[0]
	var c: ControleurPieton = sc[1]
	var courant: CourantTraction = sc[2]
	var d: DangersPieton = sc[3]
	var z := _nation()
	verifier(bool(z["central"]), "Nation : quai central")
	var h := SectionStation.demi_quai_central(z, geo.ligne.entraxe)
	var pk := _pk_libre(geo, z)
	c.placer(pk, h - 0.9) # côté de la rame du joueur
	_marcher(c, d, 0.0, -1.0, (2.0 * h - 1.6) / ControleurPieton.VITESSE)
	verifier(c.x < -h + 1.0, "traversé jusqu'à l'autre bord du quai (x = %.2f)" % c.x)
	verifier_egal(c.lieu, "quai", "toujours sur le quai")
	verifier(d.au_bord, "au bord : bande d'éveil signalée")
	# Courant coupé : on descend sur l'autre voie, on la longe, on remonte.
	courant.demander()
	courant.avancer(CourantTraction.DELAI_CONFIRMATION + 1.0)
	verifier(courant.coupe, "courant coupé")
	_marcher(c, d, 0.0, -1.0, 2.0)
	verifier_egal(c.lieu, "voie", "descendu sur l'autre voie")
	verifier(absf(c.x - geo.rame.x_voie(-1, c.pk)) < 1.8, "sur la voie 2 (x = %.2f)" % c.x)
	var pk0 := c.pk
	_marcher(c, d, 1.0, 0.0, 4.0)
	verifier(absf(c.pk - pk0) > 4.0, "on longe la voie (%.1f m)" % absf(c.pk - pk0))
	verifier(d.actif, "courant coupé et aucune rame : aucun accident")
	_marcher(c, d, 0.0, 1.0, 3.0)
	verifier_egal(c.lieu, "quai", "remonté sur le quai central")


func test_voie_sous_tension_reste_dangereuse() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[0]
	var c: ControleurPieton = sc[1]
	var d: DangersPieton = sc[3]
	d.mode = "realiste"
	var causes: Array[String] = []
	d.accident.connect(func(cause: String, _t: String, _x: String) -> void: causes.append(cause))
	var z := _nation()
	var h := SectionStation.demi_quai_central(z, geo.ligne.entraxe)
	c.placer(_pk_libre(geo, z), -h + 0.5)
	_marcher(c, d, 0.0, -1.0, 2.0)
	verifier_egal(",".join(causes), "electrocution", "courant non coupé : 750 V, accident (mode réaliste)")


func test_tremies_parapets_et_escaliers() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[0]
	var c: ControleurPieton = sc[1]
	var d: DangersPieton = sc[3]
	var z := _nation()
	var st := StyleStation.de_zone(geo.ligne.id, z)
	var tremies := AccesStation.tremies(z, st)
	verifier(tremies.size() >= 2, "deux trémies au milieu du quai")
	var tr: Array = tremies[0]
	var milieu := (float(tr[0]) + float(tr[1])) * 0.5
	# Sur le côté : parapet, on ne tombe pas dans la trémie.
	verifier(geo.bloque_par_mur(milieu, AccesStation.DEMI_TREMIE, ControleurPieton.RAYON), "parapet latéral : mur")
	c.placer(milieu, 2.4)
	_marcher(c, d, 0.0, -1.0, 3.0)
	verifier(c.x > AccesStation.DEMI_TREMIE, "arrêté par le parapet (x = %.2f)" % c.x)
	verifier_egal(c.lieu, "quai", "resté sur le quai")
	# Par l'entrée : on descend l'escalier, marche après marche.
	c.placer(float(tr[0]) - 1.5, 0.0)
	_marcher(c, d, 1.0, 0.0, 3.0)
	verifier_egal(c.lieu, "escalier", "dans l'escalier de la trémie")
	verifier(c.y < GeometriePieton.Y_QUAI - 0.5, "on descend (y = %.2f)" % c.y)
	_marcher(c, d, 1.0, 0.0, 8.0)
	verifier(c.pk < float(tr[1]), "le fond de la trémie (couloir) arrête la marche")
	verifier_proche(c.y, GeometriePieton.Y_QUAI - TremiesStation.MARCHES * TremiesStation.HAUTEUR_MARCHE, 0.01, "en bas des marches")
	_marcher(c, d, -1.0, 0.0, 9.0)
	verifier_egal(c.lieu, "quai", "remonté sur le quai")
	# Escalier montant de bout de quai : on y monte, le palier est en haut.
	var eb := AccesStation.escaliers_bout(z, st)
	verifier(eb.size() >= 1, "escalier montant de bout de quai")
	var e: Array = eb[0]
	var haut := geo.hauteur_central(z, (float(e[0]) + float(e[1])) * 0.5 + 2.0, 0.0)
	verifier(haut > 1.0, "escalier de bout praticable (%.2f m)" % haut)
