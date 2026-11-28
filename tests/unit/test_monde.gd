extends "res://tests/test_case.gd"
## Tests du monde 3D sans affichage : morceaux, zones, chargement borné, caméra.

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _monde() -> Monde:
	var m := Monde.new()
	m.construire(Fab.trajet())
	return m


func test_morceau_non_vide() -> void:
	var plan := PlanLigne.new(Fab.trajet())
	var mat := EclairageMonde.materiau()
	# 16 : tunnel (PK 800-850) ; 10 : station latérale Alpha ; 24 : station centrale Bravo.
	for k in [16, 10, 24]:
		var n := ConstructeurMorceau.construire(plan, k, mat)
		var mi := n.get_node("Maillage") as MeshInstance3D
		verifier(mi != null, "le morceau %d a un MeshInstance3D" % k)
		if mi != null:
			var mesh := mi.mesh as ArrayMesh
			verifier(mesh != null and mesh.get_surface_count() == 1, "le morceau %d a une surface" % k)
		var sommets: int = n.get_meta("sommets", 0)
		verifier(sommets > 300, "le morceau %d a des sommets (%d)" % [k, sommets])
		verifier(sommets < 20000, "le morceau %d reste léger (%d)" % [k, sommets])
		n.free()


func test_station_a_des_textes() -> void:
	var plan := PlanLigne.new(Fab.trajet())
	# Bravo (PK 1200, quai 1155-1245) : noms de station et repères d'arrêt.
	var labels := 0
	var stop := 0
	for k in [23, 24]:
		var n := ConstructeurMorceau.construire(plan, k, EclairageMonde.materiau())
		for e in n.get_children():
			var l := e as Label3D
			if l != null:
				labels += 1
				if l.text == "STOP":
					stop += 1
		n.free()
	verifier(labels >= 4, "noms de station sur les murs (%d textes)" % labels)
	verifier_egal(stop, 2, "un repère d'arrêt par sens")


func test_zone() -> void:
	var m := _monde()
	var t := m.trajet
	verifier_egal(m.zone(t.r_de(1200.0)), "station", "milieu du quai de Bravo")
	verifier_egal(m.zone(t.r_de(1900.0)), "station", "milieu du quai de Charlie")
	verifier_egal(m.zone(t.r_de(850.0)), "tunnel", "entre Alpha et Bravo")
	verifier_egal(m.zone(t.r_de(1550.0)), "tunnel", "entre Bravo et Charlie")
	m.free()


func test_chargement_borne() -> void:
	var m := _monde()
	var plus_grand := 0
	var r := 0.0
	while r <= 2000.0:
		m.mettre_a_jour(r, 1.0 / 60.0, {"vitesse_ms": 11.0})
		plus_grand = maxi(plus_grand, m.nombre_morceaux())
		r += 5.0
	var borne := int(2.0 * (Monde.DISTANCE_NORMALE + 50.0) / 50.0) + 2
	verifier(plus_grand <= borne, "morceaux chargés bornés (%d ≤ %d)" % [plus_grand, borne])
	verifier(m.nombre_morceaux() > 0, "des morceaux restent chargés en fin de plage")
	m.free()


func test_economie_batterie() -> void:
	var m := _monde()
	m.regler({"economie_batterie": true})
	verifier_proche(m.distance_chargement(), Monde.DISTANCE_ECO, 0.01, "distance réduite")
	for i in 60:
		m.mettre_a_jour(300.0 + i * 5.0, 1.0 / 60.0, {})
	var borne := int(2.0 * (Monde.DISTANCE_ECO + 50.0) / 50.0) + 2
	verifier(m.nombre_morceaux() <= borne, "moins de morceaux en économie (%d)" % m.nombre_morceaux())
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
		verifier_proche(h.y, CameraCabine.HAUTEUR, 0.1, "caméra à 1,9 m au-dessus du rail")
		verifier(Vector2(h.x, h.z).length() < 2.0, "caméra à moins de 2 m de la tête à l'horizontale")
		# La caméra regarde vers l'avant du trajet.
		var avant := -t.transform(rf).basis.z
		verifier(-cam.transform.basis.z.dot(avant) > 0.95, "caméra tournée vers l'avant")
	m.free()
