extends "res://tests/test_case.gd"
## Tests du monde 3D sans affichage : morceaux, matériaux, signaux, zones,
## chargement borné, caméra.
## Ligne de test : Alpha (PK 500, latéral, quai 455-545), Bravo (PK 1200, central,
## quai 1155-1245), Charlie (PK 1900, latéral).

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _monde() -> Monde:
	var m := Monde.new()
	m.construire(Fab.trajet())
	return m


func _morceau(k: int) -> Node3D:
	return ConstructeurMorceau.construire(PlanLigne.new(Fab.trajet()), k, EclairageMonde.materiau())


func test_morceau_non_vide() -> void:
	# 16 : tunnel (PK 800-850) ; 10 : station latérale Alpha ; 24 : station centrale Bravo.
	for k in [16, 10, 24]:
		var n := _morceau(k)
		var mi := n.get_node("Maillage") as MeshInstance3D
		verifier(mi != null, "le morceau %d a un MeshInstance3D" % k)
		if mi != null:
			var mesh := mi.mesh as ArrayMesh
			verifier(mesh != null and mesh.get_surface_count() == 1, "le morceau %d a une surface" % k)
		var sommets: int = n.get_meta("sommets", 0)
		verifier(sommets > 300, "le morceau %d a des sommets (%d)" % [k, sommets])
		verifier(sommets < 9000, "le morceau %d reste léger (%d)" % [k, sommets])
		n.free()


func test_tunnel_leger_et_sans_carrelage() -> void:
	var n := _morceau(16)
	var sommets: int = n.get_meta("sommets", 0)
	verifier(sommets < 6000, "morceau de tunnel < 6 000 sommets (%d)" % sommets)
	verifier_egal(int(n.get_meta("carrelage", -1)), 0, "aucun sommet CARRELAGE dans le tunnel")
	n.free()


func test_station_carrelee() -> void:
	var n := _morceau(10)
	verifier(int(n.get_meta("carrelage", 0)) > 0, "la station a du carrelage")
	verifier(int(n.get_meta("voyageurs", 0)) > 0, "des voyageurs sur les quais")
	n.free()


func test_signaux_de_sortie() -> void:
	var plan := PlanLigne.new(Fab.trajet())
	verifier_egal(plan.signaux.size(), 6, "un signal par station et par sens")
	# Alpha : sens 1 au PK 545 + 14 = 559 (morceau 11), sens 2 au PK 441 (morceau 8).
	for k in [11, 8]:
		var n := ConstructeurMorceau.construire(plan, k, EclairageMonde.materiau())
		verifier_egal(int(n.get_meta("signaux", 0)), 1, "un signal dans le morceau %d" % k)
		verifier(n.get_node_or_null("Halos") != null, "halo du feu vert (morceau %d)" % k)
		var formes := n.get_node_or_null("Formes") as Node3D
		verifier(formes != null and formes.get_child_count() > 0, "forme et mot du signal (morceau %d)" % k)
		n.free()


func test_formes_masquables() -> void:
	var m := _monde()
	m.regler({"formes_signaux": false})
	for i in 40:
		m.mettre_a_jour(float(i) * 2.0, 1.0 / 60.0, {})
	var visibles := 0
	for n in m.get_node("Morceaux").get_children():
		var f := (n as Node).get_node_or_null("Formes") as Node3D
		if f != null and f.visible:
			visibles += 1
	verifier_egal(visibles, 0, "formes masquées quand formes_signaux = faux")
	m.free()


func test_station_a_des_textes() -> void:
	var plan := PlanLigne.new(Fab.trajet())
	# Bravo : noms de station ; panneaux de visée à 7 m devant les points d'arrêt
	# (1243,5 + 7 → morceau 25 ; 1156,5 − 7 → morceau 22).
	var labels := 0
	var arret := 0
	for k in [22, 23, 24, 25]:
		var n := ConstructeurMorceau.construire(plan, k, EclairageMonde.materiau())
		for e in n.get_children():
			var l := e as Label3D
			if l != null:
				labels += 1
				if l.text == "ARRÊT":
					arret += 1
		n.free()
	verifier(labels >= 4, "noms de station sur les murs (%d textes)" % labels)
	verifier_egal(arret, 2, "un repère d'arrêt par sens")


func test_zone() -> void:
	var m := _monde()
	var t := m.trajet
	verifier_egal(m.zone(t.r_de(1200.0)), "station", "milieu du quai de Bravo")
	verifier_egal(m.zone(t.r_de(1900.0)), "station", "milieu du quai de Charlie")
	verifier_egal(m.zone(t.r_de(850.0)), "tunnel", "entre Alpha et Bravo")
	verifier_egal(m.zone(t.r_de(1550.0)), "tunnel", "entre Bravo et Charlie")
	m.free()


func test_ambiance() -> void:
	var plan := PlanLigne.new(Fab.trajet())
	verifier_proche(plan.ambiance(500.0), 1.0, 0.001, "station éclairée")
	verifier_proche(plan.ambiance(800.0), 0.0, 0.001, "tunnel noir loin des stations")
	var abords := plan.ambiance(565.0) # 10 m après la fin de la zone d'Alpha
	verifier(abords > 0.05 and abords < 1.0, "rampe de lumière aux abords (%.2f)" % abords)


func test_chargement_borne() -> void:
	var m := _monde()
	var plus_grand := 0
	var r := 0.0
	while r <= 1600.0: # reste dans la plage construite du trajet de test
		m.mettre_a_jour(r, 1.0 / 60.0, {"vitesse_ms": 11.0})
		plus_grand = maxi(plus_grand, m.nombre_morceaux())
		r += 5.0
	var borne := int(2.0 * (Monde.DISTANCE_NORMALE + 50.0) / 50.0) + 2
	verifier(plus_grand <= borne, "morceaux chargés bornés (%d ≤ %d)" % [plus_grand, borne])
	verifier(m.nombre_morceaux() > 0, "des morceaux restent chargés en fin de plage")
	m.free()


func test_definir_distance() -> void:
	var m := _monde()
	m.definir_distance(200.0)
	verifier_proche(m.distance_chargement(), 200.0, 0.01, "distance réglée")
	for i in 80:
		m.mettre_a_jour(300.0 + i * 5.0, 1.0 / 60.0, {})
	var borne := int(2.0 * (200.0 + 50.0) / 50.0) + 2
	verifier(m.nombre_morceaux() <= borne, "moins de morceaux à 200 m (%d ≤ %d)" % [m.nombre_morceaux(), borne])
	m.definir_distance(5000.0)
	verifier_proche(m.distance_chargement(), Monde.DISTANCE_MAX, 0.01, "distance bornée")
	m.free()


func test_lampes() -> void:
	var m := _monde()
	var pos := m.positions_lampes()
	verifier(pos.size() > 20, "lampes de tunnel tous les 25 m (%d)" % pos.size())
	m.free()


func test_camera_pres_de_la_tete() -> void:
	var m := _monde()
	var t := m.trajet
	for r in [0.0, 300.0, 650.0]:
		var rf: float = r
		m.mettre_a_jour(rf, 1.0 / 60.0, {"vitesse_ms": 15.0})
		var cam := m.camera_cabine()
		var tete := t.transform(rf).origin
		var d := cam.position.distance_to(tete + Vector3.UP * CameraCabine.HAUTEUR)
		verifier(d < 2.0, "caméra à moins de 2 m de la tête à r = %.0f (%.2f m)" % [rf, d])
		var h := cam.position - tete
		verifier_proche(h.y, CameraCabine.HAUTEUR, 0.1, "caméra à hauteur des yeux du conducteur")
		verifier(Vector2(h.x, h.z).length() < 2.0, "caméra à moins de 2 m de la tête à l'horizontale")
		var avant := -t.transform(rf).basis.z
		verifier(-cam.transform.basis.z.dot(avant) > 0.95, "caméra tournée vers l'avant")
	m.free()
