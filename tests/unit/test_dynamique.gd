extends "res://tests/test_case.gd"
## Tests de la dynamique de la rame MP89CC.

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _rouler(dyn: TrainDynamics, duree: float, pente: float = 0.0) -> void:
	for i in int(duree * 60.0):
		dyn.avancer(1.0 / 60.0, pente)


func test_demarrage_realiste() -> void:
	var dyn := TrainDynamics.new(Fab.spec(), 300)
	dyn.consigne_traction = 1.0
	var t := 0.0
	while dyn.vitesse * 3.6 < 60.0 and t < 120.0:
		dyn.avancer(1.0 / 60.0, 0.0)
		t += 1.0 / 60.0
	# Un métro sur pneus atteint 60 km/h en une vingtaine de secondes.
	verifier_entre(t, 12.0, 30.0, "temps de 0 à 60 km/h")


func test_freinage_service() -> void:
	var dyn := TrainDynamics.new(Fab.spec(), 300)
	dyn.vitesse = 60.0 / 3.6
	dyn.consigne_frein = 1.0
	var depart := dyn.position
	_rouler(dyn, 40.0)
	verifier(dyn.est_arrete(), "le train doit être arrêté")
	verifier_entre(dyn.position - depart, 95.0, 150.0, "distance de freinage depuis 60 km/h")


func test_urgence_plus_courte_que_service() -> void:
	var a := TrainDynamics.new(Fab.spec(), 300)
	var b := TrainDynamics.new(Fab.spec(), 300)
	a.vitesse = 60.0 / 3.6
	b.vitesse = 60.0 / 3.6
	a.consigne_frein = 1.0
	b.declencher_urgence()
	_rouler(a, 40.0)
	_rouler(b, 40.0)
	verifier(b.position < a.position, "l'urgence freine plus court que le service")
	verifier(b.urgence, "l'urgence reste active jusqu'au réarmement")
	verifier(b.rearmer_urgence(), "réarmement possible à l'arrêt")


func test_pas_de_traction_portes_ouvertes() -> void:
	var dyn := TrainDynamics.new(Fab.spec(), 0)
	dyn.consigne_traction = 1.0
	dyn.traction_autorisee = false
	_rouler(dyn, 5.0)
	verifier_proche(dyn.vitesse, 0.0, 0.001, "aucun mouvement sans autorisation de traction")


func test_frein_de_maintien_en_pente() -> void:
	var dyn := TrainDynamics.new(Fab.spec(), 0)
	_rouler(dyn, 10.0, -40.0)
	verifier_proche(dyn.vitesse, 0.0, 0.001, "le train ne descend pas la pente tout seul à l'arrêt")


func test_pente_ralentit() -> void:
	var plat := TrainDynamics.new(Fab.spec(), 300)
	var cote := TrainDynamics.new(Fab.spec(), 300)
	for d in [plat, cote]:
		d.consigne_traction = 1.0
	_rouler(plat, 20.0, 0.0)
	_rouler(cote, 20.0, 40.0)
	verifier(cote.vitesse < plat.vitesse - 1.0, "une rampe de 40 ‰ ralentit le train")


func test_marche_sur_l_erre() -> void:
	var dyn := TrainDynamics.new(Fab.spec(), 300)
	dyn.vitesse = 50.0 / 3.6
	_rouler(dyn, 10.0)
	# Sur l'erre (neutre), le train ralentit doucement.
	verifier_entre(dyn.vitesse * 3.6, 40.0, 49.5, "vitesse après 10 s au neutre")
