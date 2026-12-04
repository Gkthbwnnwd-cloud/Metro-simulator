extends "res://tests/test_case.gd"
## Changement de cabine complet aux deux terminus de la ligne 6 (Denfert-Rochereau et
## Nation), le conducteur marchant lui-même le long de la rame (ControleurPieton) jusqu'à
## l'autre cabine : sortie possible (portes fermées, clé retirée), marche sur le quai,
## porte de la cabine arrière atteinte, trajet inverse installé, essais, départ.

const DT := 1.0 / 30.0

var trajets: Dictionary = {}
var m6: LineData


func _session_au_terminus(id: String) -> SessionConduite:
	trajets = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	m6 = LineData.charger("res://data/lines/M6.json")
	var t := Trajet.creer(id, trajets[id], m6, 75.4)
	var s := SessionConduite.new(t, TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json"))
	s.demarrer()
	var dernier := t.arrets.size() - 1
	s.arrets.indice = dernier
	s.dyn.position = t.arrets[dernier]["r_repere"]
	s.portes.etat = Portes.Etat.OUVERTES
	s.portes.cote = str(t.arrets[dernier]["cote"])
	s.arrets.embarquement = true
	return s


func _pas(s: SessionConduite, tm: Terminus, duree: float) -> void:
	for i in int(duree / DT):
		s.avancer(DT)
		tm.avancer(DT)


func _changement(id: String, inverse: String) -> void:
	var s := _session_au_terminus(id)
	var tm := Terminus.new(s, trajets)
	tm.mode = "changement_cabine"
	tm.marche_automatique = false
	var annonces: Array[String] = []
	s.message.connect(func(t: String, _p: int, _c: String) -> void: annonces.append(t))
	s.terminer()
	verifier(tm.actif(), "%s : terminus actif" % id)
	var garde := 0.0
	while tm.etape != "marche" and garde < 120.0:
		if tm.libelle() != "Patientez":
			tm.action()
		_pas(s, tm, 0.25)
		garde += 0.25
	verifier(annonces.any(func(t: String) -> bool: return "ne prend plus de voyageurs" in t), "annonce « Cette rame ne prend plus de voyageurs »")
	verifier_egal(tm.etape, "marche", "étape marche")
	verifier(not s.cabine_active, "ancienne cabine éteinte (clé retirée)")
	verifier_egal(ReglesPieton.raison_refus(s), "", "sortie de cabine possible : arrêt, portes fermées, frein serré")
	# Le conducteur descend et longe la rame à pied jusqu'à la cabine arrière.
	var geo := GeometriePieton.new(PlanLigne.new(s.trajet))
	geo.rame.regler(s.trajet.pk_de_r(s.dyn.position), s.trajet.sens, s.trajet.longueur_train, 0)
	var c := ControleurPieton.new(geo)
	var p := ReglesPieton.point_sortie(geo, false)
	verifier(not p.is_empty() and not bool(p["voie"]), "un quai à côté de la cabine")
	c.placer(float(p["pk"]), float(p["x"]), false, s.trajet.sens < 0)
	tm.commencer_marche_vers_autre_cabine()
	var t := 0.0
	var porte := ReglesPieton.porte_proche(c)
	while not (not bool(porte["avant"]) and float(porte["distance"]) <= ReglesPieton.DISTANCE_PORTE) and t < 120.0:
		c.marcher(1.0, 0.0, DT)
		_pas(s, tm, DT)
		porte = ReglesPieton.porte_proche(c)
		t += DT
	verifier(not bool(porte["avant"]) and float(porte["distance"]) <= ReglesPieton.DISTANCE_PORTE,
		"%s : porte de la cabine arrière atteinte à pied (%.0f s)" % [id, t])
	verifier_entre(t, 40.0, 90.0, "marche réaliste le long de 75 m de rame à 1,3 m/s")
	verifier_egal(c.lieu, "quai", "toujours sur le quai")
	verifier_egal(tm.etape, "marche", "le terminus attend l'arrivée du conducteur")
	tm.arrivee_autre_cabine()
	verifier_egal(s.trajet.id, inverse, "%s : trajet inverse installé" % id)
	garde = 0.0
	while tm.actif() and garde < 120.0:
		if tm.libelle() != "Patientez":
			tm.action()
		_pas(s, tm, 0.25)
		garde += 0.25
	verifier(not tm.actif(), "séquence finie (clé, essais portes, frein, radio, vigilance, départ)")
	verifier(s.cabine_active, "nouvelle cabine active")
	verifier_egal(s.trajet.sens, -int(trajets[id]["sens"]), "départ dans l'autre sens")


func test_changement_de_cabine_a_denfert_rochereau() -> void:
	_changement("nation_denfert_rochereau", "denfert_rochereau_nation")


func test_changement_de_cabine_a_nation() -> void:
	_changement("denfert_rochereau_nation", "nation_denfert_rochereau")
