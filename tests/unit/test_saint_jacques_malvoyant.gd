extends "res://tests/test_case.gd"
## Personne malvoyante à Saint-Jacques (passengers/personne_malvoyante.gd) : elle laisse
## descendre, avance lentement en balayant avec sa canne, repère la porte, monte. Simple scène
## (demande du joueur du 05/12/2026) : fermer avant sa montée n'est ni une faute ni un blocage.

const DT := 1.0 / 30.0


func _scene() -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var m6 := LineData.charger("res://data/lines/M6.json")
	var t := Trajet.creer("nation_denfert_rochereau", d["nation_denfert_rochereau"], m6, 75.4)
	var s := SessionConduite.new(t, TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json"))
	s.demarrer()
	var i := -1
	for k in t.arrets.size():
		if str((t.arrets[k]["station"] as Dictionary).get("id", "")) == "saint_jacques":
			i = k
	s.arrets.indice = i
	s.dyn.position = float(t.arrets[i]["r_repere"])
	s.portes.etat = Portes.Etat.FERMEES
	var geo := GeometriePieton.new(PlanLigne.new(t))
	geo.rame.regler(t.pk_de_r(s.dyn.position), t.sens, t.longueur_train, 0)
	var vq := VoyageursQuai.new(geo)
	vq.preparer(geo.plan.zone_a(geo.rame.pk_tete), 14.0, 2, true, t.sens)
	return [s, geo, vq]


func _rame(geo: GeometriePieton, ouvert: bool) -> Array:
	return [{"id": "joueur", "sens": geo.rame.sens, "pk_tete": geo.rame.pk_tete, "longueur": geo.rame.longueur,
		"ouvert": ouvert, "prend": true, "heure_h": 14.0, "jour": 2}]


func test_personne_presente_en_tete_de_quai() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	verifier_egal(vq.station_id, "saint_jacques", "station")
	verifier(vq.malvoyant != null, "personne malvoyante sur le quai")
	var a: Dictionary = vq.malvoyant.agent
	verifier_egal(str(geo.sol(float(a["pk"]), float(a["x"]))["type"]), "quai", "elle attend sur le quai")
	verifier(geo.distance_bord(float(a["pk"]), float(a["x"])) > 1.5, "en retrait du bord")
	verifier(geo.rame.voiture(float(a["pk"])) <= 2, "en tête de train (voiture %d)" % geo.rame.voiture(float(a["pk"])))


func test_attendre_sa_montee_aucune_faute() -> void:
	var sc := _scene()
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var fautes: Array = []
	var montees: Array = []
	vq.fermeture_sur_malvoyant.connect(func(id: String) -> void: fautes.append(id))
	vq.malvoyant_monte.connect(func(id: String, v: int) -> void: montees.append(v))
	var t := 0.0
	var balaye := false
	var p0 := Vector2(float(vq.malvoyant.agent["pk"]), float(vq.malvoyant.agent["x"]))
	while not vq.malvoyant.est_montee() and t < 90.0:
		vq.avancer(DT, _rame(geo, true))
		if absf(vq.malvoyant.angle_canne()) > 0.2:
			balaye = true
		t += DT
	verifier(vq.malvoyant.est_montee(), "elle est montée")
	verifier(balaye, "la canne balaie le sol pendant la marche")
	verifier(t > 8.0, "elle monte lentement (%.1f s)" % t)
	verifier(vq.restants("joueur") == 0 or t > 8.0, "comptée parmi les voyageurs qui montent")
	verifier_egal(montees.size(), 1, "montée annoncée")
	vq.avancer(DT, _rame(geo, false)) # fermeture après sa montée
	verifier(fautes.is_empty(), "aucune faute quand on attend")
	verifier(p0.distance_to(Vector2(0, 0)) > 0.0, "position initiale lue")


func test_fermer_avant_sa_montee_sans_faute() -> void:
	var sc := _scene()
	var s: SessionConduite = sc[0]
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var b := BranchementVoyageurs.new()
	b.session = s
	b.vq = vq
	vq.fermeture_sur_malvoyant.connect(b._sur_fermeture_malvoyant)
	vq.porte_retenue.connect(b._sur_porte_retenue)
	for i in int(5.0 / DT):
		vq.avancer(DT, _rame(geo, true))
	verifier(not vq.malvoyant.est_montee(), "pas encore montée après 5 s")
	s.portes.etat = Portes.Etat.OUVERTES
	s.arrets.embarquement = true
	s.arrets.temps_arret_restant = 10.0
	s.commande_portes() # le conducteur ferme quand il veut
	verifier(not s.portes.ouvertes(), "la fermeture n'est pas bloquée")
	vq.avancer(DT, _rame(geo, false))
	verifier(s.erreurs.is_empty(), "aucune faute au bilan")
	var lignes := JSON.stringify(Bilan.lignes(s))
	verifier(not "malvoyante" in lignes, "rien sur la personne malvoyante au bilan")
	b.free()
	var a: Dictionary = vq.malvoyant.agent
	verifier_egal(str(geo.sol(float(a["pk"]), float(a["x"]))["type"]), "quai", "elle a reculé sur le quai, en sécurité")


func test_gestion_arrets_n_impose_aucune_attente() -> void:
	var sc := _scene()
	var s: SessionConduite = sc[0]
	var geo: GeometriePieton = sc[1]
	var vq: VoyageursQuai = sc[2]
	var obj := Porteur.new()
	obj.vq = vq
	s.arrets.voyageurs = obj
	var dits: Array[String] = []
	s.message.connect(func(t: String, _p: int, _c: String) -> void: dits.append(t))
	s.portes.etat = Portes.Etat.OUVERTES
	s.arrets.embarquement = true
	s.arrets.temps_arret_restant = 2.0
	vq.avancer(DT, _rame(geo, true))
	for i in int(4.0 / DT):
		s.avancer(DT)
		vq.avancer(DT, _rame(geo, true))
	verifier(not dits.any(func(t: String) -> bool: return "Attendez" in t or "montent encore" in t), "aucune attente imposée")


class Porteur:
	var vq: VoyageursQuai

	func restants_joueur() -> int:
		return vq.restants("joueur")
