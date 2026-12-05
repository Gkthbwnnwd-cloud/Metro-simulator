extends "res://tests/test_case.gd"
## Voyageurs animés (passengers/) : affluence selon l'heure, le jour et la station ; descente
## puis montée par les portes ; temps d'arrêt allongé par la foule ; porte retenue.

const Fab := preload("res://tests/fixtures/fabrique.gd")
const DT := 1.0 / 30.0


func test_affluence_selon_heure_jour_station() -> void:
	verifier(Foule.profil(8.5, 1) > 0.9, "pointe du matin en semaine")
	verifier(Foule.profil(18.2, 2) > 0.85, "pointe du soir")
	verifier(Foule.profil(14.5, 2) < 0.5, "creux de l'après-midi")
	verifier(Foule.profil(3.0, 2) < 0.01, "métro fermé la nuit")
	verifier(Foule.profil(8.5, 6) < Foule.profil(8.5, 1) * 0.5, "dimanche matin bien plus calme")
	verifier(Foule.en_attente("nation", 8.5, 1) > Foule.en_attente("bel_air", 8.5, 1), "Nation plus chargée que Bel-Air")
	verifier(Foule.en_attente("nation", 8.5, 1) > Foule.en_attente("nation", 22.5, 1), "Nation plus chargée en pointe que le soir")
	verifier(Foule.descendants("x", 18.0, 1, true) > Foule.descendants("x", 18.0, 1, false), "tout le monde descend au terminus")
	verifier(Foule.temps_echange(40, 30) > Foule.temps_echange(2, 1), "foule : échange plus long")


## Session de test arrivée à Bravo (quai central, voie du sens 1 à gauche), portes ouvertes.
func _scene(heure_h: float) -> Array:
	var s: SessionConduite = Fab.session()
	s.heure_jeu_s = heure_h * 3600.0
	var a: Dictionary = s.trajet.arrets[1]
	s.arrets.indice = 1
	s.dyn.position = float(a["r_repere"])
	s.portes.etat = Portes.Etat.FERMEES
	s.arrets.embarquement = false
	var geo := GeometriePieton.new(PlanLigne.new(s.trajet))
	geo.rame.regler(s.trajet.pk_de_r(s.dyn.position), s.trajet.sens, s.trajet.longueur_train, 0)
	var vq := VoyageursQuai.new(geo)
	var z := geo.plan.zone_a(geo.rame.pk_tete)
	vq.preparer(z, heure_h, 1)
	return [s, geo, vq]


func _rame(geo: GeometriePieton, ouvert: bool) -> Array:
	return [{"id": "joueur", "sens": 1, "pk_tete": geo.rame.pk_tete, "longueur": geo.rame.longueur,
		"ouvert": ouvert, "prend": true, "heure_h": 8.5, "jour": 1}]


func test_descente_puis_montee() -> void:
	var sc := _scene(8.5)
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var attente := vq.en_attente()
	verifier(attente > 10, "foule qui attend à l'heure de pointe (%d)" % attente)
	# Personne ne bouge tant que les portes sont fermées.
	for i in 60:
		vq.avancer(DT, _rame(geo, false))
	verifier_egal(vq.restants("joueur"), 0, "portes fermées : personne ne monte")
	vq.avancer(DT, _rame(geo, true))
	var descendus := 0
	for a in vq.agents:
		if a["etat"] == "descend":
			descendus += 1
			verifier(geo.rame.dans_caisse(float(a["pk"]), float(a["x"])), "les voyageurs qui descendent partent de la voiture")
	verifier(descendus > 0, "des voyageurs descendent")
	var t := 0.0
	var vu_monter := false
	while vq.restants("joueur") > 0 and t < 120.0:
		vq.avancer(DT, _rame(geo, true))
		for a in vq.agents:
			if a["etat"] == "seuil":
				vu_monter = true
				verifier(not _descendant_meme_porte(vq, a), "on laisse descendre avant de monter")
		t += DT
	verifier(vu_monter, "des voyageurs montent par les portes")
	verifier(t < 120.0, "montée terminée en %.0f s" % t)
	verifier(t > 8.0, "la montée d'une foule prend du temps (%.0f s)" % t)
	verifier(vq.en_attente() < attente, "le quai s'est vidé de ceux de cette voie")


func _descendant_meme_porte(vq: VoyageursQuai, a: Dictionary) -> bool:
	for b in vq.agents:
		if b["etat"] == "descend" and b["train"] == a["train"] and b["porte"] == a["porte"] and float(b["attente"]) <= 0.0:
			return true
	return false


func test_foule_allonge_le_temps_d_arret() -> void:
	var temps := {}
	for h in [8.5, 22.5]:
		var sc := _scene(h)
		var geo: GeometriePieton = sc[1]
		var vq: VoyageursQuai = sc[2]
		var t := 0.0
		vq.avancer(DT, _rame(geo, true))
		while vq.restants("joueur") > 0 and t < 200.0:
			vq.avancer(DT, _rame(geo, true))
			t += DT
		temps[h] = t
	verifier(float(temps[8.5]) > float(temps[22.5]) + 3.0, "pointe : arrêt plus long (%.0f s contre %.0f s)" % [temps[8.5], temps[22.5]])


func test_gestion_arrets_attend_la_fin_de_la_montee() -> void:
	var s: SessionConduite = Fab.session()
	var dits: Array[String] = []
	s.message.connect(func(t: String, _p: int, _c: String) -> void: dits.append(t))
	var faux := FauxVoyageurs.new()
	faux.n = 3
	s.arrets.voyageurs = faux
	s.arrets.embarquement = true
	s.portes.etat = Portes.Etat.OUVERTES
	s.arrets.temps_arret_restant = 1.0
	Fab.avancer(s, 2.0)
	verifier(dits.any(func(t: String) -> bool: return "montent encore" in t), "foule : on attend la fin de la montée")
	verifier(not dits.any(func(t: String) -> bool: return t == "Vous pouvez fermer les portes."), "pas encore « fermer »")
	faux.n = 0
	Fab.avancer(s, 0.5)
	verifier(dits.any(func(t: String) -> bool: return "derniers voyageurs" in t), "puis : vous pouvez fermer")


class FauxVoyageurs:
	var n := 0

	func restants_joueur() -> int:
		return n


func test_porte_retenue() -> void:
	var sc := _scene(8.5)
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var retenues: Array = []
	vq.porte_retenue.connect(func(id: String, v: int) -> void: retenues.append([id, v]))
	var essais := 0
	while retenues.is_empty() and essais < 20:
		vq.preparer(geo.plan.zone_a(geo.rame.pk_tete), 8.5, 1)
		vq.rng.seed = essais
		vq.avancer(DT, _rame(geo, true))
		for i in 150:
			vq.avancer(DT, _rame(geo, true))
		vq.avancer(DT, _rame(geo, false)) # sonnerie pendant que la file monte
		essais += 1
	verifier(not retenues.is_empty(), "un retardataire retient parfois la porte")
	verifier_egal(str(retenues[0][0]), "joueur", "porte de la rame du joueur")
	verifier_entre(float(retenues[0][1]), 1.0, 5.0, "numéro de voiture")


func test_rame_qui_ne_prend_plus_de_voyageurs() -> void:
	var sc := _scene(8.5)
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var r := _rame(geo, true)
	r[0]["prend"] = false
	r[0]["terminus"] = true
	for i in 300:
		vq.avancer(DT, r)
	for a in vq.agents:
		verifier(a["etat"] != "vers_porte" and a["etat"] != "seuil", "personne ne monte dans une rame « ne prend plus de voyageurs »")


## Bug vu en jeu (Nation, 8 h : 2 voyageurs sur le quai) : après le passage d'une rame, de
## nouveaux voyageurs arrivent par les bouts du quai et le quai se remplit de nouveau.
func test_le_quai_se_remplit_de_nouveau() -> void:
	var sc := _scene(8.5)
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var avant := vq.en_attente()
	vq.avancer(DT, _rame(geo, true))
	var t := 0.0
	while vq.restants("joueur") > 0 and t < 120.0:
		vq.avancer(DT, _rame(geo, true))
		t += DT
	var vide := vq.en_attente()
	verifier(vide < avant, "la rame a emporté des voyageurs (%d → %d)" % [avant, vide])
	var vu_arriver := false
	for i in int((Trafic.intervalle_s(8.5) + 40.0) / DT): # + le temps de marcher depuis le bout du quai
		vq.avancer(DT, _rame(geo, false))
		for a in vq.agents:
			if a["etat"] == "arrive":
				vu_arriver = true
				verifier_egal(str(geo.sol(float(a["pk"]), float(a["x"]))["type"]), "quai", "on arrive en marchant sur le quai")
	verifier(vu_arriver, "des voyageurs arrivent en marchant")
	verifier(vq.en_attente() >= avant - 3, "un intervalle plus tard, le quai est de nouveau plein (%d / %d)" % [vq.en_attente(), avant])
	verifier(vq.agents.size() <= VoyageursQuai.MAX_AGENTS + 100, "nombre de voyageurs borné")
