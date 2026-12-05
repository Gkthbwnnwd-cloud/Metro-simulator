extends "res://tests/test_case.gd"
## Terminus partiel et demi-tour en cours de ligne (demande 9) : seules les stations où la
## ligne 6 a vraiment une communication entre les deux voies (OSM, data/lines/M6.json) sont
## proposées ; interruption au-delà de Denfert-Rochereau (pas de retournement là-bas) ;
## changement de cabine à quai (avant-gare) ou arrière-gare, puis trajet de retour.

var ligne: LineData
var trajets: Dictionary
var spec: TrainSpec


func _init() -> void:
	ligne = LineData.charger("res://data/lines/M6.json")
	trajets = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	spec = TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json")


func _session(id: String) -> SessionConduite:
	var t := Trajet.creer(id, trajets[id], ligne, spec.longueur_m)
	var s := SessionConduite.new(t, spec)
	s.demarrer()
	return s


func _perturbations(s: SessionConduite) -> Perturbations:
	var radio := RadioPcc.new(s)
	s.radio = radio
	var p := Perturbations.new(s, radio)
	p.trajets = trajets
	p.rng.seed = 1
	return p


func _aiguillages() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string("res://data/lines/M6.json")) as Dictionary)["aiguillages"]


func _station(id: String) -> Dictionary:
	return ligne.station(id)


## Chaque retournement proposé repose sur une communication (bretelle) d'OSM, placée du bon
## côté du quai : juste avant (avant-gare) ou juste après (arrière-gare), à moins de 150 m.
func test_retournements_d_apres_osm() -> void:
	var bretelles := _aiguillages().filter(func(a): return str(a["type"]) == "bretelle")
	verifier_egal(bretelles.size(), 2, "deux communications entre voies sur le tronçon du jeu")
	for id in Retournements.POSSIBLES.keys():
		var st := _station(id)
		var demi := float(st.get("longueur_quai_m", 76.0)) * 0.5
		for sens in [1, -1]:
			for m in Retournements.manoeuvres(id, sens):
				var pk := float(m["pk_aiguille"])
				verifier(bretelles.any(func(a): return absf(float(a["pk"]) - pk) < 1.0), "%s : aiguille %.1f dans M6.json" % [id, pk])
				# Distance de l'aiguille au bout du quai, dans le sens d'arrivée.
				var avant: float = (float(st["pk"]) - sens * demi - pk) * sens # > 0 : avant le quai
				var apres: float = (pk - (float(st["pk"]) + sens * demi)) * sens # > 0 : après le quai
				if str(m["manoeuvre"]) == "avant_gare":
					verifier(avant > 0.0 and avant < 150.0, "%s sens %d : communication juste avant le quai (%.0f m)" % [id, sens, avant])
				else:
					verifier(apres > -20.0 and apres < 150.0, "%s sens %d : communication juste après le quai (%.0f m)" % [id, sens, apres])
					var arret := Retournements.pk_arret_arriere_gare(pk, sens, spec.longueur_m)
					for s2 in ligne.stations:
						var d2 := absf(arret - float(s2["pk"]))
						verifier(d2 > float(s2.get("longueur_quai_m", 76.0)) * 0.5 + 10.0, "%s : arrêt d'arrière-gare hors de toute station (%s)" % [id, s2["id"]])


## Aucune autre station n'a de communication à moins de 300 m : pas de demi-tour proposé.
func test_pas_de_retournement_ailleurs() -> void:
	var bretelles := _aiguillages().filter(func(a): return str(a["type"]) == "bretelle")
	for st in ligne.stations:
		var id := str(st["id"])
		if Retournements.POSSIBLES.has(id) or id == "nation":
			continue
		for b in bretelles:
			verifier(absf(float(b["pk"]) - float(st["pk"])) > 300.0, "%s : pas de communication proche" % id)
		verifier(not Retournements.possible(id, 1) and not Retournements.possible(id, -1), "%s : demi-tour refusé" % id)
	verifier(Retournements.SANS_RETOURNEMENT.has("Denfert-Rochereau"), "Denfert-Rochereau dit franchement sans retournement")


func test_stations_possibles_sur_les_trajets() -> void:
	var t := Trajet.creer("nation_denfert_rochereau", trajets["nation_denfert_rochereau"], ligne, spec.longueur_m)
	var noms: Array[String] = []
	for i in Retournements.arrets_possibles(t, 0, trajets):
		noms.append(str(t.arrets[i]["nom"]))
	verifier_egal(noms, ["Place d'Italie", "Corvisart"] as Array[String], "vers Denfert : Place d'Italie et Corvisart seulement")
	var t2 := Trajet.creer("denfert_rochereau_nation", trajets["denfert_rochereau_nation"], ligne, spec.longueur_m)
	noms.clear()
	for i in Retournements.arrets_possibles(t2, 0, trajets):
		noms.append(str(t2.arrets[i]["nom"]))
	verifier_egal(noms, ["Corvisart", "Place d'Italie"] as Array[String], "vers Nation : Corvisart et Place d'Italie seulement")
	var t3 := Trajet.creer("place_italie_nation", trajets["place_italie_nation"], ligne, spec.longueur_m)
	verifier(Retournements.arrets_possibles(t3, 0, trajets).is_empty(), "Place d'Italie → Nation : aucun demi-tour possible en route")


## Ligne coupée au-delà de Denfert-Rochereau : pas de demi-tour à Denfert, la rame est
## terminus à Corvisart (changement de cabine à quai), avec radio, annonce et écrans.
func test_interruption_au_dela_de_denfert() -> void:
	var s := _session("nation_denfert_rochereau")
	var p := _perturbations(s)
	var annonces: Array = []
	p.annonce.connect(func(ids, _pr): annonces.append(ids[0]))
	s.arrets.indice = 1 # parti de Nation
	verifier(p.declencher("interruption"), "interruption déclenchée")
	var t := s.trajet
	var der: Dictionary = t.arrets[t.arrets.size() - 1]
	verifier_egal(str(der["nom"]), "Corvisart", "terminus partiel à Corvisart, la station de demi-tour la plus proche de Denfert")
	verifier(der["dernier"] and der.get("terminus_partiel", false), "Corvisart devient le dernier arrêt")
	verifier(p.radio.journal.any(func(j): return str(j).begins_with("pcc_cause_v1") or str(j).contains("pcc_interruption_v1_corvisart")), "radio du PCC : interruption au-delà de Denfert (%s)" % [p.radio.journal])
	verifier(not p.radio.attente.is_empty(), "le PCC attend « Bien reçu »")
	verifier(annonces.has("ann_interruption_v1_corvisart"), "annonce aux voyageurs")
	verifier(p.texte_ecran("bercy").contains("TRAFIC INTERROMPU entre Corvisart et Charles de Gaulle Étoile"), "écran du quai")
	verifier(Perturbations.texte_clip("pcc_cause_v1").contains("Denfert-Rochereau"), "texte du clip")
	verifier_egal(Terminus.trouver_inverse(trajets, t), "corvisart_nation", "trajet de retour Corvisart → Nation")
	# Arrivée à quai : annonce « Ce train est terminus », le terminus (changement de cabine) prend la suite.
	var term := Terminus.new(s, trajets)
	p.sur_ouverture(t.arrets.size() - 1)
	verifier(annonces.has("ann_terminus_partiel_corvisart"), "« Corvisart. Ce train est terminus. »")
	verifier(term.sur_arrivee(), "le terminus propose le changement de cabine")
	term.installer_inverse()
	p.avancer(0.1)
	verifier_egal(p.historique.size(), 1, "incident terminé")
	verifier(bool(p.historique[0]["ok"]) and str(p.historique[0]["resultat"]).contains("changement de cabine"), "demi-tour fait : %s" % [p.historique])
	verifier_egal(s.trajet.id, "corvisart_nation", "la session repart vers Nation")


## Coupure vers Nation, rame terminus à Place d'Italie en arrière-gare : arrêt après la
## bretelle, limite 20 km/h, puis changement de cabine et retour vers Denfert.
func test_arriere_gare_a_place_d_italie() -> void:
	var s := _session("denfert_rochereau_nation")
	var p := _perturbations(s)
	s.arrets.indice = 1
	var term := Terminus.new(s, trajets)
	var t := s.trajet
	var i := -1
	for k in t.arrets.size():
		if str(t.arrets[k]["nom"]) == "Place d'Italie":
			i = k
	verifier(p.interrompre_a(i, "arriere_gare"), "arrière-gare acceptée")
	verifier(not p.interrompre_a(i, "avant_gare"), "un seul incident à la fois")
	var virt: Dictionary = t.arrets[t.arrets.size() - 1]
	verifier(virt.get("arriere_gare", false) and virt["dernier"], "arrêt d'arrière-gare ajouté")
	verifier(not t.arrets[i]["dernier"], "Place d'Italie reste un arrêt voyageurs")
	verifier(t.pk_de_r(float(virt["r_repere"])) < 4721.2 - spec.longueur_m, "toute la rame au-delà de la bretelle")
	verifier(p.limites_r().any(func(l): return float(l["kmh"]) == 20.0), "20 km/h en arrière-gare")
	# Le joueur s'arrête après la bretelle, portes fermées.
	s.arrets.indice = t.arrets.size() - 1
	s.portes.etat = Portes.Etat.FERMEES
	s.dyn.position = float(virt["r_repere"]) - 3.0
	s.dyn.vitesse = 0.0
	p.avancer(0.1)
	verifier(term.actif(), "changement de cabine proposé en arrière-gare")
	verifier_egal(Terminus.trouver_inverse(trajets, s.trajet), "place_italie_denfert_rochereau", "retour Place d'Italie → Denfert")
	term.installer_inverse()
	p.avancer(0.1)
	verifier(bool(p.historique[0]["ok"]) and str(p.historique[0]["resultat"]).contains("arrière-gare"), "demi-tour par l'arrière-gare : %s" % [p.historique])


## Le mode « Ligne coupée » est impossible quand le trajet ne passe par aucune station de
## demi-tour (Place d'Italie → Nation) : rien n'est inventé.
func test_interruption_impossible_sans_station() -> void:
	var s := _session("place_italie_nation")
	var p := _perturbations(s)
	p.regler_mode("interruption")
	s.arrets.indice = 1
	p.sur_depart(0)
	verifier(not p.actif(), "pas d'interruption inventée")
	verifier(p.journal.has("impossible:interruption"), "noté comme impossible")
