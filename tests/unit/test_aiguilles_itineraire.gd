extends "res://tests/test_case.gd"
## Passage réel sur la voie déviée (agent AIGUILLES, 05/12/2026) : aiguille prise en pointe
## déviée → la rame suit la voie déviée (bretelle : autre voie ; aiguille simple : voie de
## service) ; en talon mal placée → talonnage ; départ à contre-voie après le changement de
## cabine à Place d'Italie, bretelle A6 déviée, retour sur la voie 2 ; événements de son.

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _m6() -> LineData:
	return LineData.charger("res://data/lines/M6.json")


func _trajets() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))


## Itinéraire pur : facteur de voie et écart sur une bretelle et sur une aiguille simple.
func test_bretelle_deviee_change_de_voie() -> void:
	var a := Aiguilles.creer([{"pk": 1000.0, "type": "bretelle", "pk_voie1": 1010.0, "pk_voie2": 990.0}])
	var it := ItineraireVoie.creer(-1, 3.3, 1) # sens -1 à contre-voie, sur la voie 1
	verifier(it.contre_voie(1050.0), "départ à contre-voie")
	verifier_egal(it.voie_a(1050.0), 1, "sur la voie 1")
	a.forcer("A1", "deviee")
	var evts := it.passage(a, 1020.0, 1005.0)
	verifier(evts.size() >= 1 and bool(evts[0]["deviee"]) and str(evts[0]["element"]) == "pointe", "pointe prise en position déviée")
	verifier_proche(it.facteur(1000.0), 0.0, 0.01, "au milieu de la diagonale, entre les deux voies")
	verifier_egal(it.voie_a(980.0), 2, "après la bretelle : voie 2")
	verifier(not it.contre_voie(980.0), "plus à contre-voie")
	var suite := it.passage(a, 1005.0, 980.0)
	verifier(suite.any(func(e): return str(e["element"]) == "coeur" and bool(e["deviee"])), "choc du cœur sur la voie déviée")
	verifier(not suite.any(func(e): return bool(e["talonnee"])), "aucun talonnage en suivant la diagonale")
	# Lateral : décalage tel que la rame est à x = -1,65 (voie 2) après la bretelle.
	var x := (3.3 * 0.5 + it.decalage(980.0, 0.0)) * -1.0
	verifier_proche(x, -1.65, 0.01, "axe de la voie 2")
	var x0 := (3.3 * 0.5 + it.decalage(1050.0, 0.0)) * -1.0
	verifier_proche(x0, 1.65, 0.01, "avant : axe de la voie 1 (contre-voie)")


func test_bretelle_normale_reste_sur_la_voie() -> void:
	var a := Aiguilles.creer([{"pk": 1000.0, "type": "bretelle", "pk_voie1": 1010.0, "pk_voie2": 990.0}])
	var it := ItineraireVoie.creer(-1, 3.3, 1)
	var evts := it.passage(a, 1020.0, 980.0)
	verifier(not evts.is_empty(), "passage entendu (pointe, cœur)")
	verifier(not evts.any(func(e): return bool(e["deviee"])), "position normale : la rame reste sur sa voie")
	verifier(it.contre_voie(970.0), "toujours à contre-voie")


func test_aiguille_simple_deviee_vers_voie_de_service() -> void:
	var a := Aiguilles.creer([{"pk": 600.0, "type": "simple", "voie": 1, "cote": "droite", "pointe": "sens1", "vers": "voie_de_service"}])
	var it := ItineraireVoie.creer(1, 3.3)
	a.forcer("A1", "deviee")
	var evts := it.passage(a, 590.0, 605.0)
	verifier(bool(evts[0]["deviee"]), "prise en pointe déviée")
	verifier(it.hors_ligne(615.0), "la rame quitte la ligne")
	verifier(it.ecart(622.0) > 2.0, "voie de service à droite (x croissant)")
	verifier_entre(it.parcouru_service(611.0), 10.0, 12.0, "mètres parcourus sur la voie de service")
	verifier(it.passage(a, 605.0, 640.0).any(func(e): return str(e["element"]) == "coeur"), "cœur entendu")


func test_talonnage_seulement_en_talon() -> void:
	var a := Aiguilles.creer([{"pk": 600.0, "type": "simple", "voie": 1, "cote": "droite", "pointe": "sens2"}])
	var it := ItineraireVoie.creer(1, 3.3)
	a.forcer("A1", "deviee")
	var evts := it.passage(a, 580.0, 610.0)
	verifier(bool(evts[0]["talonnee"]), "prise en talon, aiguille déviée : talonnée")
	verifier(not it.hors_ligne(620.0), "la rame reste sur la voie principale")


## Session entière : la rame du joueur prend vraiment la voie déviée (transform du trajet).
func test_session_suit_la_voie_deviee() -> void:
	var s := Fab.session()
	var bt := BranchementTerminus.new()
	bt.brancher(s, null, null, null, {}, null, null)
	var pk0 := s.trajet.pk_de_r(s.dyn.position)
	bt.aiguilles = Aiguilles.creer([{"pk": pk0 + 20.0, "type": "simple", "voie": 1, "cote": "droite", "pointe": "sens1", "vers": "voie_de_service"}])
	bt.depot = null
	bt.aiguilles.forcer("A1", "deviee")
	var evts: Array = []
	bt.passage_aiguille.connect(func(e): evts.append(e))
	var x_avant := s.trajet.transform(s.dyn.position).origin.x
	s.dyn.vitesse = 3.0
	for i in 10:
		bt.pas(1.0 / 60.0)
		s.dyn.position += 3.0
	verifier(evts.any(func(e): return bool(e["deviee"])), "événement « voie déviée » pour le son")
	var x_apres := s.trajet.transform(s.dyn.position).origin.x
	verifier(absf(x_apres - x_avant) > 0.5, "la cabine s'est écartée sur la voie déviée (%.2f m)" % absf(x_apres - x_avant))
	bt.free()


## Place d'Italie : après le changement de cabine, départ à contre-voie, bretelle A6 devant.
func test_depart_contre_voie_place_d_italie() -> void:
	var l := _m6()
	var tr := _trajets()
	var t := Trajet.creer("place_italie_nation", tr["place_italie_nation"], l, 75.4)
	var s := SessionConduite.new(Trajet.creer("nation_place_italie", tr["nation_place_italie"], l, 75.4), TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json"))
	var bt := BranchementTerminus.new()
	bt.brancher(s, null, null, null, tr, null, null)
	bt.preparer_depart_inverse(t)
	verifier(t.itineraire != null and t.itineraire.contre_voie(t.pk_de_r(0.0)), "départ à contre-voie sur la voie 1")
	verifier(bt.voulu.has("A6"), "la bretelle A6 doit être déviée")
	verifier_egal(str(t.arrets[0]["cote"]), "gauche", "quai latéral de la voie 1, à gauche en repartant vers Nation")
	bt.aiguilles.forcer("A6", "deviee")
	var evts := t.itineraire.passage(bt.aiguilles, t.pk_de_r(0.0), 4700.0)
	verifier(evts.any(func(e): return bool(e["deviee"])), "la bretelle est prise en position déviée")
	verifier_egal(t.itineraire.voie_a(4700.0), 2, "la rame roule sur la voie 2 vers Nation")
	bt.free()


## Sans bretelle devant (Denfert-Rochereau) : remise sur la voie du sens (simplification).
func test_depart_sans_bretelle() -> void:
	var l := _m6()
	var tr := _trajets()
	var t := Trajet.creer("denfert_rochereau_nation", tr["denfert_rochereau_nation"], l, 75.4)
	var s := SessionConduite.new(Trajet.creer("nation_denfert_rochereau", tr["nation_denfert_rochereau"], l, 75.4), TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json"))
	var bt := BranchementTerminus.new()
	bt.brancher(s, null, null, null, tr, null, null)
	bt.preparer_depart_inverse(t)
	verifier(not t.itineraire.contre_voie(t.pk_de_r(0.0)), "voie du sens")
	verifier(bt.voulu.is_empty(), "aucune aiguille à dévier")
	bt.free()


## Le côté du quai à contre-voie est inversé (latéral et central).
func test_cote_quai_contre_voie() -> void:
	var lat := {"cote_quai_sens1": "droite", "cote_quai_sens2": "droite"}
	verifier_egal(ItineraireVoie.cote_quai(lat, 1, 1), "droite", "voie 1, sens 1")
	verifier_egal(ItineraireVoie.cote_quai(lat, 1, -1), "gauche", "voie 1 à contre-voie")
	var cen := {"cote_quai_sens1": "gauche", "cote_quai_sens2": "gauche"}
	verifier_egal(ItineraireVoie.cote_quai(cen, 2, 1), "droite", "quai central, voie 2 à contre-voie")
