extends "res://tests/test_case.gd"
## Tests des aiguilles commandées : lecture de M6.json, demande au PCC (refus en
## mouvement), manœuvre, cohérence signal ↔ aiguille, franchissement mal positionné,
## lames animées.

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _m6() -> LineData:
	return LineData.charger("res://data/lines/M6.json")


func _bretelle(a: Aiguilles) -> Dictionary:
	for x in a.liste:
		if x["type"] == "bretelle":
			return x
	return {}


func test_lecture_ligne_6() -> void:
	var a := Aiguilles.depuis_ligne(_m6())
	verifier_egal(a.liste.size(), 10, "10 aiguilles sur l'axe du jeu jusqu'à Denfert-Rochereau (hors_axe et croisement exclus)")
	var b := _bretelle(a)
	verifier(not b.is_empty(), "bretelle avant Place d'Italie")
	verifier_egal((b["points"] as Array).size(), 2, "une pointe sur chaque voie")
	for x in a.liste:
		verifier_egal(x["position"], "normale", "position normale au départ")
		verifier(Aiguilles.bien_placee(x), "itinéraire normal établi")


func test_demande_refusee_en_mouvement() -> void:
	var a := Aiguilles.depuis_ligne(_m6())
	var id := str(a.liste[1]["id"])
	var r := a.demander(id, "deviee", false)
	verifier(not bool(r["ok"]), "refus quand le train roule")
	verifier(str(r["texte"]).contains("Arrêtez"), "le PCC dit pourquoi")
	verifier_egal(a.aiguille(id)["position"], "normale", "rien n'a bougé")


func test_manoeuvre_puis_position() -> void:
	var a := Aiguilles.depuis_ligne(_m6())
	var id := str(a.liste[1]["id"])
	var r := a.demander(id, "deviee", true)
	verifier(bool(r["ok"]), "demande acceptée à l'arrêt")
	verifier(not Aiguilles.bien_placee(a.aiguille(id)), "en manœuvre : pas contrôlée")
	verifier(not bool(a.demander(id, "normale", true)["ok"]), "deuxième demande pendant la manœuvre refusée")
	a.avancer(Aiguilles.DUREE_MANOEUVRE * 0.5)
	var dev := float(a.liste_affichage()[1]["deviation"])
	verifier_entre(dev, 0.3, 0.7, "lames à mi-course")
	a.avancer(Aiguilles.DUREE_MANOEUVRE)
	verifier_egal(a.aiguille(id)["position"], "deviee", "position déviée atteinte")
	verifier_proche(float(a.liste_affichage()[1]["deviation"]), 1.0, 0.001, "lames au bout")
	verifier(not bool(a.demander(id, "deviee", true)["ok"]), "déjà en position")


func test_signal_ferme_tant_que_aiguille_mal_placee() -> void:
	var l := _m6()
	var sig := Signalisation.creer(l)
	var a := Aiguilles.depuis_ligne(l, sig)
	var b := _bretelle(a)
	var pk2 := float((b["points"] as Array)[1]["pk"])
	var i := sig.canton_a(-1, pk2)
	verifier(i >= 0, "la pointe de la voie 2 est dans un canton")
	var id_sig := int(sig.cantons[i]["signal"])
	a.forcer(str(b["id"]), "deviee")
	verifier(sig.canton_ferme(i), "canton fermé : aiguille déviée")
	if id_sig >= 0:
		verifier_egal(int(sig.signaux[id_sig]["etat"]), Signalisation.Etat.ARRET, "signal rouge devant l'aiguille")
	a.demander(str(b["id"]), "normale", true)
	a.avancer(1.0)
	verifier(sig.canton_ferme(i), "toujours fermé pendant la manœuvre")
	a.avancer(Aiguilles.DUREE_MANOEUVRE)
	verifier(not sig.canton_ferme(i), "canton rouvert : aiguille normale contrôlée")
	if id_sig >= 0:
		verifier(int(sig.signaux[id_sig]["etat"]) != Signalisation.Etat.ARRET, "signal rouvert")


func test_aiguille_devant_au_depart_de_place_d_italie() -> void:
	var a := Aiguilles.depuis_ligne(_m6())
	var d := a.aiguille_devant(-1, 4782.85, 150.0)
	verifier(not d.is_empty(), "la bretelle est devant le départ vers Nation")
	verifier_entre(float(d.get("distance", 0.0)), 30.0, 80.0, "à une cinquantaine de mètres")
	verifier(a.aiguille_devant(1, 4782.85, 150.0).is_empty(), "rien devant sur la voie 1 dans 150 m")


func test_franchissement_pointe_et_coeur() -> void:
	var a := Aiguilles.depuis_ligne(_m6())
	var f := a.franchies(1, 360.0, 390.0)
	verifier_egal(f.size(), 2, "pointe et cœur de l'aiguille de la boucle (voie 1, pk 372,9)")
	verifier(bool(f[0]["bien_placee"]), "aiguille normale : passage autorisé")
	verifier(a.franchies(-1, 390.0, 360.0).is_empty(), "voie 2 : pas cette aiguille")
	a.forcer(str(f[0]["aiguille"]["id"]), "deviee")
	verifier(not bool(a.franchies(1, 360.0, 390.0)[0]["bien_placee"]), "aiguille déviée : mal positionnée")


func _passer_aiguille_deviee(vitesse_ms: float) -> SessionConduite:
	var s := Fab.session()
	var bt := BranchementTerminus.new()
	bt.brancher(s, null, null, null, {}, null, null)
	# Pointe tournée vers l'arrière (sens2) : la rame la prend en talon, venant de la voie principale.
	bt.aiguilles = Aiguilles.creer([{"pk": 560.0, "type": "simple", "voie": 1, "cote": "droite", "pointe": "sens2"}])
	bt.aiguilles.forcer("A1", "deviee")
	s.dyn.vitesse = vitesse_ms
	bt.pas(1.0 / 60.0)
	s.dyn.position += 30.0
	bt.pas(1.0 / 60.0)
	bt.free()
	return s


## Conduite libre : aucun freinage automatique ni déraillement ; l'aiguille est talonnée
## (faute au bilan), avec un choc si le train roule vite.
func test_passage_mal_positionne() -> void:
	var s := _passer_aiguille_deviee(10.0)
	verifier(not s.dyn.urgence, "pas de freinage d'urgence automatique")
	verifier(s.accident.is_empty(), "36 km/h : pas de déraillement")
	verifier(not s.termine, "le trajet continue")
	verifier(s.erreurs.has("aiguille_talonnee"), "aiguille talonnée à vitesse élevée : faute au bilan")
	var lent := _passer_aiguille_deviee(1.5)
	verifier(lent.accident.is_empty(), "au pas : pas d'accident")
	verifier(lent.erreurs.has("aiguille_mal_placee"), "talonnage compté dans le bilan")


func test_lames_animees() -> void:
	var l := _m6()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var t := Trajet.creer("nation_place_italie", d["nation_place_italie"], l, 75.4)
	var plan := PlanLigne.new(t)
	var p := {"voie": 1, "pk": 372.9, "pk_coeur": 382.9, "cote": "droite"}
	var n := Aiguillages.creer_lames(plan, p, null)
	verifier_egal(n.pivots.size(), 2, "deux lames")
	var avant := n.pivots[0].rotation.y
	n.regler(1.0)
	verifier(absf(n.pivots[0].rotation.y - avant) > 0.01, "les lames pivotent")
	n.free()
