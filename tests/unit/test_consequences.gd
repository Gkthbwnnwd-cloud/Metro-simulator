extends "res://tests/test_case.gd"
## Conduite libre (core/consequences.gd) : jamais de freinage automatique, mais des fautes
## au bilan et de vrais accidents (collision, déraillement, heurtoir).

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _ligne_courbe() -> LineData:
	var l := Fab.ligne()
	l.courbes = [{"pk_debut": 600.0, "pk_fin": 700.0, "rayon_m": 70.0, "sens": "droite"}]
	return l


func test_deraillement_en_courbe() -> void:
	var s := Fab.session(_ligne_courbe())
	s.dyn.position = s.trajet.r_de(610.0)
	s.dyn.vitesse = 60.0 / 3.6
	s.consequences.avancer()
	verifier_egal(str(s.accident.get("code", "")), "deraillement", "courbe de 70 m à 60 km/h : déraillement")
	verifier(s.termine, "le trajet se termine")
	verifier_egal(s.dyn.vitesse, 0.0, "train immobilisé")
	verifier(str(Bilan.lignes(s)[0]["titre"]).begins_with("ACCIDENT"), "le bilan commence par l'accident")


func test_courbe_un_peu_trop_vite_sans_accident() -> void:
	var s := Fab.session(_ligne_courbe())
	s.dyn.position = s.trajet.r_de(610.0)
	s.dyn.vitesse = 35.0 / 3.6
	s.consequences.avancer()
	verifier(s.accident.is_empty(), "35 km/h dans une courbe de 70 m : pas d'accident")


func test_collision_et_heurt() -> void:
	var s := Fab.session()
	s.dyn.vitesse = 30.0 / 3.6
	s.consequences.contact_rame(0.0)
	verifier_egal(str(s.accident.get("code", "")), "collision", "30 km/h contre une rame arrêtée : collision")
	var s2 := Fab.session()
	s2.dyn.vitesse = 3.0 / 3.6
	s2.consequences.contact_rame(0.0)
	verifier(s2.accident.is_empty() and not s2.termine, "au pas : simple heurt")
	verifier(s2.erreurs.has("heurt"), "heurt compté dans le bilan")
	verifier_egal(s2.dyn.vitesse, 0.0, "le train est arrêté par la rame")


func test_heurtoir() -> void:
	var s := Fab.session()
	s.dyn.position = s.trajet.r_fin() + Consequences.LONGUEUR_ARRIERE_GARE + 1.0
	s.dyn.vitesse = 5.0
	s.consequences.avancer()
	verifier_egal(str(s.accident.get("code", "")), "heurtoir", "heurtoir de l'arrière-gare")


func test_accident_dans_le_resume() -> void:
	var s := Fab.session()
	var fins: Array = []
	s.trajet_termine.connect(func(r): fins.append(r))
	s.consequences.accident("collision", "Test.")
	verifier_egal(fins.size(), 1, "trajet terminé une fois")
	verifier_egal(str(fins[0]["accident"]["code"]), "collision", "accident transmis à l'écran de fin")
	s.consequences.accident("deraillement", "Deuxième.")
	verifier_egal(fins.size(), 1, "pas de second accident")
