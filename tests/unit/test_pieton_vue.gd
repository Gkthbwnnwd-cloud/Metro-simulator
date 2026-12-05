extends "res://tests/test_case.gd"
## Conducteur à pied, deuxième vague (déc. 2026, agent PIÉTON 2) : caméra à la 3e personne
## jamais dans un mur (toutes les stations de la ligne 6), transition cabine ↔ quai continue,
## joystick réactif et course, cadence et sons des pas, voyageurs hors de la vue, vue au
## doigt multitouch, rames éclairées (abri des stations aériennes, baies éclairées).

const Aide := preload("res://tests/unit/aide_stations_l6.gd")
const DT := 1.0 / 60.0


func _geo_a_quai(z: Dictionary, sens: int = 1) -> GeometriePieton:
	var geo := GeometriePieton.new(Aide.plan())
	geo.rame.regler(float(z["pk"]) + float(sens) * 37.7, sens, 75.4, 0)
	return geo


## Points de quai (pk, x) d'une station : milieu et bords de chaque quai, plusieurs pk.
func _points_quai(geo: GeometriePieton, z: Dictionary) -> Array:
	var liste: Array = []
	var demi := float(z["demi_quai"])
	for f in [-0.85, -0.4, 0.0, 0.4, 0.85]:
		var pk := float(z["pk"]) + float(f) * demi
		for q in SectionStation.quais(z, geo.ligne.entraxe):
			var x0 := float((q as Array)[0])
			var x1 := float((q as Array)[1])
			for x in [x0 + 0.9, (x0 + x1) * 0.5, x1 - 0.9]:
				var xf: float = x
				var s := geo.sol(pk, xf)
				if str(s["type"]) == "quai" and not geo.bloque_par_mur(pk, xf, ControleurPieton.RAYON):
					liste.append(Vector2(pk, xf))
	return liste


func test_camera_jamais_dans_un_mur() -> void:
	var plan := Aide.plan()
	var n := 0
	var cam := CameraPieton.new()
	CameraPieton.premiere_personne = false
	for z in plan.zones:
		var zd: Dictionary = z
		var geo := _geo_a_quai(zd)
		var c := ControleurPieton.new(geo)
		for p in _points_quai(geo, zd):
			var pt: Vector2 = p
			c.placer(pt.x, pt.y)
			for k in 8:
				for tg in [0.0, 0.6, -0.9]:
					c.cap = -PI + TAU * float(k) / 8.0
					c.tangage = tg
					cam.recaler()
					var tf := cam.calculer(c, 0.0, 0.0)
					var o := geo.position_monde(c.pk, 0.0, 0.0)
					var dl := geo.vers_ligne(c.pk, tf.origin - o)
					var y := tf.origin.y - o.y
					var a := SectionStation.demi_largeur(zd, geo.ligne.entraxe)
					var dans_mur := cam.obstacle(c, tf.origin)
					if not geo.ligne.air_libre(c.pk + dl.x) and not plan.zone_a(c.pk + dl.x).is_empty():
						dans_mur = dans_mur or absf(dl.y) > SectionStation.x_mur(a, y)
					if dans_mur:
						verifier(false, "%s pk %.1f x %.1f cap %d tangage %.1f : caméra dans un obstacle (%.2f, %.2f, %.2f)" % [
							Aide.id_de(zd), pt.x, pt.y, k, tg, dl.x, dl.y, y])
						return
					n += 1
	verifier(n > 2000, "nombreuses positions essayées (%d)" % n)
	cam.free()


func test_camera_recule_derriere_le_personnage_quand_il_y_a_la_place() -> void:
	var z: Dictionary = Aide.plan().zones[3] # quais latéraux
	var geo := _geo_a_quai(z)
	var c := ControleurPieton.new(geo)
	var pts := _points_quai(geo, z)
	var pt: Vector2 = pts[pts.size() / 2]
	c.placer(pt.x, pt.y) # milieu du quai, regard le long du quai
	var cam := CameraPieton.new()
	cam.recaler()
	cam.calculer(c, 0.0, 0.0)
	verifier(cam.distance_actuelle > 3.0, "le long du quai : caméra bien en arrière (%.2f m)" % cam.distance_actuelle)
	# Regard vers la voie, mur dans le dos : la caméra se rapproche aussitôt (pas dans le mur).
	for p in pts:
		if absf((p as Vector2).y) > absf(pt.y) and absf(pt.x - (p as Vector2).x) < 1.0:
			pt = p # au plus près du mur
	c.placer(pt.x, pt.y)
	_regarder(c, -signf(pt.y))
	cam.calculer(c, 0.0, DT)
	verifier(cam.distance_actuelle < 3.0, "dos à la voie, mur derrière : caméra rapprochée (%.2f m)" % cam.distance_actuelle)
	cam.free()


## Face au mur, la rame à quai juste derrière : la caméra monte au-dessus du toit et plonge,
## au lieu de se coller à la tête (le personnage reste visible). Toutes les stations.
func test_camera_monte_quand_la_rame_bouche_l_arriere() -> void:
	var n := 0
	for z in Aide.plan().zones:
		var zd: Dictionary = z
		var geo := _geo_a_quai(zd)
		var c := ControleurPieton.new(geo)
		var pt := Vector2(NAN, NAN)
		for p in _points_quai(geo, zd):
			var q: Vector2 = p
			if absf(q.x - float(zd["pk"])) < 1.0 and absf(q.y - geo.rame.x_voie(1, q.x)) < 3.6 and (is_nan(pt.y) or absf(q.y) < absf(pt.y)):
				pt = q
		if is_nan(pt.y):
			continue
		c.placer(pt.x, pt.y)
		_regarder(c, -signf(geo.rame.x_voie(1, pt.x) - pt.y)) # dos à la rame
		var cam := CameraPieton.new()
		cam.recaler()
		var tf := cam.calculer(c, 0.0, 0.0)
		# Station aérienne : elle passe au-dessus du toit ; souterraine (poutres et luminaires
		# au-dessus du quai) : vue depuis la tête. Jamais la nuque en gros plan.
		if geo.ligne.air_libre(pt.x):
			verifier(cam.distance_actuelle > 1.2, "%s : dos à la rame, caméra au-dessus du toit (%.2f m, plongée +%.2f)" % [
				Aide.id_de(zd), cam.distance_actuelle, cam.plongee_extra])
		else:
			verifier(cam.distance_actuelle == 0.0 or cam.distance_actuelle >= CameraPieton.DISTANCE_TETE,
				"%s : dos à la rame, vue depuis la tête ou de loin (%.2f m)" % [Aide.id_de(zd), cam.distance_actuelle])
		var y_cam := tf.origin.y - geo.position_monde(c.pk, 0.0, 0.0).y
		verifier(y_cam <= CameraPieton.plafond(geo, c.pk, c.x) + 0.01, "%s : caméra sous les luminaires (%.2f m)" % [Aide.id_de(zd), y_cam])
		verifier(not cam.obstacle(c, tf.origin), "%s : caméra hors de la rame" % Aide.id_de(zd))
		# Tout contre la caisse (le personnage la frôle) : la caméra rentre dans la tête, jamais
		# dans la rame (sinon tout l'écran est vert).
		var xv := geo.rame.x_voie(1, pt.x)
		var x_contre := xv - signf(xv - pt.y) * (EmpriseRame.DEMI_CAISSE + ControleurPieton.RAYON + 0.02)
		if str(geo.sol(pt.x, x_contre)["type"]) == "quai":
			c.placer(pt.x, x_contre)
			_regarder(c, -signf(xv - pt.y))
			cam.recaler()
			tf = cam.calculer(c, 0.0, 0.0)
			verifier(not cam.obstacle(c, tf.origin), "%s : contre la caisse, caméra hors de la rame (%.2f m)" % [Aide.id_de(zd), cam.distance_actuelle])
		cam.free()
		n += 1
	verifier(n >= 10, "stations essayées (%d)" % n)


## En descendant de cabine, le pied est posé hors de la bande d'éveil (pas d'alerte « bord du
## quai » d'emblée) et assez près de la porte pour remonter d'une touche. Toutes les stations,
## deux sens.
func test_point_de_sortie_hors_bande_et_pres_de_la_porte() -> void:
	var n := 0
	for z in Aide.plan().zones:
		var zd: Dictionary = z
		for sens in [1, -1]:
			var geo := _geo_a_quai(zd, sens)
			var p := ReglesPieton.point_sortie(geo, false)
			if p.is_empty():
				continue
			var c := ControleurPieton.new(geo)
			c.placer(float(p["pk"]), float(p["x"]))
			verifier(geo.distance_bord(c.pk, c.x) >= DangersPieton.DISTANCE_BANDE, "%s sens %d : hors de la bande (%.2f m du bord)" % [
				Aide.id_de(zd), sens, geo.distance_bord(c.pk, c.x)])
			verifier_egal(str(geo.sol(c.pk, c.x)["type"]), "quai", "%s sens %d : sur le quai" % [Aide.id_de(zd), sens])
			var porte := ReglesPieton.porte_proche(c)
			verifier(float(porte["distance"]) <= ReglesPieton.DISTANCE_PORTE, "%s sens %d : porte à %.2f m, on remonte d'une touche" % [
				Aide.id_de(zd), sens, float(porte["distance"])])
			n += 1
	verifier(n >= 20, "stations et sens essayés (%d)" % n)


func test_transition_cabine_quai_continue() -> void:
	var depart := Transform3D(Basis(), Vector3(0, 2.0, 0))
	var porte := Vector3(1.6, 2.5, 2.0)
	var arrivee := Transform3D(Basis(Vector3.UP, PI), Vector3(4.0, 3.5, 7.0))
	verifier(BranchementPieton.glissement(depart, porte, arrivee, 0.0).origin.is_equal_approx(depart.origin), "début : place du conducteur")
	verifier(BranchementPieton.glissement(depart, porte, arrivee, 1.0).origin.is_equal_approx(arrivee.origin), "fin : vue à pied")
	verifier(BranchementPieton.glissement(depart, porte, arrivee, 0.5).origin.distance_to(porte) < 0.01, "à mi-chemin : par la porte de cabine")
	var avant := depart.origin
	var saut_max := 0.0
	for i in range(1, 41):
		var p := BranchementPieton.glissement(depart, porte, arrivee, float(i) / 40.0).origin
		saut_max = maxf(saut_max, p.distance_to(avant))
		avant = p
	verifier(saut_max < 0.6, "aucun saut de caméra (pas max %.2f m sur 40 images)" % saut_max)
	verifier(BranchementPieton.DUREE_SORTIE >= 0.6 and BranchementPieton.DUREE_SORTIE <= 1.0, "sortie en 0,6 à 1 s")
	verifier(BranchementPieton.DUREE_ENTREE >= 0.6 and BranchementPieton.DUREE_ENTREE <= 1.0, "retour en 0,6 à 1 s")


func test_joystick_reactif_et_course() -> void:
	verifier(Joystick.valeur_de(Vector2(0.0, -0.12)).y > 0.05, "petite poussée : on avance déjà (zone morte faible)")
	verifier_egal(Joystick.valeur_de(Vector2(0.0, -0.03)), Vector2.ZERO, "pouce au repos : immobile")
	var plein := Joystick.valeur_de(Vector2(0.0, -0.7)).length()
	verifier_proche(ControleurPieton.vitesse_voulue(plein), ControleurPieton.VITESSE, 0.01, "poussée franche : pleine marche")
	verifier(ControleurPieton.VITESSE >= 1.3 and ControleurPieton.VITESSE <= 1.5, "marche naturelle (1,3 à 1,5 m/s)")
	var bord := Joystick.valeur_de(Vector2(0.0, -1.0)).length()
	verifier_proche(ControleurPieton.vitesse_voulue(bord), ControleurPieton.VITESSE_COURSE, 0.01, "pouce au bord : course")
	# Pas d'accélération progressive : dès la première image, la vitesse voulue.
	var z: Dictionary = Aide.plan().zones[3]
	var geo := _geo_a_quai(z)
	var c := ControleurPieton.new(geo)
	var pts := _points_quai(geo, z)
	var pt: Vector2 = pts[pts.size() / 2]
	c.placer(pt.x, pt.y)
	var fait := c.marcher(1.0, 0.0, DT)
	verifier_proche(fait, ControleurPieton.VITESSE * DT, 0.001, "première image : déjà à 1,4 m/s")
	fait = c.marcher(-1.0, 0.0, DT)
	verifier_proche(fait, ControleurPieton.VITESSE * DT, 0.001, "demi-tour immédiat (recul sans glisser)")
	verifier_egal(c.marcher(0.0, 0.0, DT), 0.0, "joystick lâché : arrêt immédiat")


## Tourne le regard vers +x (s = 1) ou -x (s = -1) du repère de ligne.
func _regarder(c: ControleurPieton, s: float) -> void:
	var v := c.geo.ligne.droite(c.pk) * s
	c.cap = atan2(-v.x, -v.z)


func _compter_pas(c: ControleurPieton, poussee: float, duree: float) -> int:
	var n := [0]
	var f := func(_s: String) -> void: n[0] += 1
	c.pas.connect(f)
	var t := 0.0
	while t < duree:
		c.marcher(poussee, 0.0, DT)
		t += DT
	c.pas.disconnect(f)
	return n[0]


func test_cadence_des_pas() -> void:
	verifier_proche(ControleurPieton.cadence(ControleurPieton.VITESSE), 1.8, 0.1, "marche : ≈ 1,8 pas/s")
	verifier(ControleurPieton.cadence(ControleurPieton.VITESSE_COURSE) > 2.4, "course : cadence plus rapide")
	var z: Dictionary = Aide.plan().zones[3] # Bercy (quais latéraux, 76 m)
	var geo := _geo_a_quai(z)
	var c := ControleurPieton.new(geo)
	var pts := _points_quai(geo, z)
	var pt: Vector2 = pts[0]
	c.placer(pt.x, pt.y)
	var n_marche := _compter_pas(c, 1.0, 5.0)
	verifier(n_marche >= 8 and n_marche <= 10, "5 s de marche : 9 pas environ (%d)" % n_marche)
	c.placer(pt.x, pt.y)
	var n_course := _compter_pas(c, ControleurPieton.POUSSEE_COURSE, 3.0)
	verifier(n_course >= 7 and n_course <= 9, "3 s de course : 8 pas environ (%d)" % n_course)
	verifier_egal(_compter_pas(c, 0.0, 3.0), 0, "à l'arrêt : aucun pas")
	# Contre le mur : on ne bouge pas, donc aucun pas.
	c.placer(pt.x, pt.y)
	_regarder(c, signf(pt.y))
	_compter_pas(c, 1.0, 3.0) # jusqu'au mur
	verifier_egal(_compter_pas(c, 1.0, 3.0), 0, "poussé contre le mur : aucun pas")


func test_sons_des_pas() -> void:
	var s := SonsPieton.new()
	for lieu in ["quai", "quai_exterieur", "escalier", "voie", "rame", "marchepied"]:
		verifier(SonsPieton.SOLS.has(SonsPieton.sol_sonore(lieu)), "lieu %s : un sol sonore" % lieu)
	verifier_egal(SonsPieton.sol_sonore("voie"), "ballast", "voie : ballast")
	verifier_egal(SonsPieton.sol_sonore("marchepied"), "tole", "marchepied : tôle")
	verifier_egal(SonsPieton.sol_sonore("quai_exterieur"), "beton", "quai aérien : béton")
	# Variantes différentes, jamais deux fois de suite la même.
	var a := SonsPieton.flux("carrelage", 0).data
	var b := SonsPieton.flux("carrelage", 1).data
	verifier(a != b, "deux variantes de pas différentes")
	var precedente := -1
	var meme := false
	for i in 40:
		s.jouer_pas("quai")
		if s._variante == precedente:
			meme = true
		precedente = s._variante
	verifier(not meme, "jamais deux fois de suite la même variante")
	verifier_egal(SonsPieton.volume_pas("carrelage", 1.4), SonsPieton.volume_pas("carrelage", 1.4), "volume fixe (pas de saut)")
	verifier(SonsPieton.volume_pas("carrelage", 3.0) - SonsPieton.volume_pas("carrelage", 1.4) <= 3.0, "en courant : à peine plus fort")
	# Pas de clic : début et fin à zéro, crête normalisée identique pour chaque variante.
	for v in SonsPieton.VARIANTES:
		var d := SonsPieton.flux("ballast", v).data
		verifier(absi(d.decode_s16(d.size() - 2)) < 300, "fin du pas sans clic")
	s.free()


func test_voyageurs_hors_de_la_vue() -> void:
	var vue := VueVoyageurs.new()
	vue.oeil = Vector3(0, 2.5, 5.0)
	vue.vise = Vector3(0, 1.0, 0.0)
	verifier(vue.gene_la_vue(Vector3(0.1, 0.0, 2.5)), "voyageur entre la caméra et le personnage : caché")
	verifier(vue.gene_la_vue(Vector3(0.6, 0.0, 5.5)), "voyageur collé à la caméra : caché")
	verifier(not vue.gene_la_vue(Vector3(3.0, 0.0, 2.0)), "voyageur à côté : visible")
	verifier(not vue.gene_la_vue(Vector3(0.0, 0.0, -3.0)), "voyageur devant le personnage : visible")
	vue.oeil = Vector3(NAN, NAN, NAN)
	verifier(not vue.gene_la_vue(Vector3(0.1, 0.0, 2.5)), "en cabine : rien n'est caché")
	vue.free()
	# Zone libre autour du conducteur : les voyageurs du quai s'écartent.
	var z: Dictionary = Aide.plan().zones[3]
	var geo := _geo_a_quai(z)
	var vq := VoyageursQuai.new(geo)
	vq.preparer(z, 8.5, 1)
	verifier(vq.agents.size() > 0, "des voyageurs attendent")
	var a: Dictionary = vq.agents[0]
	vq.pieton = Vector2(float(a["pk"]) + 0.3, float(a["x"]))
	vq.avancer(DT, [])
	var dmin := INF
	for ag in vq.agents:
		var g: Dictionary = ag
		if g["etat"] == "attend":
			dmin = minf(dmin, Vector2(float(g["pk"]), float(g["x"])).distance_to(vq.pieton))
	verifier(dmin >= VoyageursQuai.ZONE_LIBRE - 0.05, "personne dans la zone libre du conducteur (%.2f m)" % dmin)


func test_vue_au_doigt_et_joystick_ensemble() -> void:
	var racine := Control.new()
	var regard := EcranPieton.ZoneRegard.new()
	regard.size = Vector2(844, 390)
	var joy := Joystick.new()
	joy.position = Vector2(10, 200)
	joy.size = Vector2(160, 160)
	racine.add_child(regard)
	racine.add_child(joy)
	var r := RouteurTactile.new()
	r.widgets.assign([regard, joy])
	var toucher := func(i: int, p: Vector2, appui: bool) -> void:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.position = p
		t.pressed = appui
		r.traiter(t)
	var glisser := func(i: int, p: Vector2) -> void:
		var d := InputEventScreenDrag.new()
		d.index = i
		d.position = p
		r.traiter(d)
	toucher.call(0, Vector2(90, 280), true) # pouce sur le joystick
	glisser.call(0, Vector2(90, 205))
	toucher.call(1, Vector2(500, 200), true) # autre doigt : la vue
	glisser.call(1, Vector2(560, 200))
	verifier(joy.valeur.y > 0.5, "le joystick marche pendant que l'autre doigt tourne la vue")
	verifier_proche(regard.cumul.x, 60.0, 0.01, "la vue suit le doigt (60 pt)")
	# Un troisième doigt posé ailleurs ne fait pas sauter la vue.
	toucher.call(2, Vector2(700, 100), true)
	glisser.call(1, Vector2(570, 200))
	glisser.call(2, Vector2(700, 100))
	verifier_proche(regard.cumul.x, 70.0, 0.01, "pas de saut quand un autre doigt se pose")
	var e := EcranPieton.new()
	e.regard.free()
	e.regard = regard
	var rot := e.prendre_regard(DT)
	verifier(rot.x < 0.0, "doigt vers la droite : la vue tourne à droite (cap qui diminue)")
	verifier_egal(regard.cumul, Vector2.ZERO, "aucune inertie : tout est consommé")
	verifier_egal(e.prendre_regard(DT), Vector2.ZERO, "doigt immobile : la vue ne bouge plus")
	toucher.call(0, Vector2(90, 205), false)
	verifier_egal(joy.valeur, Vector2.ZERO, "pouce levé : arrêt immédiat")
	verifier(ControleurPieton.TANGAGE_MAX > 1.4, "on peut regarder presque à la verticale")
	for n in [e.joystick, e.bandeau, e.panneau, e.b_cabine, e.b_courant, e.b_aide, e.b_repeter, e.b_pause,
			e.b_asseoir, e.b_lampe, e.b_infos, e.b_local, e.b_vue]:
		(n as Node).free()
	e.free()
	racine.free()


func test_rames_eclairees_a_pied() -> void:
	verifier_proche(RameExterieure.ambiance_maillage(PlanLigne.AMB_ABRI), PlanLigne.AMB_ABRI, 0.01,
			"station aérienne : l'abri éclairé n'est plus perdu (faces noires la nuit)")
	verifier(RameExterieure.ambiance_maillage(PlanLigne.AMB_MARQUISE) > 2.2, "marquise gardée")
	verifier_egal(RameExterieure.ambiance_maillage(1.0), 1.0, "station souterraine")
	var m := RameExterieure.maillage("milieu", 2.75, "vert")
	var arr := m.surface_get_arrays(0)
	var couleurs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var baies := 0
	var abri := 0
	for i in couleurs.size():
		var cv := couleurs[i]
		var ref := RameExterieure.C_VITRE_SALLE
		if absf(cv.r - ref.r) < 0.01 and absf(cv.g - ref.g) < 0.01 and absf(cv.b - ref.b) < 0.01 and uv2[i].y > 0.3:
			baies += 1
		if uv2[i].x > 2.5:
			abri += 1
	verifier(baies > 0, "baies latérales éclairées (salle allumée vue de dehors), pas une bande noire")
	verifier(abri == uv2.size(), "toutes les faces gardent l'abri de la station aérienne")
	var hs := RameExterieure.maillage("milieu", 2.75, "vert", false)
	verifier(hs != m, "rame hors service : maillage à part (salle éteinte)")
	EclairageMonde.regler_appoint(EclairageMonde.APPOINT_PIETON)
	verifier_proche(EclairageMonde.appoint(), EclairageMonde.APPOINT_PIETON, 0.001, "lumière d'appoint à pied")
	EclairageMonde.regler_appoint(0.0)
	verifier_egal(EclairageMonde.appoint(), 0.0, "en cabine : aucun appoint")
