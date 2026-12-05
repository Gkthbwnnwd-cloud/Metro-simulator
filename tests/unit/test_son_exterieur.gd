extends "res://tests/test_case.gd"
## Rames entendues de l'extérieur : Doppler, distance, position de l'auditeur (bord du quai,
## fond, escalier, couloir, cabine), croisement, départ vu du quai aérien, souffle d'air,
## polyphonie bornée.


func test_doppler() -> void:
	var o := Vector3.ZERO
	var vient := SonRamesExterieures.doppler(Vector3(100, 0, 0), Vector3(-20, 0, 0), o, Vector3.ZERO)
	var part := SonRamesExterieures.doppler(Vector3(-100, 0, 0), Vector3(-20, 0, 0), o, Vector3.ZERO)
	var cote := SonRamesExterieures.doppler(Vector3(0, 0, 10), Vector3(20, 0, 0), o, Vector3.ZERO)
	verifier_proche(vient, 343.0 / 323.0, 0.002, "rame qui arrive à 72 km/h : plus aigu")
	verifier_proche(part, 343.0 / 363.0, 0.002, "rame qui s'éloigne : plus grave")
	verifier_proche(cote, 1.0, 0.001, "au moment du passage : hauteur normale")
	# Croisement de deux rames à 60 km/h chacune : l'auditeur bouge aussi.
	var croise := SonRamesExterieures.doppler(Vector3(100, 0, 0), Vector3(-16.7, 0, 0), o, Vector3(16.7, 0, 0))
	verifier(croise > vient, "croisement : Doppler plus fort")
	verifier(croise <= SonRamesExterieures.DOPPLER_MAX, "Doppler borné")


func test_distance() -> void:
	verifier_proche(SonRamesExterieures.gain_distance(2.0), 1.0, 0.001, "tout près : plein volume")
	verifier_proche(SonRamesExterieures.gain_distance(16.0), 0.5, 0.001, "deux fois plus loin : moitié")
	verifier(SonRamesExterieures.gain_distance(400.0) == 0.0, "au-delà de 350 m : rien")
	verifier(SonRamesExterieures.gain_distance(100.0) > SonRamesExterieures.gain_distance(200.0), "décroissant")


func test_attenuation_selon_la_position_du_pieton() -> void:
	var bord: Array = SonRamesExterieures.occlusion("quai", 2.0, 0.0)
	var fond: Array = SonRamesExterieures.occlusion("quai", 12.0, 0.0)
	var escalier: Array = SonRamesExterieures.occlusion("escalier", 6.0, 2.0)
	var couloir: Array = SonRamesExterieures.occlusion("couloir", 6.0, 0.0)
	var cabine: Array = SonRamesExterieures.occlusion("cabine", 0.0, 0.0)
	var dessus: Array = SonRamesExterieures.occlusion("quai", 3.0, 8.0)
	verifier(float(bord[0]) > float(fond[0]), "fond du quai moins fort que le bord")
	verifier(float(fond[1]) > float(bord[1]), "fond du quai plus mat")
	verifier(float(fond[0]) > float(escalier[0]) and float(escalier[0]) > float(couloir[0]), "escalier puis couloir : de moins en moins")
	verifier(float(couloir[1]) >= 0.9, "couloir : très étouffé")
	verifier(float(cabine[0]) < 0.6, "dans la cabine : caisse fermée")
	verifier(float(dessus[0]) < float(bord[0]) and float(dessus[1]) > 0.5, "mezzanine au-dessus de la voie : masqué")
	# La rame du joueur, quand il est à pied : de moins en moins forte en s'éloignant.
	verifier(AudioDirector.facteur_rame_a_pied(5.0, "quai", 0.6) > AudioDirector.facteur_rame_a_pied(60.0, "quai", 0.6), "rame du joueur plus faible au loin")
	verifier(AudioDirector.facteur_rame_a_pied(5.0, "couloir", 0.6) < AudioDirector.facteur_rame_a_pied(5.0, "quai", 0.6), "rame du joueur dans un couloir")


## Rame qui passe sur la voie x = 3 m de l'auditeur, de z = -300 à +300 m.
func _passage(lieu_ecoute: String, lieu_rame: String, v: float, vit_ecoute := Vector3.ZERO) -> Dictionary:
	var s := SonRamesExterieures.new()
	var res := {"max": 0.0, "evts": [], "h_debut": 0.0, "h_fin": 0.0, "souffle": 0.0}
	var z := -300.0
	var ecoute := Vector3.ZERO
	while z < 300.0:
		ecoute += vit_ecoute / 60.0
		var r := {"id": "R1", "position": Vector3(3.0, 0.0, z), "vitesse": Vector3(0, 0, v), "vitesse_ms": v,
			"lieu": lieu_rame, "ecart_lateral": 3.0}
		var voix := s.calculer([r], {"position": ecoute, "vitesse": vit_ecoute, "lieu": lieu_ecoute,
			"souterrain": lieu_rame == "tunnel"}, 1.0 / 60.0)
		res["souffle"] = maxf(float(res["souffle"]), s.souffle)
		for e in s.evenements:
			(res["evts"] as Array).append(e[0])
		if not voix.is_empty():
			res["max"] = maxf(float(res["max"]), float(voix[0]["volume"]))
			if z < -150.0:
				res["h_debut"] = float(voix[0]["hauteur"])
			res["h_fin"] = float(voix[0]["hauteur"])
		z += maxf(v, 2.0) / 60.0
	return res


func test_passage_monte_puis_s_eloigne() -> void:
	var r := _passage("quai", "tunnel", 15.0)
	verifier(float(r["max"]) > 0.9, "au passage, plein volume")
	verifier(float(r["h_debut"]) > float(r["h_fin"]), "Doppler : aigu en arrivant, grave en partant")
	verifier(float(r["souffle"]) > 0.5, "souffle d'air poussé par la rame dans le tunnel")
	var escalier := _passage("escalier", "tunnel", 15.0)
	verifier(float(escalier["max"]) < float(r["max"]) * 0.5, "dans l'escalier, nettement moins fort")


func test_croisement_bruyant() -> void:
	var tunnel := _passage("cabine", "tunnel", 16.7, Vector3(0, 0, -16.7))
	verifier((tunnel["evts"] as Array).count("croisement_tunnel") == 1, "croisement en tunnel : un coup de souffle (%s)" % str(tunnel["evts"]))
	var viaduc := _passage("cabine", "air_libre", 16.7, Vector3(0, 0, -16.7))
	verifier((viaduc["evts"] as Array).count("rame_croisee_viaduc") == 1, "croisement sur le viaduc")
	var arret := _passage("quai", "tunnel", 0.0 + 0.001)
	verifier((arret["evts"] as Array).is_empty(), "rame quasi immobile : pas de croisement")


func test_depart_vu_du_quai_aerien() -> void:
	var s := SonRamesExterieures.new()
	var ec := {"position": Vector3.ZERO, "lieu": "quai", "station_aerienne": true}
	var r := {"id": "R2", "position": Vector3(3, 0, 10), "vitesse": Vector3.ZERO, "vitesse_ms": 0.0,
		"lieu": "air_libre", "station_aerienne": true, "ecart_lateral": 3.0}
	s.calculer([r], ec, 0.1)
	r["vitesse_ms"] = 0.6
	r["vitesse"] = Vector3(0, 0, 0.6)
	s.calculer([r], ec, 0.1)
	var noms: Array = s.evenements.map(func(e: Array) -> String: return str(e[0]))
	verifier(noms.has("rame_depart_quai_aerien"), "la rame repart : enregistrement du joueur")
	var voix := s.calculer([r], ec, 0.1)
	verifier(voix.is_empty() or float(voix[0]["volume"]) < 0.3, "pendant l'enregistrement, la boucle se tait presque")


func test_polyphonie_bornee() -> void:
	var s := SonRamesExterieures.new()
	var rames: Array = []
	for i in 12:
		rames.append({"id": "R%d" % i, "position": Vector3(3, 0, 10.0 * i), "vitesse": Vector3(0, 0, 15),
			"vitesse_ms": 15.0, "lieu": "tunnel", "ecart_lateral": 3.0})
	var voix := s.calculer(rames, {"position": Vector3.ZERO, "lieu": "quai"}, 1.0 / 60.0)
	verifier_egal(voix.size(), SonRamesExterieures.NB_VOIX, "au plus 3 rames entendues à la fois")
	verifier_egal(str(voix[0]["id"]), "R0", "la plus proche d'abord")


func test_directeur_sons_simultanes_bornes() -> void:
	var arbre := Engine.get_main_loop() as SceneTree
	var d := AudioDirector.new()
	d.simulation = true # pas de haut-parleur dans les tests : lecture notée seulement
	arbre.root.add_child(d)
	if d._mixage == null: # pendant _initialize, _ready() n'est pas encore appelé
		d._ready()
	var rames: Array = []
	for i in 8:
		rames.append({"id": "R%d" % i, "position": Vector3(3, 0, 5.0 * i), "vitesse": Vector3(0, 0, -15),
			"vitesse_ms": 15.0, "lieu": "tunnel", "ecart_lateral": 3.0})
	d.regler_contexte({"pk": 990.0, "section": "tunnel", "rames": rames,
		"aiguilles": [{"pk": 1000.0, "pk_coeur": 1020.0}]})
	var maxi := 0
	var pk := 990.0
	for i in 240:
		pk += 19.0 / 60.0
		d.regler_contexte({"pk": pk, "section": "viaduc" if i > 120 else "tunnel", "rames": rames})
		d.mettre_a_jour({"vitesse_ms": 19.0, "effort_traction": 1.0, "effort_frein": 0.0, "zone": "air_libre" if i > 120 else "tunnel",
			"rayon_courbe_m": 80.0, "arret": false}, 1.0 / 60.0)
		for nom in ["klaxon", "portes_ouverture", "joint_piste", "aiguille_choc", "frotteur_rampe"]:
			d.jouer(nom)
		d._process(1.0 / 60.0)
		maxi = maxi if d.nb_sons_actifs() < maxi else d.nb_sons_actifs()
	verifier(maxi <= AudioDirector.MAX_SONS_SIMULTANES, "au plus %d sons à la fois (%d)" % [AudioDirector.MAX_SONS_SIMULTANES, maxi])
	verifier(maxi > 5, "le directeur joue bien plusieurs couches (%d)" % maxi)
	d.queue_free()
