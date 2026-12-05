extends "res://tests/test_case.gd"
## Essai « fumée » rapide (sans monde 3D) : un conducteur automatique fait Nation →
## Denfert-Rochereau, le changement de cabine au terminus, puis Denfert-Rochereau → Nation,
## avec l'exploitation, la radio du PCC et les perturbations (mode « hasard » et
## « interruption » : terminus partiel et demi-tour à l'arrêt). Vérifie que tout se termine,
## que la session et le terminus restent cohérents et que le nombre d'objets reste stable.
## L'essai du jeu entier (scène principale, monde, son) : tests/fumee/trajet_complet.gd.

const DT := 0.1

var ligne: LineData
var trajets: Dictionary
var spec: TrainSpec


func _init() -> void:
	ligne = LineData.charger("res://data/lines/M6.json")
	trajets = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	spec = TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json")


func _cran(s: SessionConduite, v: int) -> void:
	var i := CommandesExternes.index_pour(v)
	if s.manip.index != i:
		s.manip.placer(i)


## Un pas du conducteur automatique. Renvoie le nombre d'arrêts faits (portes ouvertes).
func _conduire(s: SessionConduite, etat: Dictionary) -> void:
	var p := s.portes
	var a := s.arrets
	if s.radio != null and not (s.radio.get("attente") as Dictionary).is_empty():
		s.radio_bien_recu()
	if not s.erreur_en_cours.is_empty():
		s.acquitter_erreur()
	if a.embarquement and p.ouvertes():
		etat["quai"] = float(etat.get("quai", 0.0)) + DT
		if float(etat["quai"]) > 2.0: # fermeture quand on veut, sans attendre les voyageurs
			s.commande_portes()
		return
	etat["quai"] = 0.0
	if not p.fermees():
		return
	var d := a.distance_repere()
	var signal_d := s.arret_impose_r - s.dyn.position - 8.0
	if signal_d < d:
		d = signal_d
	var v := s.dyn.vitesse
	if d == INF:
		_cran(s, -4)
		return
	if absf(d) < 1.0 and v < 0.3:
		_cran(s, -4)
		if s.dyn.est_arrete() and d == a.distance_repere():
			s.commande_portes()
			etat["arrets"] = int(etat.get("arrets", 0)) + 1
		return
	var lim := s.limite_kmh() / 3.6 - 1.5
	var freinage := v * v / (2.0 * 0.7) + v * 0.3 + 0.5
	if d <= freinage:
		_cran(s, -3 if d > 3.0 else -2)
		if v < 0.6 and d > 0.4:
			_cran(s, 1)
	elif v < minf(lim, sqrt(maxf(d, 0.0)) * 1.2 + 1.0):
		_cran(s, 4 if v < lim - 3.0 else 1)
	else:
		_cran(s, 0)


## Fait un aller-retour ; renvoie l'état final.
func _aller_retour(mode_perturbation: String, graine: int) -> Dictionary:
	var t := Trajet.creer("nation_denfert_rochereau", trajets["nation_denfert_rochereau"], ligne, spec.longueur_m)
	var s := SessionConduite.new(t, spec)
	var radio := RadioPcc.new(s)
	radio.rng.seed = graine
	var e := Exploitation.new(s, radio)
	e.rng.seed = graine
	var pert := Perturbations.new(s, radio)
	pert.rng.seed = graine
	pert.trajets = trajets
	pert.exploitation = e
	pert.regler_mode(mode_perturbation)
	e.perturbations = pert
	s.radio = radio
	s.exploitation = e
	s.evenement.connect(radio.sur_evenement)
	var tm := Terminus.new(s, trajets)
	var etat := {"demi_tours": 0, "arrets": 0, "terminus_attente": 0.0}
	var finis: Array = []
	s.trajet_termine.connect(func(r: Dictionary) -> void: finis.append(r))
	s.demarrer()
	var objets_retour := -1
	var temps := 0.0
	while temps < 7200.0 and finis.is_empty():
		temps += DT
		s.avancer(DT)
		if not s.bloquee(): # comme game/branchement_exploitation.gd
			e.avancer(DT)
			radio.avancer(DT)
		tm.avancer(DT)
		if tm.actif():
			_cran(s, 0)
			etat["terminus_attente"] = float(etat["terminus_attente"]) + DT
			if tm.attente <= 0.0 and float(etat["terminus_attente"]) > 0.5:
				etat["terminus_attente"] = 0.0
				if int(etat["demi_tours"]) >= 1 and tm.etape == "proposition":
					tm.terminer()
				else:
					if tm.etape == "depart":
						etat["demi_tours"] = int(etat["demi_tours"]) + 1
						objets_retour = int(Performance.get_monitor(Performance.OBJECT_COUNT))
					tm.action()
			continue
		_conduire(s, etat)
	etat["fini"] = not finis.is_empty()
	etat["temps"] = temps
	etat["trajet"] = s.trajet.id
	etat["objets_retour"] = objets_retour
	etat["objets_fin"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	etat["resume"] = finis[0] if not finis.is_empty() else {}
	etat["journal"] = pert.journal
	return etat


func test_aller_retour_avec_changement_de_cabine() -> void:
	var j: Object = load("res://tests/journal_erreurs.gd").installer()
	var r := _aller_retour("hasard", 3)
	j.call("retirer")
	verifier((j.get("erreurs") as Array).is_empty(), "aucune erreur de script : %s" % str((j.get("erreurs") as Array).slice(0, 3)))
	verifier(bool(r["fini"]), "aller-retour terminé (%.0f s de jeu, trajet %s)" % [float(r["temps"]), str(r["trajet"])])
	verifier_egal(int(r["demi_tours"]), 1, "un changement de cabine fait")
	verifier(int(r["arrets"]) >= 20, "arrêts aux stations des deux sens (%d)" % int(r["arrets"]))
	verifier(abs(int(r["objets_fin"]) - int(r["objets_retour"])) < 400, "objets stables pendant le retour (%d → %d)" % [int(r["objets_retour"]), int(r["objets_fin"])])
	var bilan := JSON.stringify((r["resume"] as Dictionary).get("bilan", []))
	verifier(not "malvoyante" in bilan and not "trop tôt" in bilan, "aucune faute liée aux voyageurs au bilan")


## Interruption : terminus partiel en cours de ligne, voyageurs descendus, demi-tour à l'arrêt.
func test_demi_tour_terminus_partiel() -> void:
	var j: Object = load("res://tests/journal_erreurs.gd").installer()
	var r := _aller_retour("interruption", 5)
	j.call("retirer")
	# Avant la correction : « Out of bounds get index '11' » à chaque pas (core/exploitation.gd).
	verifier((j.get("erreurs") as Array).is_empty(), "aucune erreur de script : %s" % str((j.get("erreurs") as Array).slice(0, 3)))
	verifier(bool(r["fini"]), "trajet terminé après le demi-tour (%.0f s, %s)" % [float(r["temps"]), str(r["trajet"])])
	verifier_egal(int(r["demi_tours"]), 1, "demi-tour fait au terminus partiel")
	verifier(str(r["journal"]).contains("interruption"), "interruption déclenchée : %s" % str(r["journal"]))
