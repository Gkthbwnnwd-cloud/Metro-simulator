extends "res://tests/test_case.gd"
## Rames du trafic (demande 3) : arrêt en station des rames de l'autre sens (séquence des
## portes, durée selon l'heure), intervalles et types de rames selon l'heure (hors service,
## travaux de nuit), état public pour le son et la vue à pied, rames visibles (portes
## animées, girouette « HORS SERVICE », gyrophares), coupure du courant.

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _trafic(l: LineData = null) -> Trafic:
	if l == null:
		l = Fab.ligne()
	var t := Trafic.new(l, Signalisation.creer(l), Fab.spec())
	t.rng.seed = 3
	t.voies_actives = {1: false, -1: false}
	return t


## Une rame de l'autre sens (voie 2) arrive, s'arrête au repère, ouvre ses portes du bon
## côté, échange les voyageurs, sonne, ferme et repart : phases dans l'ordre.
func test_rame_d_en_face_s_arrete_et_ouvre_ses_portes() -> void:
	var t := _trafic()
	t.heure_h = 12.0
	var r := t.ajouter_rame(-1, 1700.0)
	var phases: Array[String] = []
	var t_ouvertes := 0.0
	var max_ouverture := 0.0
	var pendant_roule_ok := true
	for i in 60 * 150:
		t.avancer(1.0 / 60.0, {})
		if phases.is_empty() or phases[phases.size() - 1] != r.phase_portes:
			phases.append(r.phase_portes)
		if r.phase_portes == "ouvertes":
			t_ouvertes += 1.0 / 60.0
		max_ouverture = maxf(max_ouverture, r.ouverture_portes)
		if r.etat == RameTrafic.Etat.ROULE and r.ouverture_portes > 0.0:
			pendant_roule_ok = false
		if r.stations_desservies.has("Bravo") and r.etat == RameTrafic.Etat.ROULE:
			break
	verifier(r.stations_desservies.has("Bravo"), "Bravo desservie puis départ (phases : %s)" % [phases])
	var attendu: Array[String] = ["fermees", "deverrouillage", "ouverture", "ouvertes", "sonnerie", "fermeture", "depart", "fermees"]
	verifier_egal(phases, attendu, "séquence des portes dans l'ordre")
	verifier_proche(max_ouverture, 1.0, 0.001, "portes grandes ouvertes")
	verifier(pendant_roule_ok, "jamais de porte ouverte en roulant")
	verifier_proche(t_ouvertes, RameTrafic.temps_echange_s(12.0, "b"), 0.2, "échange des voyageurs : 20 s à midi")
	verifier_egal(r.cote_portes, "gauche", "Bravo : quai central, portes à gauche")


func test_duree_d_echange_selon_l_heure() -> void:
	verifier_egal(RameTrafic.temps_echange_s(8.0), 30.0, "pointe : 30 s")
	verifier_egal(RameTrafic.temps_echange_s(12.0), 20.0, "journée : 20 s")
	verifier_egal(RameTrafic.temps_echange_s(23.0), 15.0, "soir : 15 s")
	verifier_egal(RameTrafic.temps_echange_s(8.0, "nation"), 39.0, "grande station en pointe : × 1,3")
	verifier(RameTrafic.temps_echange_s(8.0, "bercy") > RameTrafic.temps_echange_s(8.0, "dugommier"), "Bercy plus long que Dugommier")


func test_intervalles_affines() -> void:
	verifier_egal(Trafic.intervalle_s(7.6), 120.0, "pointe RATP dès 7 h 30")
	verifier_egal(Trafic.intervalle_s(7.2), 240.0, "avant 7 h 30 : 4 min")
	verifier_egal(Trafic.intervalle_s(16.6), 120.0, "pointe du soir dès 16 h 30")
	verifier_egal(Trafic.intervalle_s(22.5), 480.0, "extrême soirée : 8 min")
	verifier_egal(Trafic.intervalle_s(0.8), 600.0, "fin de service : 10 min")
	verifier(Trafic.service_voyageurs(1.0), "1 h : derniers métros")
	verifier(not Trafic.service_voyageurs(3.0), "3 h : plus de voyageurs")
	verifier(Trafic.service_voyageurs(5.6), "5 h 36 : service")


func test_types_de_rames_selon_l_heure() -> void:
	verifier_egal(Trafic.type_entree(3.0, 0.9), "travaux", "3 h : trains de travaux")
	verifier_egal(Trafic.type_entree(5.2, 0.9), "hors_service", "5 h 12 : sorties de l'atelier")
	verifier_egal(Trafic.type_entree(12.0, 0.0), "voyageurs", "midi : voyageurs")
	verifier_egal(Trafic.type_entree(9.7, 0.1), "hors_service", "fin de pointe : rentrée au garage")
	verifier_egal(Trafic.type_entree(9.7, 0.9), "voyageurs", "fin de pointe : la plupart restent en service")
	verifier_egal(Trafic.intervalle_entree_s(3.0), 1200.0, "nuit : un train de travaux toutes les 20 min")


## Rame hors service : ne s'arrête dans aucune station, traverse les quais à 40 km/h au plus.
func test_hors_service_ne_s_arrete_pas() -> void:
	var t := _trafic()
	var r := t.ajouter_rame(1, 100.0, "hors_service")
	verifier(r.arrets.is_empty(), "aucun arrêt à desservir")
	var vmax_quai := 0.0
	for i in 60 * 200:
		t.avancer(1.0 / 60.0, {})
		verifier(r.etat != RameTrafic.Etat.QUAI, "jamais à quai")
		if absf(r.pk_tete() - 1200.0) < 40.0:
			vmax_quai = maxf(vmax_quai, r.vitesse_kmh())
		if r.pk_tete() > 1400.0:
			break
	verifier(r.pk_tete() > 1400.0, "la rame a traversé Bravo sans s'arrêter")
	verifier(vmax_quai <= RameTrafic.KMH_HS_EN_STATION + 1.0, "traversée du quai à %d km/h" % int(vmax_quai))
	verifier(r.etat_public()["hors_service"], "état public : hors service")
	verifier(not r.etat_public()["voyageurs"], "état public : sans voyageurs")


## Sur la vraie ligne 6, les rames hors service de la voie 1 rentrent à l'atelier d'Italie par
## le raccordement de la ligne 5 (entre Place d'Italie et Corvisart).
func test_hors_service_rentre_a_l_atelier_d_italie() -> void:
	var l := LineData.charger("res://data/lines/M6.json")
	var t := Trafic.new(l, Signalisation.creer(l), Fab.spec())
	t.voies_actives = {1: false, -1: false}
	var r := t.ajouter_rame(1, 4500.0, "hors_service")
	verifier_proche(r.pk_sortie, Trafic.PK_ATELIER_ITALIE, 0.1, "sortie au raccordement de l'atelier")
	var trouve := false
	for a in (JSON.parse_string(FileAccess.get_file_as_string("res://data/lines/M6.json")) as Dictionary)["aiguillages"]:
		if absf(float(a["pk"]) - Trafic.PK_ATELIER_ITALIE) < 20.0:
			trouve = true
	verifier(trouve, "le pk de l'atelier correspond à une aiguille OSM de M6.json")
	var retiree := [false]
	t.rame_retiree.connect(func(_x): retiree[0] = true)
	for i in 30 * 240:
		t.avancer(1.0 / 30.0, {})
		if retiree[0]:
			break
	verifier(retiree[0], "la rame quitte la ligne à l'atelier")
	verifier(t.rames.is_empty(), "plus de rame sur la voie")
	var r2 := t.ajouter_rame(-1, 4500.0, "hors_service")
	verifier(is_nan(r2.pk_sortie), "voie 2 : la rame rentre au garage de Nation (bout de ligne)")


func test_train_de_travaux_roule_lentement() -> void:
	var t := _trafic()
	var r := t.ajouter_rame(1, 100.0, "travaux")
	var vmax := 0.0
	for i in 60 * 120:
		t.avancer(1.0 / 60.0, {})
		vmax = maxf(vmax, r.vitesse_kmh())
	verifier(vmax <= RameTrafic.KMH_TRAVAUX + 1.0, "30 km/h au plus (%.1f)" % vmax)
	verifier(vmax > 20.0, "il avance quand même")
	verifier(r.arrets.is_empty() and r.etat_public()["travaux"], "train de travaux sans arrêt")


## Entrées de nuit : après la fin du service, seulement des trains de travaux.
func test_nuit_seulement_des_trains_de_travaux() -> void:
	var t := _trafic()
	t.voies_actives = {1: true, -1: true}
	t.heure_h = 2.5
	var types: Array[String] = []
	t.rame_ajoutee.connect(func(r): types.append(r.type))
	for i in 30 * 1500:
		t.avancer(1.0 / 30.0, {})
	verifier(not types.is_empty(), "des trains entrent la nuit")
	verifier(types.all(func(x): return x == "travaux"), "seulement des trains de travaux : %s" % [types])


## État public lu par le son et la vue à pied (contrat docs/contrats/trafic.md).
func test_etat_public_documente() -> void:
	var t := _trafic()
	t.ajouter_rame(-1, 1700.0)
	var e: Dictionary = t.etat_rames()[0]
	for cle in ["id", "type", "sens", "voie", "pk_tete", "pk_queue", "longueur", "vitesse_ms", "vitesse_kmh",
			"etat", "a_quai", "station", "portes", "portes_ouvertes", "ouverture_portes", "cote_portes",
			"hors_service", "travaux", "voyageurs", "phares", "feux_arriere"]:
		verifier(e.has(cle), "clé %s" % cle)
	var doc := FileAccess.get_file_as_string("res://docs/contrats/trafic.md")
	verifier(doc.contains("ouverture_portes") and doc.contains("etat_rames"), "documenté dans le contrat")


func test_coupure_de_courant_immobilise_les_rames() -> void:
	var t := _trafic()
	var r := t.ajouter_rame(1, 100.0)
	for i in 60 * 20:
		t.avancer(1.0 / 60.0, {})
	verifier(r.dyn.vitesse > 5.0, "la rame roule")
	t.couper_courant(true)
	for i in 60 * 30:
		t.avancer(1.0 / 60.0, {})
	verifier(r.dyn.est_arrete(), "courant coupé : la rame s'arrête")
	var pk := r.pk_tete()
	for i in 60 * 10:
		t.avancer(1.0 / 60.0, {})
	verifier_proche(r.pk_tete(), pk, 0.01, "et ne repart pas")
	t.couper_courant(false)
	for i in 60 * 20:
		t.avancer(1.0 / 60.0, {})
	verifier(r.pk_tete() > pk + 5.0, "courant rétabli : elle repart")


## Rames visibles : portes ouvertes affichées côté quai, girouette, gyrophares.
func test_rame_exterieure_portes_et_types() -> void:
	verifier_egal(RameExterieure.pas_ouverture(0.0), 0, "fermées : rien")
	verifier_egal(RameExterieure.pas_ouverture(0.1), 1, "début d'ouverture visible")
	verifier_egal(RameExterieure.pas_ouverture(1.0), RameExterieure.PAS_OUVERTURE, "grandes ouvertes")
	var l := Fab.ligne()
	var v := RameExterieure.new("idfm")
	v.placer(l, 1240.0, -1)
	verifier(not v.portes_visibles(), "portes fermées : pas d'ouverture dessinée")
	v.regler_portes(0.6, "gauche")
	v.placer(l, 1240.0, -1)
	verifier(v.portes_visibles(), "portes ouvertes dessinées")
	var m := RameExterieure.maillage("portes_4_gauche", 1.0, "idfm")
	var g := RameExterieure.maillage("portes_4_droite", 1.0, "idfm")
	var xg := m.get_aabb().get_center().x
	var xd := g.get_aabb().get_center().x
	verifier(xg < -1.0 and xd > 1.0, "côté gauche en -X, côté droit en +X (%.2f / %.2f)" % [xg, xd])
	var hs := RameExterieure.new("vert", "hors_service")
	verifier_egal(hs.nb_girouettes(), 2, "girouette HORS SERVICE à l'avant et à l'arrière")
	hs.regler_portes(1.0, "droite")
	hs.placer(l, 1240.0, 1)
	verifier(not hs.portes_visibles(), "rame hors service : portes jamais ouvertes")
	var tr := RameExterieure.new("vert", "travaux")
	verifier_egal(tr.nb_gyrophares(), 2, "deux gyrophares")
	verifier(RameExterieure.GYRO_HZ < Signalisation.CLIGNOTEMENT_MAX_HZ, "clignotement sous 3 Hz")
	for x in [v, hs, tr]:
		x.free()
