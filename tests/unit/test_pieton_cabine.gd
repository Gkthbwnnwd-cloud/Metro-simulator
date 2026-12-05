extends "res://tests/test_case.gd"
## Piéton : conditions de sortie et d'entrée, cabine verrouillée (la rame ne part pas sans le
## conducteur), joystick, retard compté et signalé, niches de refuge, sièges, vie du quai,
## pause au terminus. Ligne de test : tests/fixtures/fabrique.gd.

const Fab := preload("res://tests/fixtures/fabrique.gd")
const DT := 1.0 / 60.0


func _session_portes_fermees() -> SessionConduite:
	var s: SessionConduite = Fab.session()
	s.portes.etat = Portes.Etat.FERMEES
	s.arrets.embarquement = false
	return s


func test_conditions_de_sortie() -> void:
	# Rien n'empêche de descendre une fois la rame arrêtée (demande du joueur, déc. 2026).
	var s := _session_portes_fermees()
	verifier_egal(ReglesPieton.raison_refus(s), "", "arrêté, portes fermées, frein serré : sortie possible")
	for e in [Portes.Etat.OUVERTES, Portes.Etat.SONNERIE]:
		s.portes.etat = e
		verifier_egal(ReglesPieton.raison_refus(s), "", "portes ouvertes ou en mouvement : sortie possible")
	s.portes.etat = Portes.Etat.FERMEES
	s.dyn.frein_maintien = false
	verifier_egal(ReglesPieton.raison_refus(s), "", "frein desserré (il se serre en sortant) : sortie possible")
	s.dyn.frein_maintien = true
	s.dyn.vitesse = 2.0
	verifier("Arrêtez" in ReglesPieton.raison_refus(s), "en mouvement : refus en une phrase")
	s.dyn.vitesse = 0.0
	s.en_pause = true
	verifier(ReglesPieton.raison_refus(s) != "", "pause : refus")


## La cabine verrouillée (cabine_active faux, comme BranchementPieton.sortir) : même avec le
## manipulateur en traction, la rame ne bouge pas.
func test_rame_ne_part_pas_sans_le_conducteur() -> void:
	var s := _session_portes_fermees()
	s.cabine_active = false
	s.placer_cran(Manipulateur.index_de("T4"))
	Fab.avancer(s, 5.0)
	verifier_proche(s.dyn.vitesse, 0.0, 0.001, "cabine verrouillée : aucune traction")
	s.cabine_active = true
	Fab.avancer(s, 3.0)
	verifier(s.dyn.vitesse > 0.5, "de retour en cabine, la rame repart")


func test_joystick() -> void:
	var j := Joystick.new()
	j.size = Vector2(160, 160)
	j.toucher_debut(Vector2(80, 80))
	verifier_egal(j.valeur, Vector2.ZERO, "centre : zone morte")
	j.toucher_glisse(Vector2(80, 0))
	verifier(j.valeur.y > 0.95 and absf(j.valeur.x) < 0.05, "pousser vers le haut = avancer (%s)" % str(j.valeur))
	j.toucher_glisse(Vector2(160, 80))
	verifier(j.valeur.x > 0.95, "vers la droite = pas de côté à droite")
	j.toucher_glisse(Vector2(80, 300))
	verifier(j.valeur.length() <= ControleurPieton.POUSSEE_COURSE + 0.0001 and j.valeur.y < -0.95, "valeur bornée (course au bord), recul")
	j.toucher_fin(Vector2(80, 300), true)
	verifier_egal(j.valeur, Vector2.ZERO, "doigt levé : arrêt immédiat")
	j.free()


func test_retard_compte_et_signale() -> void:
	var r := RetardPieton.new()
	var radios: Array[String] = []
	var fautes: Array[String] = []
	r.radio.connect(func(t: String) -> void: radios.append(t))
	r.faute.connect(func(c: String, _t: String) -> void: fautes.append(c))
	r.debut_sortie()
	for i in 600:
		r.avancer(0.1, 5.0, "Bravo") # temps encore permis (pause)
	verifier_proche(r.retard_s, 0.0, 0.001, "pas de retard tant que c'est permis")
	for i in 350:
		r.avancer(0.1, 0.0, "Bravo")
	verifier_proche(r.retard_s, 35.0, 0.2, "35 s de retard")
	verifier_egal(radios.size(), 1, "premier appel du PCC après 30 s")
	verifier("PCC" in radios[0] and "Bravo" in radios[0], "le PCC dit où est la rame : " + radios[0])
	for i in 600:
		r.avancer(0.1, 0.0, "Bravo")
	verifier(radios.size() >= 2, "rappels du PCC")
	verifier("retard" in radios[radios.size() - 1], "le PCC parle du retard")
	verifier_egal(fautes, ["retard_pieton"] as Array[String], "faute au bilan au-delà de 90 s, une seule fois")
	verifier(Bilan.NOMS_ERREURS.has("retard_pieton"), "faute nommée au bilan")


func test_niche_de_refuge_abrite() -> void:
	var s := _session_portes_fermees()
	var geo := GeometriePieton.new(PlanLigne.new(s.trajet))
	geo.rame.regler(620.0, 1, 75.4, 0) # rame du joueur arrêtée en tunnel, voie 1
	var c := ControleurPieton.new(geo)
	var courant := CourantTraction.new()
	courant.coupe = true
	var d := DangersPieton.new(courant)
	d.mode = "realiste"
	var causes: Array[String] = []
	d.accident.connect(func(cause: String, _t: String, _x: String) -> void: causes.append(cause))
	var n := NichesRefuge.la_plus_proche(geo, 655.0)
	verifier(not n.is_empty(), "une niche dans le tunnel")
	verifier_proche(float(n["pk"]), 662.5, 0.01, "niche tous les 50 m")
	var cote := int(n["cote"])
	# Contre le piédroit sans niche : la rame passe et percute.
	c.placer(680.0, float(cote) * 2.9)
	verifier(not geo.bloque_par_mur(680.0, float(cote) * 2.9, ControleurPieton.RAYON), "contre le mur")
	var rame := {"sens": cote, "pk_tete": 680.0 + float(cote) * 5.0, "longueur": 75.4, "vitesse": 8.0}
	d.surveiller(c, DT, [rame])
	verifier_egal(",".join(causes), "rame", "pas de place entre la rame et le mur")
	# Dans la niche : on y entre (le mur recule) et la rame passe sans toucher.
	d.reinitialiser()
	causes.clear()
	c.placer(662.5, float(cote) * 2.9)
	verifier(not NichesRefuge.abrite(geo, c.pk, c.x), "devant la niche, pas encore abrité")
	var cap_vers_mur := geo.ligne.droite(662.5) * float(cote)
	c.cap = atan2(-cap_vers_mur.x, -cap_vers_mur.z)
	for i in 90:
		c.marcher(1.0, 0.0, DT)
	verifier(NichesRefuge.abrite(geo, c.pk, c.x), "abrité au fond de la niche (x = %.2f)" % c.x)
	rame["pk_tete"] = 662.5 + float(cote) * 5.0
	d.surveiller(c, DT, [rame])
	verifier(causes.is_empty(), "dans la niche, la rame passe sans danger")
	verifier(d.dans_niche, "niche signalée")


func test_siege_du_quai() -> void:
	var s := _session_portes_fermees()
	var geo := GeometriePieton.new(PlanLigne.new(s.trajet))
	geo.rame.regler(s.trajet.pk_de_r(s.dyn.position), s.trajet.sens, s.trajet.longueur_train, 0)
	var sieges := BancsStation.sieges(geo, 500.0)
	verifier(sieges.size() >= 4, "des sièges sur les quais d'Alpha (%d)" % sieges.size())
	var c := ControleurPieton.new(geo)
	var p: Dictionary = sieges[0]
	c.placer(float(p["pk"]), float(p["x"]))
	var proche := BancsStation.plus_proche(c)
	verifier(float(proche["distance"]) < 0.01, "siège trouvé")
	verifier_egal(str(geo.sol(float(p["pk"]), float(p["x"]))["type"]), "quai", "on s'assoit sur le quai")
	var debout := c.yeux().y
	c.s_asseoir(proche)
	verifier(c.assis, "assis")
	verifier_proche(debout - c.yeux().y, ControleurPieton.HAUTEUR_YEUX - BancsStation.HAUTEUR_YEUX_ASSIS, 0.01, "yeux plus bas")
	verifier_proche(c.marcher(1.0, 0.0, 0.5), 0.0, 0.0001, "assis : on ne marche pas")
	# Regard vers la voie (côté opposé au mur).
	var vers_voie := geo.ligne.droite(c.pk) * float(p["face"])
	verifier(c.avant().dot(vers_voie) > 0.99, "face à la voie")
	c.se_lever()
	verifier(c.marcher(1.0, 0.0, 0.5) > 0.1, "debout, on remarche")


func test_infos_et_souffle_du_quai() -> void:
	var l := Fab.ligne()
	var rames := [{"sens": 1, "pk_tete": 50.0, "longueur": 75.4, "vitesse": 10.0},
		{"sens": -1, "pk_tete": 520.0, "longueur": 75.4, "vitesse": 0.0}]
	var t := VieStation.phrase_infos(l, 12.0 * 3600.0 + 5 * 60, rames, 500.0, "Alpha", 240.0)
	verifier("12 h 05" in t, "heure dite : " + t)
	verifier("Charlie" in t and "Alpha" in t, "les deux directions : " + t)
	verifier("1 minute" in t, "rame à 450 m : environ 1 minute : " + t)
	verifier("approche" in t, "rame à quai de l'autre sens : à l'approche")
	verifier(VieStation.souffle(rames, 300.0) > 0.0, "une rame qui arrive pousse de l'air")
	verifier_proche(VieStation.souffle([rames[1]], 480.0), 0.0, 0.001, "rame arrêtée : pas de souffle")
	verifier(VieStation.souffle(rames, 150.0) > VieStation.souffle(rames, 300.0), "plus fort quand elle est proche")
	var v := VieStation.new()
	var annonces: Array[String] = []
	v.annonce.connect(func(x: String) -> void: annonces.append(x))
	for i in 200:
		v.avancer(1.0, true)
	verifier(annonces.size() >= 2, "annonces de quai de temps en temps")


func test_pause_au_terminus() -> void:
	var p := PauseTerminus.new()
	var radios: Array[String] = []
	var bruits: Array[String] = []
	p.radio.connect(func(t: String) -> void: radios.append(t))
	p.bruit.connect(func(n: String) -> void: bruits.append(n))
	p.commencer(12.0 * 3600.0, 240.0)
	verifier_proche(p.restant, 360.0, 0.01, "battement : 1,5 intervalle")
	verifier("Pause" in p.bandeau(), "temps affiché")
	var d := p.faire("cafe")
	verifier(d > 60.0 and "cafe" in bruits, "café : bruit du distributeur et temps qui passe")
	p.passer(d)
	verifier_proche(p.restant, 360.0 - d, 0.01, "la pause diminue")
	var d2 := p.faire("repas")
	p.passer(d2, true)
	verifier_proche(p.restant, 360.0 - d, 0.01, "repas : relève, la pause ne s'use pas")
	for i in 400:
		p.avancer(1.0)
	verifier_egal(radios.size(), 1, "rappel radio du PCC une minute avant")
	verifier("sonnerie_depart" in bruits, "sonnerie de départ")
	verifier(p.faire("collegues") > 0.0 and p.faire("cahier") > 0.0 and p.faire("toilettes") > 0.0, "autres activités")
