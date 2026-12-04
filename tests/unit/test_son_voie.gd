extends "res://tests/test_case.gd"
## Son de la voie (ligne 6 sur pneus) : couches, volumes par couche, joints au rythme de la
## vitesse, aiguilles, lieux (tunnel, station, viaduc, tranchée…), sons du joueur.

const REGLAGES := preload("res://core/reglages.gd")


func _mixage() -> MixageRame:
	var d := AudioDirector.new()
	d._charger_manifeste()
	var refs := {}
	for nom in AudioDirector.COUCHES:
		refs[nom] = float(d._info(str(nom)).get("vitesse_ref_kmh", 40.0))
	d.free()
	return MixageRame.new(refs)


func _etat(kmh: float, pk: float = NAN) -> Dictionary:
	return {"vitesse_ms": kmh / 3.6, "effort_traction": 0.3, "effort_frein": 0.0, "urgence": false,
		"rayon_courbe_m": 0.0, "arret": kmh < 0.2, "pk": pk}


func test_nouvelles_couches_et_variantes_presentes() -> void:
	var d := AudioDirector.new()
	d._charger_manifeste()
	var manquants: Array = []
	for lieu in AudioDirector.POIDS_LIEUX:
		for nom in ["joint_piste", "aiguille_choc"]:
			var f := AudioDirector.nom_ponctuel(nom, str(lieu))
			if d._charger_flux(f) == null:
				manquants.append(f)
	for f in ["frotteur_rampe", "roulement_fer", "vibration_viaduc", "rame_ext_air_libre",
			"rame_ext_souterrain", "rame_ext_etouffee", "croisement_tunnel", "rame_croisee_viaduc"]:
		if d._charger_flux(f) == null:
			manquants.append(f)
	verifier(manquants.is_empty(), "sons manquants : %s" % str(manquants))
	d.free()


func test_cles_de_volume_par_couche() -> void:
	for cle in ["volume_joints", "volume_courbes", "volume_vent", "volume_freins", "volume_rames_croisees",
			"volume_moteurs", "volume_roulement", "volume_ambiance", "volume_voix", "volume_reperes"]:
		verifier(REGLAGES.DEFAUTS.has(cle), "réglage %s présent" % cle)
		verifier_egal(float(REGLAGES.DEFAUTS.get(cle, 0.0)), 1.0, "%s vaut 1.0 par défaut" % cle)


func test_volumes_par_couche_appliques() -> void:
	var d := AudioDirector.new()
	d.regler_volumes({"volume_joints": 0.0})
	verifier_proche(d._facteur("joint_piste_viaduc"), 0.0, 0.0001, "joints coupés")
	verifier_proche(d._facteur("aiguille_choc_tunnel"), 0.0, 0.0001, "chocs d'aiguille coupés avec les joints")
	verifier_proche(d._facteur("roulement_pneus_moyen"), 1.0, 0.0001, "le roulement reste")
	d.regler_volumes({"volume_joints": 0.5, "volume_roulement": 0.5})
	verifier_proche(d._facteur("joint_piste_tunnel"), 0.25, 0.0001, "joints = roulement × joints")
	d.regler_volumes({"volume_courbes": 0.0, "volume_vent": 0.2, "volume_freins": 0.4,
		"volume_rames_croisees": 1.5, "volume_roulement": 1.0, "volume_ambiance": 1.0})
	verifier_proche(d._facteur("crissement_courbe"), 0.0, 0.0001, "courbes")
	verifier_proche(d._facteur("vent_tunnel"), 0.2, 0.0001, "vent")
	verifier_proche(d._facteur("freinage"), 0.4, 0.0001, "frein mécanique")
	verifier_proche(d._facteur("freinage_electrique"), 0.4, 0.0001, "frein électrique")
	verifier_proche(d._facteur("rame_ext_etouffee"), 1.5, 0.0001, "rames croisées")
	verifier_proche(d._facteur("croisement_tunnel"), 1.5, 0.0001, "croisement en tunnel")
	d.regler_volumes({"volume_rames_croisees": 9.0})
	verifier_proche(d._facteur("rame_ext_air_libre"), AudioDirector.VOLUME_MAX_COUCHE, 0.0001, "volume borné")
	verifier_proche(d._facteur("alerte"), 1.0, 0.0001, "les signaux ne dépendent pas des couches")
	d.free()


## Nombre de joints (1er essieu) en `duree` s à vitesse constante.
func _joints(kmh: float, duree: float) -> Array:
	var m := _mixage()
	var n := 0
	var h := 0.0
	for i in int(duree * 60.0):
		m.calculer(_etat(kmh), 1.0 / 60.0)
		for ev in m.evenements:
			if ev[0] == "joint_piste" and float(ev[3]) == 0.0:
				n += 1
				h = maxf(h, float(ev[2]))
	return [n, h]


func test_joints_au_rythme_de_la_vitesse() -> void:
	var lent := _joints(30.0, 20.0)
	var vite := _joints(60.0, 20.0)
	verifier(int(lent[0]) > 0, "joints entendus à 30 km/h")
	verifier_proche(float(vite[0]) / maxf(1.0, float(lent[0])), 2.0, 0.15, "deux fois plus vite = deux fois plus de joints")
	# 60 km/h, joints tous les 15 m : un toutes les 0,9 s.
	verifier_proche(MixageRame.intervalle_joints(60.0), 0.9, 0.01, "intervalle à 60 km/h")
	verifier(float(vite[1]) > float(lent[1]), "plus vite = choc plus aigu")
	verifier(MixageRame.hauteur_joint(70.0) > MixageRame.hauteur_joint(20.0), "hauteur croissante")


func test_motif_des_bogies() -> void:
	var m := _mixage()
	var vus: Array = []
	for i in 120:
		m.calculer(_etat(40.0), 1.0 / 60.0)
		for ev in m.evenements:
			if ev[0] == "joint_piste":
				vus.append(ev)
		if vus.size() >= 4:
			break
	verifier_egal(vus.size(), 4, "un joint = 4 chocs (2 essieux × 2 bogies)")
	if vus.size() == 4:
		verifier(float(vus[1][3]) > 0.0 and float(vus[2][3]) > float(vus[1][3]), "chocs décalés dans le temps")
		verifier(float(vus[3][1]) < float(vus[0][1]), "bogie arrière plus faible (plus loin de la cabine)")


func test_aiguille_chocs_et_acier() -> void:
	var m := _mixage()
	m.aiguilles = [{"pk": 1000.0, "pk_coeur": 1020.0}]
	var noms: Dictionary = {}
	var fer_max := 0.0
	var pk := 950.0
	var c := {}
	while pk < 1080.0:
		c = m.calculer(_etat(30.0, pk), 1.0 / 60.0)
		fer_max = maxf(fer_max, float(c["roulement_fer"][0]))
		for ev in m.evenements:
			noms[ev[0]] = int(noms.get(ev[0], 0)) + 1
		pk += 30.0 / 3.6 / 60.0
	verifier(int(noms.get("aiguille_choc", 0)) >= 2, "chocs des roues de sécurité sur les lames et le cœur")
	verifier_egal(int(noms.get("frotteur_rampe", 0)), 2, "frotteur : quitte puis retrouve la barre")
	verifier(fer_max > 0.8, "roulement acier sur l'aiguille")
	verifier(float(c["roulement_fer"][0]) < 0.01, "plus d'acier après l'aiguille")


func test_lieux_du_son() -> void:
	verifier_egal(AudioDirector.lieu_du_son("tunnel", "tunnel", false), "tunnel", "tunnel")
	verifier_egal(AudioDirector.lieu_du_son("station", "tunnel", false), "station", "station souterraine")
	verifier_egal(AudioDirector.lieu_du_son("station", "viaduc", true), "station_aerienne", "station aérienne")
	verifier_egal(AudioDirector.lieu_du_son("air_libre", "viaduc", false), "viaduc", "viaduc")
	verifier_egal(AudioDirector.lieu_du_son("air_libre", "pont", false), "viaduc", "pont de Bercy")
	verifier_egal(AudioDirector.lieu_du_son("air_libre", "tranchee", false), "tranchee", "tranchée")
	verifier_egal(AudioDirector.lieu_du_son("viaduc", "", false), "viaduc", "ancien nom de zone")
	verifier_egal(AudioDirector.lieu_du_son("inconnu", "", false), "tunnel", "zone inconnue = tunnel")
	# La station aérienne n'est plus une voûte carrelée : surtout la variante air libre.
	var p: Dictionary = AudioDirector.POIDS_LIEUX["station_aerienne"]
	verifier(float(p.get("air_libre", 0.0)) > float(p.get("station", 0.0)), "station aérienne ouverte")
	verifier(float(AudioDirector.TABLIER_LIEUX.get("viaduc", 0.0)) > 0.5, "tablier du viaduc qui gronde")
	verifier(float(AudioDirector.TABLIER_LIEUX.get("tunnel", 0.0)) == 0.0, "pas de tablier en tunnel")


func test_reverberation_selon_le_lieu() -> void:
	var d := AudioDirector.new()
	d._charger_manifeste()
	var duree := func(lieu: String) -> float:
		return float(d._info(AudioDirector.nom_ponctuel("joint_piste", lieu)).get("duree_s", 0.0))
	verifier(duree.call("tunnel") > duree.call("air_libre") * 2.0, "tunnel : longue résonance")
	verifier(duree.call("station") > duree.call("tunnel"), "voûte de station : traîne la plus longue")
	verifier(duree.call("viaduc") > duree.call("air_libre"), "viaduc : échos sur les immeubles et la Seine")
	verifier(duree.call("tranchee") > duree.call("air_libre"), "tranchée : échos courts des murs")
	verifier(AudioDirector.nom_ponctuel("joint_piste", "viaduc") != AudioDirector.nom_ponctuel("joint_piste", "tunnel"),
		"chaque lieu a sa version")
	verifier_egal(AudioDirector.nom_ponctuel("klaxon", "viaduc"), "klaxon", "autres sons inchangés")
	d.free()


func test_sons_du_joueur_remplacent() -> void:
	var d := AudioDirector.new()
	d._charger_manifeste()
	verifier(d.vient_du_joueur("rame_depart_quai_aerien"), "départ enregistré par le joueur à Quai de la Gare")
	verifier(d.vient_du_joueur("rame_arrivee_quai_aerien"), "arrivée enregistrée par le joueur")
	verifier(d._charger_flux("rame_depart_quai_aerien") != null, "son du joueur chargé")
	verifier(not d.vient_du_joueur("roulement_pneus_moyen"), "sans fichier du joueur, le son du jeu reste")
	verifier_proche(float(d._info("rame_depart_quai_aerien").get("gain_db", 0.0)), -5.0, 0.01, "réglages du joueur lus")
	d.free()
