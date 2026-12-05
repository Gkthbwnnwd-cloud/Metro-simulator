extends "res://tests/test_case.gd"
## Test automatique du son (sans haut-parleur) : chaque son demandé par le jeu existe,
## le mélange de la rame reste borné et continu (pas de saut de volume = pas de clic),
## la vitesse s'entend (rails, joints, souffle, crissement), et la polyphonie reste limitée.
## Le limiteur et le lissage de la sortie web sont vérifiés par tests/web/test_son.js.

const PAS_KMH := 0.5
const SAUT_MAX := 0.12 # variation maximale d'une couche pour 0,5 km/h (continuité ; le directeur lisse encore)
## Sons ponctuels joués par la session, la rame, les portes et l'interface.
const PONCTUELS := ["alerte", "bip_repere", "carillon_annonce", "choc", "chuintement_air", "cran",
	"cran_neutre", "frein_fin_arret", "joint_rail", "klaxon", "portes_fermeture",
	"portes_ouverture", "radio_bip", "sonnerie_fermeture", "urgence", "bouton", "test_son"]

var _manifeste: Dictionary = {}


func _info(nom: String) -> Dictionary:
	if _manifeste.is_empty():
		_manifeste = JSON.parse_string(FileAccess.get_file_as_string(AudioDirector.CHEMIN_MANIFESTE))
	for ext in [".wav", ".ogg"]:
		if _manifeste.has(nom + ext):
			return _manifeste[nom + ext]
	return {}


func _existe(nom: String) -> bool:
	var info := _info(nom)
	if info.is_empty():
		return false
	var ext := ".ogg" if _manifeste.has(nom + ".ogg") else ".wav"
	return FileAccess.file_exists(AudioDirector.DOSSIER + nom + ext)


func _mixage() -> MixageRame:
	var refs := {}
	for nom in AudioDirector.COUCHES:
		refs[nom] = float(_info(str(nom)).get("vitesse_ref_kmh", 40.0))
	return MixageRame.new(refs)


func _etat(kmh: float, traction: float, frein: float, rayon: float) -> Dictionary:
	return {"vitesse_ms": kmh / 3.6, "effort_traction": traction, "effort_frein": frein,
		"urgence": false, "rayon_courbe_m": rayon, "arret": kmh < 0.2}


func test_aucun_son_manquant() -> void:
	var manquants: Array = []
	for nom in AudioDirector.COUCHES:
		var n := str(nom)
		var fichiers: Array = [n, n + "_station", n + "_air_libre"] if AudioDirector.COUCHES_LIEU.has(n) else [n]
		for f in fichiers:
			if not _existe(str(f)):
				manquants.append(f)
	for nom in PONCTUELS + AudioDirector.NON_ATTENUES + AudioDirector.SECONDAIRES:
		if not _existe(str(nom)):
			manquants.append(nom)
	verifier(manquants.is_empty(), "sons manquants : %s" % str(manquants))


func test_melange_borne_et_continu() -> void:
	for rayon in [0.0, 150.0, 70.0]:
		for phase in [[1.0, 0.0], [0.0, 1.0], [0.0, 0.0]]:
			var m := _mixage()
			var avant: Dictionary = {}
			var kmh := 0.0
			while kmh <= 95.0:
				var c := m.calculer(_etat(kmh, phase[0], phase[1], rayon), 1.0 / 60.0)
				for nom in c:
					var vol := float(c[nom][0])
					var hauteur := float(c[nom][1])
					verifier_entre(vol, 0.0, 1.0001, "%s à %.1f km/h : volume borné" % [nom, kmh])
					verifier_entre(hauteur, 0.5, 1.7, "%s à %.1f km/h : hauteur bornée" % [nom, kmh])
					if nom != "compresseur" and avant.has(nom):
						var saut := absf(vol - float(avant[nom]))
						if saut > SAUT_MAX:
							verifier(false, "%s saute de %.2f vers %.1f km/h (rayon %d) : risque de clic" % [nom, saut, kmh, int(rayon)])
					avant[nom] = vol
				kmh += PAS_KMH


func test_la_vitesse_s_entend() -> void:
	var m := _mixage()
	var c := m.calculer(_etat(80.0, 0.3, 0.0, 0.0), 1.0 / 60.0)
	verifier(float(c["roues_guidage"][0]) >= 0.9, "80 km/h : rails (roues de guidage) très présents")
	verifier(float(c["vent_tunnel"][0]) >= 0.9, "80 km/h : souffle du tunnel très présent")
	var lent := m.calculer(_etat(20.0, 0.3, 0.0, 0.0), 1.0 / 60.0)
	verifier(float(lent["vent_tunnel"][0]) < 0.1, "20 km/h : presque pas de souffle")
	# Joints : au moins 2 chocs par seconde, forts, à 80 km/h.
	var forces: Array = []
	for i in 60:
		m.calculer(_etat(80.0, 0.3, 0.0, 0.0), 1.0 / 60.0)
		for ev in m.evenements:
			if ev[0] == "joint_piste":
				forces.append(float(ev[1]))
	verifier(forces.size() >= 2, "80 km/h : joints de rail entendus (%d par seconde)" % forces.size())
	verifier(not forces.is_empty() and forces.max() >= 0.8, "80 km/h : joints forts")
	# Courbe de 150 m prise à 60 km/h (trop vite) : crissement fort.
	var courbe := m.calculer(_etat(60.0, 0.0, 0.0, 150.0), 1.0 / 60.0)
	verifier(float(courbe["crissement_courbe"][0]) >= 0.6, "courbe trop vite : crissement fort")


func test_polyphonie_limitee() -> void:
	var m := _mixage()
	var n := 0
	for i in 600: # 10 s à 95 km/h en freinant
		m.calculer(_etat(95.0, 0.0, 0.5, 0.0), 1.0 / 60.0)
		n += m.evenements.size()
	verifier(n <= 10 * 8, "au plus 8 sons ponctuels par seconde (%d en 10 s)" % n)
	verifier(AudioDirector.NB_LECTEURS_PONCTUELS <= 12, "12 lecteurs ponctuels au plus (joints jamais sautés : test_son_rails.gd)")


func test_signaux_de_securite_jamais_coupes() -> void:
	var d := AudioDirector.new()
	verifier(AudioDirector.NON_ATTENUES.has("choc") and AudioDirector.NON_ATTENUES.has("urgence"), "choc et urgence jamais atténués")
	verifier(d._lecteur_libre("joint_rail") == null, "sans lecteur libre, un joint est sauté (pas de coupure)")
	d.free()
