extends "res://tests/test_case.gd"
## Bruits des rails (demande du joueur, 12/2026) : roulement et joints au premier plan et
## audibles sur un haut-parleur d'iPhone, rythme / hauteur / force selon la vitesse,
## survitesse (grondement, vibrations), courbes, aiguilles, lieux, polyphonie.
##
## Niveau « téléphone » d'un lecteur = volume_db réglé par le directeur + niveau du fichier dans
## la bande 300 Hz - 5 kHz (manifeste : niveau_tel_dbfs, RMS pour une boucle, pointe sur 25 ms
## pour un choc). Mesures hors ligne détaillées : docs/ligne6/recherche_son.md.

const LIEUX := {"tunnel": ["tunnel", "tunnel", false], "station": ["station", "tunnel", false],
	"viaduc": ["air_libre", "viaduc", false], "tranchee": ["air_libre", "tranchee", false]}
const ROULEMENT := ["roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
	"roulement_pneus_grave", "roues_guidage"]
const MOTEURS := ["moteur_traction", "moteur_traction_haut", "freinage_electrique", "compresseur"]
const AMBIANCES := ["ambiance_quai", "ambiance_tunnel", "ambiance_viaduc", "vent_tunnel", "ventilation_cabine"]


## Directeur en lecture simulée : un son ponctuel « joue » pendant sa durée réelle.
class DirecteurMesure extends AudioDirector:
	var t := 0.0
	var lances: Array = []   # [t, fichier, volume_db, hauteur]

	func _joue(l: AudioStreamPlayer) -> bool:
		if l.has_meta("fin"):
			return t < float(l.get_meta("fin"))
		return super._joue(l)

	func _lancer(l: AudioStreamPlayer) -> void:
		super._lancer(l)
		if str(l.name).begins_with("Ponctuel") and l.stream != null:
			l.set_meta("fin", t + l.stream.get_length() / maxf(0.1, l.pitch_scale))
			lances.append([t, l.stream.resource_path.get_file().get_basename(), l.volume_db, l.pitch_scale])


func _directeur(lieu: String, aiguilles: Array = []) -> DirecteurMesure:
	var d := DirecteurMesure.new()
	d.simulation = true
	d._ready()
	var z: Array = LIEUX[lieu]
	d.regler_contexte({"pk": 0.0, "section": z[1], "station_aerienne": z[2], "rames": [], "aiguilles": aiguilles})
	return d


## Fait rouler la rame `duree` s à vitesse constante ; renvoie le directeur (à libérer).
func _rouler(lieu: String, kmh: float, duree: float, rayon := 0.0, limite := 70.0,
		aiguilles: Array = [], pk0 := 0.0) -> DirecteurMesure:
	var d := _directeur(lieu, aiguilles)
	var z: Array = LIEUX[lieu]
	var dt := 1.0 / 60.0
	var pk := pk0
	for i in int(duree * 60.0):
		d.t = i * dt
		d._contexte["pk"] = pk
		d.mettre_a_jour({"vitesse_ms": kmh / 3.6, "effort_traction": 0.4, "effort_frein": 0.0,
			"urgence": false, "zone": z[0], "rayon_courbe_m": rayon, "arret": false,
			"limite_kmh": limite}, dt)
		d._process(dt)
		pk += kmh / 3.6 * dt
	return d


func _tel(d: AudioDirector, fichier: String) -> float:
	return float(d._info(fichier).get("niveau_tel_dbfs", -120.0))


## Niveau « téléphone » (dB) d'un groupe de boucles : somme des puissances des lecteurs actifs.
func _niveau_boucles(d: AudioDirector, couches: Array) -> float:
	var p := 0.0
	for c in d.get_children():
		if c is AudioStreamPlayer and str(c.name).begins_with("Boucle_") and d._joue(c):
			var f := str(c.name).substr(7)
			if couches.has(f) or couches.any(func(x): return f.begins_with(str(x) + "_")):
				p += db_to_linear(2.0 * (c.volume_db + _tel(d, f))) # puissance
	return 0.5 * linear_to_db(p) if p > 0.0 else -120.0


## Pointe « téléphone » (dB) des chocs lancés dont le nom commence par `prefixe`.
func _niveau_chocs(d: DirecteurMesure, prefixe: String) -> float:
	var m := -120.0
	for l in d.lances:
		if str(l[1]).begins_with(prefixe):
			m = maxf(m, float(l[2]) + _tel(d, str(l[1])))
	return m


func test_chocs_dans_la_bande_du_telephone() -> void:
	var d := AudioDirector.new()
	d._charger_manifeste()
	for lieu in AudioDirector.POIDS_LIEUX:
		for nom in ["joint_piste", "aiguille_choc"]:
			var f := AudioDirector.nom_ponctuel(nom, str(lieu))
			verifier(_tel(d, f) > -20.0, "%s : choc présent entre 300 Hz et 5 kHz (%.1f dBFS)" % [f, _tel(d, f)])
	verifier(_tel(d, "vibration_viaduc") > -30.0, "tablier du viaduc audible sur un téléphone (%.1f dBFS)" % _tel(d, "vibration_viaduc"))
	verifier(_tel(d, "grondement_survitesse") > -30.0, "grondement de survitesse audible sur un téléphone")
	d.free()


func test_joints_au_dessus_du_roulement_moteurs_et_ambiance() -> void:
	for lieu in LIEUX:
		for kmh in [10.0, 30.0, 50.0, 70.0, 85.0]:
			var d := _rouler(str(lieu), kmh, maxf(5.0, 2.5 * MixageRame.intervalle_joints(kmh)))
			var joint := _niveau_chocs(d, "joint_piste")
			var roul := _niveau_boucles(d, ROULEMENT)
			var mot := _niveau_boucles(d, MOTEURS)
			var amb := _niveau_boucles(d, AMBIANCES)
			verifier(joint - roul >= 3.0, "%s %d km/h : joints au-dessus du roulement (%+.1f dB)" % [lieu, kmh, joint - roul])
			verifier(joint - mot >= 6.0, "%s %d km/h : joints au-dessus des moteurs (%+.1f dB)" % [lieu, kmh, joint - mot])
			verifier(joint - amb >= 6.0, "%s %d km/h : joints au-dessus de l'ambiance (%+.1f dB)" % [lieu, kmh, joint - amb])
			if kmh >= 30.0:
				verifier(roul - mot >= 3.0, "%s %d km/h : roulement au-dessus des moteurs (%+.1f dB)" % [lieu, kmh, roul - mot])
				verifier(roul - amb >= 3.0, "%s %d km/h : roulement au-dessus de l'ambiance (%+.1f dB)" % [lieu, kmh, roul - amb])
			d.free()


func test_roulement_et_joints_montent_avec_la_vitesse() -> void:
	var prec_r := -200.0
	var prec_j := -200.0
	for kmh in [10.0, 30.0, 50.0, 70.0]:
		var d := _rouler("tunnel", kmh, maxf(5.0, 2.5 * MixageRame.intervalle_joints(kmh)))
		var r := _niveau_boucles(d, ROULEMENT)
		var j := _niveau_chocs(d, "joint_piste")
		verifier(r > prec_r + 1.5, "%d km/h : roulement plus fort (%.1f dB)" % [kmh, r])
		verifier(j > prec_j + 1.5, "%d km/h : joints plus forts (%.1f dB)" % [kmh, j])
		prec_r = r
		prec_j = j
		d.free()
	var lent := _rouler("tunnel", 10.0, 5.0)
	var vite := _rouler("tunnel", 70.0, 5.0)
	verifier(_niveau_boucles(vite, ROULEMENT) - _niveau_boucles(lent, ROULEMENT) >= 15.0,
		"10 → 70 km/h : le roulement monte d'au moins 15 dB")
	lent.free()
	vite.free()


func test_rythme_et_hauteur_des_joints() -> void:
	# Rythme : un joint tous les 15 m ; motif 2 essieux (2 m) puis bogie suivant (10 m).
	verifier_proche(MixageRame.intervalle_joints(10.0), 5.4, 0.01, "10 km/h : un joint toutes les 5,4 s (espacés)")
	verifier_proche(MixageRame.intervalle_joints(70.0), 15.0 / (70.0 / 3.6), 0.001, "70 km/h : 1,3 par seconde")
	var d := _rouler("tunnel", 54.0, 4.0)
	var t_joints: Array = []
	var hauteurs: Array = []
	for l in d.lances:
		if str(l[1]).begins_with("joint_piste"):
			t_joints.append(float(l[0]))
			hauteurs.append(float(l[3]))
	verifier(t_joints.size() >= 8, "54 km/h, 4 s : au moins 2 joints × 4 chocs (%d)" % t_joints.size())
	if t_joints.size() >= 5:
		# 54 km/h = 15 m/s : essieu 2 à 0,133 s, bogie suivant à 0,667 s, joint suivant à 1 s.
		verifier_proche(t_joints[1] - t_joints[0], 2.0 / 15.0, 0.02, "2e essieu du bogie 2 m plus loin")
		verifier_proche(t_joints[2] - t_joints[0], 10.0 / 15.0, 0.02, "bogie suivant 10 m plus loin")
		verifier_proche(t_joints[4] - t_joints[0], 1.0, 0.02, "joint suivant 15 m plus loin")
	d.free()
	verifier(MixageRame.hauteur_joint(70.0) - MixageRame.hauteur_joint(10.0) >= 0.4, "plus vite = choc nettement plus aigu")
	verifier(MixageRame.force_joint(10.0) <= 0.35, "10 km/h : joints doux")
	verifier(MixageRame.force_joint(70.0) >= 0.95, "70 km/h : joints forts")
	verifier(MixageRame.hauteur_joint(85.0) > MixageRame.hauteur_joint(70.0), "survitesse : encore plus sec")


func test_survitesse_grondement_et_vibrations() -> void:
	var sous := _rouler("tunnel", 68.0, 3.0)
	var sur := _rouler("tunnel", 86.0, 3.0)
	verifier(sous._mixage.survitesse == 0.0, "sous la limite : pas de survitesse")
	verifier(sur._mixage.survitesse > 0.95, "16 km/h au-dessus de la limite : survitesse pleine")
	verifier(_niveau_boucles(sous, ["grondement_survitesse"]) < -100.0, "sous la limite : pas de grondement")
	var g := _niveau_boucles(sur, ["grondement_survitesse"])
	var r := _niveau_boucles(sur, ROULEMENT)
	verifier(g > r - 3.0, "survitesse : grondement aussi fort que le roulement (%+.1f dB)" % (g - r))
	verifier(_niveau_boucles(sur, ROULEMENT + ["grondement_survitesse"]) - _niveau_boucles(sous, ROULEMENT) >= 3.0,
		"survitesse : le bruit total monte nettement")
	sous.free()
	sur.free()
	# Limite plus basse (zone à 30 km/h) : la survitesse se déclenche aussi à 45 km/h.
	var zone := _rouler("tunnel", 45.0, 2.0, 0.0, 30.0)
	verifier(zone._mixage.survitesse > 0.95, "45 km/h dans une zone à 30 : survitesse")
	zone.free()
	# Vue : léger tremblement, très faible.
	verifier_egal(CameraCabine.facteur_survitesse(60.0, 70.0), 0.0, "vue : rien sous la limite")
	verifier(CameraCabine.facteur_survitesse(86.0, 70.0) > 0.95, "vue : tremblement en survitesse")
	var m := 0.0
	var saut := 0.0
	var prec := {}
	var avec := 0.0
	for i in 1200:
		var s := CameraCabine.secousses_cabine(i / 60.0, 86.0 / 3.6, 0.0, 0.0, 0.0, 1.0)
		var s0 := CameraCabine.secousses_cabine(i / 60.0, 86.0 / 3.6, 0.0, 0.0, 0.0, 0.0)
		m = maxf(m, absf(float(s["vertical"])) + absf(float(s["lateral"])))
		avec = maxf(avec, absf(float(s["vertical"]) - float(s0["vertical"])))
		if not prec.is_empty():
			saut = maxf(saut, absf(float(s["lateral"]) - float(prec["lateral"])) + absf(float(s["vertical"]) - float(prec["vertical"])))
		prec = s
	verifier(avec > 0.0003, "survitesse : la vue tremble un peu (%.4f m)" % avec)
	verifier(m <= 0.0045, "survitesse : tremblement très faible (%.4f m)" % m)
	verifier(saut <= 0.001, "survitesse : pas de saut d'image (%.5f m)" % saut)


func test_courbes_crissement_selon_rayon_et_vitesse() -> void:
	var droit := _rouler("tunnel", 40.0, 2.0, 0.0)
	var large := _rouler("tunnel", 40.0, 2.0, 300.0)
	var serre := _rouler("tunnel", 40.0, 2.0, 79.0)
	var trop := _rouler("tunnel", 60.0, 2.0, 79.0, 70.0)
	var c_droit := _niveau_boucles(droit, ["crissement_courbe"])
	var c_large := _niveau_boucles(large, ["crissement_courbe"])
	var c_serre := _niveau_boucles(serre, ["crissement_courbe"])
	var c_trop := _niveau_boucles(trop, ["crissement_courbe"])
	verifier(c_droit < -100.0, "ligne droite : pas de crissement")
	verifier(c_serre > c_large + 3.0, "rayon de 79 m plus fort que 300 m (%.1f / %.1f dB)" % [c_serre, c_large])
	verifier(c_trop > c_serre + 3.0, "courbe prise trop vite : grincements plus forts (%.1f dB)" % c_trop)
	verifier(c_trop > _niveau_boucles(trop, ROULEMENT) - 3.0, "trop vite en courbe : grincement au niveau du roulement")
	verifier(float(trop._hauteur_cible["crissement_courbe"]) > float(serre._hauteur_cible["crissement_courbe"]),
		"trop vite en courbe : plus aigu")
	for d in [droit, large, serre, trop]:
		d.free()


func test_aiguilles_bien_audibles() -> void:
	for kmh in [15.0, 30.0, 60.0, 85.0]:
		var aig := [{"pk": 100.0, "pk_coeur": 125.0}]
		var d := _rouler("tunnel", kmh, 160.0 / (kmh / 3.6), 0.0, 70.0, aig, 0.0)
		var chocs := d.lances.filter(func(l): return str(l[1]).begins_with("aiguille_choc"))
		verifier(chocs.size() >= 4, "%d km/h : chocs aux lames et au cœur (%d)" % [kmh, chocs.size()])
		var a := _niveau_chocs(d, "aiguille_choc")
		var r := _niveau_boucles(d, ROULEMENT)
		verifier(a - r >= 4.0, "%d km/h : choc métallique au-dessus du roulement (%+.1f dB)" % [kmh, a - r])
		verifier(d.lances.any(func(l): return str(l[1]) == "frotteur_rampe"), "%d km/h : frotteur qui quitte la barre" % kmh)
		d.free()


func test_lieux_changent_nettement() -> void:
	var t := _rouler("tunnel", 50.0, 4.0)
	var s := _rouler("station", 50.0, 4.0)
	var v := _rouler("viaduc", 50.0, 4.0)
	var r := _rouler("tranchee", 50.0, 4.0)
	verifier(_niveau_boucles(t, ["ambiance_tunnel"]) > _niveau_boucles(t, ["ambiance_viaduc"]) + 20.0, "tunnel : souffle du tunnel")
	verifier(_niveau_boucles(s, ["ambiance_quai"]) > -60.0, "station : ambiance du quai")
	verifier(_niveau_boucles(v, ["vibration_viaduc"]) > _niveau_boucles(v, ROULEMENT) - 10.0, "viaduc : tablier métallique audible")
	verifier(_niveau_boucles(t, ["vibration_viaduc"]) < -100.0, "tunnel : pas de tablier")
	verifier(_niveau_boucles(t, ROULEMENT) > _niveau_boucles(v, ROULEMENT) + 3.0, "tunnel plus résonnant que le viaduc ouvert")
	var noms := {}
	for d in [t, s, v, r]:
		for l in d.lances:
			if str(l[1]).begins_with("joint_piste"):
				noms[str(l[1])] = true
	for n in ["joint_piste_tunnel", "joint_piste_station", "joint_piste_viaduc", "joint_piste_tranchee"]:
		verifier(noms.has(n), "joint dans la version du lieu : %s" % n)
	for d in [t, s, v, r]:
		d.free()


func test_polyphonie_bornee_sans_sauter_un_joint() -> void:
	# 20 s à 90 km/h avec deux aiguilles : chaque choc demandé est joué, polyphonie bornée.
	var aig := [{"pk": 200.0, "pk_coeur": 225.0}, {"pk": 300.0, "pk_coeur": 320.0}]
	var d := _directeur("station", aig)
	var dt := 1.0 / 60.0
	var pk := 0.0
	var demandes := 0
	var max_actifs := 0
	for i in int(20.0 * 60.0):
		d.t = i * dt
		d._contexte["pk"] = pk
		d.mettre_a_jour({"vitesse_ms": 25.0, "effort_traction": 0.4, "zone": "station", "limite_kmh": 70.0}, dt)
		for ev in d._mixage.evenements:
			if str(ev[0]) in ["joint_piste", "aiguille_choc"]:
				demandes += 1
		d._process(dt)
		max_actifs = maxi(max_actifs, d.nb_sons_actifs())
		pk += 25.0 * dt
	for i in 120: # chocs différés (essieux, bogie suivant) encore à jouer
		d.t += dt
		d._process(dt)
	var joues := d.lances.filter(func(l): return AudioDirector.est_choc_voie(str(l[1]))).size()
	verifier_egal(joues, demandes, "aucun joint ni choc d'aiguille sauté (%d / %d)" % [joues, demandes])
	verifier(max_actifs <= AudioDirector.MAX_SONS_SIMULTANES, "polyphonie bornée (%d sons au plus)" % max_actifs)
	d.free()


## Vrais sons de la voie (12/2026) : courts extraits mono à 32 kHz ; chargés à la bonne durée,
## boucles bouclées à l'échantillon près dans la fréquence du fichier, provenance réelle.
func test_vrais_sons_de_la_voie_a_32_khz() -> void:
	var d := AudioDirector.new()
	d._charger_manifeste()
	var origines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sons/sources_sons.json"))
	var noms := ["crissement_courbe", "roulement_fer", "compresseur"]
	for lieu in ["tunnel", "station", "air_libre", "viaduc", "tranchee"]:
		noms.append("joint_piste_" + lieu)
	for lieu in ["tunnel", "station", "air_libre"]:
		noms.append("aiguille_choc_" + lieu)
	for n in noms:
		var info: Dictionary = d._info(n)
		verifier_egal(int(info.get("frequence", 0)), 32000, "%s : 32 kHz" % n)
		verifier_egal(str(origines[n + ".wav"]["type"]), "enregistrement_traite", "%s : vrai enregistrement" % n)
		var flux := d._charger_flux(n) as AudioStreamWAV
		verifier(flux != null, "%s : chargé" % n)
		if flux == null:
			continue
		verifier_egal(flux.mix_rate, 32000, "%s : lu à 32 kHz (pas de changement de hauteur)" % n)
		verifier_proche(flux.get_length(), float(info["duree_s"]), 0.01, "%s : bonne durée" % n)
		if bool(info["boucle"]):
			verifier_egal(flux.loop_end, int(info["echantillons"]), "%s : boucle sur tout le fichier" % n)
	d.free()
