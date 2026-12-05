extends "res://tests/test_case.gd"
## Nation (ligne 6) et repères d'arrêt de toutes les stations :
## - panneau « ARRÊT » hors gabarit, jamais sur la voie, poteau derrière le panneau ;
## - quai central de Nation : largeur OSM, trémies et escalier montant de bout de quai
##   aux positions du style (photos), dans l'emprise du quai OSM ;
## - panneaux à pictogrammes (correspondances lignes 1, 2, 9 et RER A) ;
## - bout de ligne en boucle : pas de heurtoir ni de mur de fond à Nation.

const Aide := preload("res://tests/unit/aide_stations_l6.gd")
const GABARIT := 1.6 # m : demi-largeur de la rame (1,22) + marge, depuis l'axe de la voie


func _zone(plan: PlanLigne, id: String) -> Dictionary:
	for z in plan.zones:
		if Aide.id_de(z) == id:
			return z
	return {}


func test_reperes_arret_hors_gabarit() -> void:
	var plan := Aide.plan()
	var racine := Node3D.new()
	var ctx := ContexteMorceau.new(racine, Vector3.ZERO, EclairageMonde.materiau())
	var n := 0
	for z in plan.zones:
		var zd: Dictionary = z
		StyleStation.de_zone(plan.ligne.id, zd)
		for s in [1.0, -1.0]:
			var sens: float = s
			var pk := PlanLigne.pk_repere(zd, sens) + sens * SectionStation.AVANCE_REPERE
			var b := Balayage.new(ctx, plan, pk - 1.0, pk + 1.0, 0.0)
			var p := SectionStation.pose_repere(b, zd, sens, pk)
			var id := Aide.id_de(zd)
			var bord := absf(float(p["x"]) - float(p["x_voie"])) - Signaletique.DEMI_REPERE.x
			verifier(bord >= GABARIT, "%s sens %d : panneau ARRÊT hors gabarit (%.2f m de l'axe)" % [id, int(sens), bord])
			var tf := b.repere(pk)
			var c: Vector3 = p["centre"]
			var h := c.y - tf.origin.y
			if str(p["support"]) == "poteau":
				verifier(h - Signaletique.DEMI_REPERE.y > SectionStation.Y_QUAI + 1.0, "%s : panneau au-dessus des têtes" % id)
				var pied: Vector3 = p["pied"]
				verifier_proche(pied.y - tf.origin.y, SectionStation.Y_QUAI, 0.01, "%s : poteau posé sur le quai, pas sur la voie" % id)
			else:
				var a := SectionStation.demi_largeur(zd, plan.ligne.entraxe)
				var x_haut := SectionStation.x_mur(a, h + Signaletique.DEMI_REPERE.y)
				verifier(absf(float(p["x"])) < x_haut, "%s : panneau devant le piédroit (ne le traverse pas)" % id)
			n += 1
	verifier(n >= 26, "repères des deux sens de toutes les stations (%d)" % n)
	racine.free()


func test_panneau_arret_non_traverse_par_son_poteau() -> void:
	var m := MaillageMonde.new()
	var racine := Node3D.new()
	var face := Vector3(0, 0, 1)
	Signaletique.repere_arret(racine, m, Vector3(0, 2.45, 0), face, 1.0, "poteau", Vector3(0, 0.95, 0))
	var avant_panneau := 0
	for v in m.sommets:
		if v.z > 0.01 and v.y < 2.45 + Signaletique.DEMI_REPERE.y and absf(v.x) < 0.05:
			avant_panneau += 1
	# Seuls le blanc, la barre noire et rien d'autre sont devant le plan du panneau (z > 0).
	for v in m.sommets:
		verifier(v.z <= 0.011, "aucun sommet du poteau devant le panneau (z = %.3f)" % v.z)
		if v.z > 0.011:
			break
	verifier(avant_panneau == 0, "le poteau passe derrière le panneau")
	racine.free()


func test_quai_central_de_nation() -> void:
	var plan := Aide.plan()
	var z := _zone(plan, "nation")
	verifier(not z.is_empty() and bool(z["central"]), "Nation : quai central")
	var st := StyleStation.de_zone("M6", z)
	verifier_proche(float(st["largeur_quai_central"]), 6.5, 0.01, "largeur du polygone OSM 616555532")
	# Quai OSM : PK 45,9 → 122,3 (M6.json, configuration.quais).
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	verifier(pk0 - demi < 46.5 and pk0 + demi > 121.5, "quai de Nation à l'emprise OSM")
	var tr := AccesStation.tremies(z, st)
	verifier_egal(tr.size(), 2, "deux trémies descendantes (photos nation_01, nation_02, nation_04)")
	for t in tr:
		var ta: Array = t
		verifier(float(ta[0]) > pk0 - demi + 3.0 and float(ta[1]) < pk0 + demi - 3.0, "trémie dans le quai")
	var eb := AccesStation.escaliers_bout(z, st)
	verifier_egal(eb.size(), 1, "un escalier montant au bout du quai (photo nation_01)")
	if eb.size() == 1:
		var e: Array = eb[0]
		verifier_proche(float(e[1]), pk0 + demi, 0.01, "escalier montant au bout est (vers Picpus, OSM)")
		for t in tr:
			verifier(float((t as Array)[1]) < float(e[0]), "escalier de bout sans chevaucher une trémie")
	verifier(AccesStation.dans_tremie(z, st, pk0 + demi - 1.0, 0.0), "rien ne se pose sur l'escalier de bout")


func test_pictos_et_bout_en_boucle() -> void:
	var plan := Aide.plan()
	var z := _zone(plan, "nation")
	var mat := EclairageMonde.materiau()
	var textes := {}
	var heurtoirs := 0
	for k in Aide.morceaux(z) + [0]:
		var n := ConstructeurMorceau.construire(plan, k, mat)
		for l in n.find_children("*", "Label3D", true, false):
			textes[(l as Label3D).text] = true
		var t := Aide.tableaux(n)
		if not t.is_empty():
			for c in (t[Mesh.ARRAY_COLOR] as PackedColorArray):
				if c.is_equal_approx(Raccords.C_ROUGE):
					heurtoirs += 1
		n.free()
	for code in ["1", "2", "9", "RER", "A", "M", "Sortie", "ARRÊT"]:
		verifier(textes.has(code), "Nation : « %s » affiché" % code)
	verifier_egal(heurtoirs, 0, "Nation : pas de heurtoir (les voies continuent dans la boucle)")
