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


## Debout sur le quai à côté d'une trémie, la caméra (3e personne) ne descend jamais dans le
## trou ni sous la dalle du quai, et ne traverse pas les parapets, quel que soit le regard.
func test_camera_jamais_dans_la_tremie() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[0]
	var c: ControleurPieton = sc[1]
	var z := _nation()
	var st := StyleStation.de_zone(geo.ligne.id, z)
	var cam := CameraPieton.new()
	CameraPieton.premiere_personne = false
	var n := 0
	for t in AccesStation.tremies(z, st):
		var tr: Array = t
		for pk in [float(tr[0]) - 1.0, (float(tr[0]) + float(tr[1])) * 0.5, float(tr[1]) + 0.8]:
			for x in [-2.2, -1.6, 1.6, 2.2, 0.0]:
				var pkf: float = pk
				var xf: float = x
				if geo.bloque_par_mur(pkf, xf, ControleurPieton.RAYON) or str(geo.sol(pkf, xf)["type"]) != "quai":
					continue
				c.placer(pkf, xf)
				for k in 16:
					for tg in [0.0, 0.5, 0.9, 1.4, -0.6]:
						c.cap = -PI + TAU * float(k) / 16.0
						c.tangage = tg
						cam.recaler()
						var tf := cam.calculer(c, 0.0, 0.0)
						var o := geo.position_monde(c.pk, 0.0, 0.0)
						var dl := geo.vers_ligne(c.pk, tf.origin - o)
						var y := tf.origin.y - o.y
						if y < GeometriePieton.Y_QUAI + 0.15 and absf(dl.y) < 3.0:
							verifier(false, "pk %.1f x %.1f cap %d : caméra sous la dalle du quai (y %.2f, x %.2f)" % [pkf, xf, k, y, dl.y])
							cam.free()
							return
						if y < GeometriePieton.Y_QUAI + TremiesStation.H_PARAPET and geo.parapet_central(c.pk + dl.x, dl.y, 0.0):
							verifier(false, "pk %.1f x %.1f cap %d : caméra dans un parapet" % [pkf, xf, k])
							cam.free()
							return
						n += 1
	verifier(n > 300, "positions essayées (%d)" % n)
	cam.free()


## Sous la poutre-goulotte noire (3,5 m, presque à l'aplomb du bord) : la caméra reste
## dessous, loin derrière le personnage, qui n'est donc jamais caché par la poutre.
func test_camera_sous_la_poutre_de_nation() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[0]
	var c: ControleurPieton = sc[1]
	var z := _nation()
	var h := SectionStation.demi_quai_central(z, geo.ligne.entraxe)
	var cam := CameraPieton.new()
	CameraPieton.premiere_personne = false
	for sg in [-1.0, 1.0]:
		c.placer(_pk_libre(geo, z), float(sg) * (h - 0.8))
		for s in [-1.0, 1.0]:
			var v := Vector3.UP.cross(geo.ligne.droite(c.pk)) * float(s) # le long du quai
			c.cap = atan2(-v.x, -v.z)
			c.tangage = 0.0
			cam.recaler()
			var tf := cam.calculer(c, 0.0, 0.0)
			var y := tf.origin.y - geo.position_monde(c.pk, 0.0, 0.0).y
			verifier(y < DecorsStation.Y_POUTRE - 0.1, "caméra sous la poutre (%.2f m)" % y)
	cam.free()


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
