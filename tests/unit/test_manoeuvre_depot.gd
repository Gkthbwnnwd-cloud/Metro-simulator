extends "res://tests/test_case.gd"
## Mode « Garage et dépôt » : trajets de manœuvre de data/trajets.json, sur des aiguilles
## qui existent sur la ligne 6 ; rentrée à l'atelier d'Italie par l'aiguille A8 déviée.

func _trajets() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))


func _session(id: String) -> Array:
	var l := LineData.charger("res://data/lines/M6.json")
	var tr := _trajets()
	var s := SessionConduite.new(Trajet.creer(id, tr[id], l, 75.4), TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json"))
	s.demarrer()
	var bt := BranchementTerminus.new()
	bt.brancher(s, null, null, null, tr, null, null)
	return [s, bt]


func test_manoeuvres_sur_des_aiguilles_reelles() -> void:
	var l := LineData.charger("res://data/lines/M6.json")
	var a := Aiguilles.depuis_ligne(l)
	var n := 0
	var tr := _trajets()
	for id in tr:
		if not tr[id].has("manoeuvre"):
			continue
		n += 1
		var m: Dictionary = tr[id]["manoeuvre"]
		verifier(str(m["type"]) in ["atelier", "demi_tour"], "%s : type connu" % id)
		verifier(ManoeuvreDepot.aiguille_a(a, float(m["aiguille_pk"])) != "", "%s : l'aiguille existe sur la ligne 6" % id)
		verifier(str(m.get("consigne", "")) != "" and str(m.get("titre", "")) != "", "%s : consigne dite au joueur" % id)
		verifier_egal(int(tr[id]["voyageurs"]), 0, "%s : rame vide" % id)
	verifier(n >= 2, "au moins deux manœuvres")


func test_atelier_d_italie() -> void:
	var r := _session("manoeuvre_atelier_italie")
	var s: SessionConduite = r[0]
	var bt: BranchementTerminus = r[1]
	verifier(bt.depot != null, "mode dépôt actif")
	verifier_egal(bt.depot.id_aiguille, "A8", "aiguille du raccordement de l'atelier")
	verifier_egal(bt.position_voulue("A8"), "deviee", "itinéraire : A8 déviée")
	verifier(s.has_meta("mode_depot"), "état du mode publié (web, accessibilité)")
	verifier_egal(bt.etat_aiguille_devant(), "devier", "le bouton jaune propose Dévier")
	bt.aiguilles.forcer("A8", "deviee")
	s.dyn.vitesse = 4.0 # 14 km/h, marche en manœuvre
	var n := 0
	while not bt.depot.reussi and n < 400:
		bt.pas(1.0 / 60.0)
		s.dyn.position += 2.0
		n += 1
	verifier(bt.depot.reussi, "rame entrée dans le raccordement de l'atelier")
	verifier(s.trajet.itineraire.hors_ligne(s.trajet.pk_de_r(s.dyn.position)), "la rame a quitté la ligne par la voie déviée")
	verifier(bool(s.get_meta("mode_depot")["reussi"]), "réussite publiée")
	verifier(not s.erreurs.has("aiguille_deviee_vite"), "pas d'excès de vitesse sur l'aiguille")
	var bilan := Bilan.lignes(s)
	verifier_egal(str(bilan[0]["titre"]), "Manœuvre réussie", "bilan propre au mode dépôt")
	verifier(not bilan.any(func(l): return str(l["titre"]).begins_with("Note des arrêts")), "pas de note d'arrêts en manœuvre")
	verifier_egal(s.trajet.voyageurs, 0, "rame vide : personne ne monte")
	bt.free()


func test_atelier_aiguille_normale_pas_de_reussite() -> void:
	var r := _session("manoeuvre_atelier_italie")
	var s: SessionConduite = r[0]
	var bt: BranchementTerminus = r[1]
	s.dyn.vitesse = 4.0
	for i in 200:
		bt.pas(1.0 / 60.0)
		s.dyn.position += 2.0
	verifier(not bt.depot.reussi, "aiguille restée normale : pas d'entrée à l'atelier")
	verifier(not s.trajet.itineraire.hors_ligne(s.trajet.pk_de_r(s.dyn.position)), "la rame reste sur la voie 1")
	bt.free()


func test_trouver_inverse_ignore_les_manoeuvres() -> void:
	var l := LineData.charger("res://data/lines/M6.json")
	var tr := _trajets()
	for id in tr:
		if tr[id].has("manoeuvre") or str(tr[id].get("ligne", "M6")) != "M6":
			continue
		var t := Trajet.creer(id, tr[id], l, 75.4)
		verifier(not Terminus.trouver_inverse(tr, t).begins_with("manoeuvre_"), "%s : retour normal, pas une manœuvre" % id)


func test_fautes_nommees_au_bilan() -> void:
	for code in ["aiguille_talonnee", "aiguille_mal_placee", "aiguille_en_manoeuvre", "aiguille_deviee_vite", "itineraire_errone"]:
		verifier(Bilan.NOMS_ERREURS.has(code), "%s : nommée au bilan" % code)
