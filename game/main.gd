extends Node
## Scène principale : reçoit les ordres des menus (page web), lance un trajet,
## fait tourner la simulation à pas fixe, relie monde 3D, son, voix et écran de conduite,
## et sauvegarde automatiquement.

const DOSSIER_LIGNES := "res://data/lines/"
const DOSSIER_RAMES := "res://data/rolling_stock/"
const TRAJETS := "res://data/trajets.json"
const PERIODE_SAUVEGARDE := 5.0

var ligne: LineData
var spec: TrainSpec
var trajets: Dictionary = {}
var session: SessionConduite
var trajet_id := ""
## Options du dernier départ (menu de départ) : station_depart, heure_s, meteo (facultatives).
var options_depart: Dictionary = {}
var ecran: EcranConduite
var monde: Monde
var audio: AudioDirector
var _minuterie_sauvegarde := 0.0
var _minuterie_telemetrie := 0.0
var qualite := QualiteGraphique.new()
var trafic: BranchementTrafic = null
var exploitation: BranchementExploitation = null
var terminus: BranchementTerminus = null
var pieton: BranchementPieton = null # à pied hors de la cabine (docs/contrats/pieton.md)


func _ready() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TRAJETS))
	trajets = d if typeof(d) == TYPE_DICTIONARY else {}
	audio = AudioDirector.new()
	add_child(audio)
	Voix.parole_active.connect(_sur_parole_active)
	Reglages.change.connect(_sur_reglages)
	WebBridge.commande.connect(_sur_commande)
	if not WebBridge.sur_le_web():
		_demarrage_hors_web.call_deferred()


## Sur ordinateur (sans menus HTML) : reprise de la sauvegarde ou premier trajet.
func _demarrage_hors_web() -> void:
	if not _reprendre():
		demarrer(OS.get_environment("METRO_TRAJET") if OS.get_environment("METRO_TRAJET") != "" else "vincennes_saint_mande")


func _sur_commande(c: Dictionary) -> void:
	match str(c.get("type", "")):
		"demarrer":
			Reglages.appliquer(c.get("reglages", {}))
			demarrer(str(c.get("trajet", "vincennes_saint_mande")), _options_de(c))
		"reprendre_sauvegarde":
			Reglages.appliquer(c.get("reglages", {}))
			if not _reprendre():
				demarrer("vincennes_saint_mande")
		"pause":
			_mettre_en_pause(true)
		"continuer":
			_mettre_en_pause(false)
		"reglages":
			Reglages.appliquer(c.get("reglages", {}))
		"recommencer":
			demarrer(trajet_id if trajet_id != "" else "vincennes_saint_mande", options_depart)
		"quitter_vers_menu":
			_sauvegarder()
			_arreter()
		"fin_parole":
			Voix.fin_parole(int(c.get("id", -1)))
		"test_son": # bouton « Tester le son » de la page : un son joué par le moteur du jeu
			audio.jouer("test_son")
		"visibilite":
			if not bool(c.get("visible", true)):
				_mettre_en_pause(true)
		"conduite": # couche VoiceOver de la page (game/commandes_externes.gd)
			CommandesExternes.executer(self, c)
		"essai_vitesse": # essais automatiques seulement (tests/web) : temps accéléré, 1 à 8
			Engine.time_scale = clampf(float(c.get("valeur", 1.0)), 1.0, 8.0)


## Champs facultatifs de la commande « demarrer » (docs/contrats/pont_web.md) ;
## l'ancien format sans ces champs donne {}.
static func _options_de(c: Dictionary) -> Dictionary:
	var o := {}
	if c.get("station_depart") is String and str(c["station_depart"]) != "":
		o["station_depart"] = str(c["station_depart"])
	if c.get("heure_s") is float or c.get("heure_s") is int:
		o["heure_s"] = fposmod(float(c["heure_s"]), 86400.0)
	if c.get("meteo") is String and str(c["meteo"]) != "":
		o["meteo"] = str(c["meteo"])
	if c.get("perturbation") is String and str(c["perturbation"]) != "": # mode de jeu (docs/contrats/trafic.md)
		o["perturbation"] = str(c["perturbation"])
	return o


func demarrer(id: String, options: Dictionary = {}) -> void:
	if not trajets.has(id):
		push_error("Trajet inconnu : " + id)
		return
	_arreter()
	WebBridge.effacer_sauvegarde()
	options_depart = options.duplicate()
	_creer_session(id)
	session.demarrer()


func _reprendre() -> bool:
	var texte := WebBridge.lire_sauvegarde()
	var d: Variant = JSON.parse_string(texte) if texte != "" else null
	if typeof(d) != TYPE_DICTIONARY or not trajets.has(str(d.get("trajet", ""))):
		return false
	_arreter()
	options_depart = {"station_depart": str(d.get("station_depart", ""))}
	if d.has("heure_jeu_s"):
		options_depart["heure_s"] = float(d["heure_jeu_s"])
	if d.has("meteo"):
		options_depart["meteo"] = str(d["meteo"])
	_creer_session(str(d["trajet"]))
	session.depuis_dict(d)
	var a: Dictionary = session.arrets.arret_vise()
	Voix.dire("Partie reprise. Vous roulez à %d kilomètres heure vers %s." % [int(session.vitesse_kmh()), a.get("nom", "la fin du trajet")], 1, "conseil")
	return true


func _creer_session(id: String) -> void:
	trajet_id = id
	# Chaque trajet indique sa ligne (M1, M6…) et sa rame (MP89CC, MP89CC_5…).
	var def: Dictionary = trajets[id]
	ligne = LineData.charger(DOSSIER_LIGNES + str(def.get("ligne", "M1")) + ".json")
	spec = TrainSpec.charger(DOSSIER_RAMES + str(def.get("rame", "MP89CC")) + ".json")
	var t := Trajet.creer(id, def, ligne, spec.longueur_m, str(options_depart.get("station_depart", "")))
	session = SessionConduite.new(t, spec)
	session.heure_jeu_s = float(options_depart.get("heure_s", session.heure_jeu_s))
	session.meteo = str(options_depart.get("meteo", session.meteo))
	session.notation = str(Reglages.get_val("notation"))
	session.mode_simple = Reglages.mode_simple()
	session.message.connect(func(texte: String, prio: int, cle: String) -> void: Voix.dire(texte, prio, cle))
	session.son.connect(audio.jouer)
	session.trajet_termine.connect(_sur_fin)
	# Le monde 3D est rendu directement dans la fenêtre principale, en pleine
	# résolution de l'écran (densité de pixels comprise) : pas de vue intermédiaire.
	monde = Monde.new()
	add_child(monde)
	monde.construire(t)
	if (options_depart.has("heure_s") or options_depart.has("meteo")) and monde.has_method("regler_meteo"):
		monde.call("regler_meteo", session.heure_jeu_s, session.meteo)
	qualite.appliquer(str(Reglages.get_val("qualite_graphique")), get_viewport(), monde)
	ecran = EcranConduite.new()
	var calque := CanvasLayer.new()
	calque.add_child(ecran)
	add_child(calque)
	ecran.brancher(session)
	ecran.pause_demandee.connect(_sur_pause_demandee)
	if ecran.has_signal("camera_demandee"):
		ecran.camera_demandee.connect(CommandesExternes.changer_camera.bind(self))
	if ecran.has_signal("bien_recu_donne"):
		ecran.bien_recu_donne.connect(CommandesExternes.accuser_reception.bind(self))
	if ecran.has_signal("sortie_demandee"):
		ecran.sortie_demandee.connect(_sur_sortie_demandee)
	_sur_reglages(Reglages.valeurs)

	# Signalisation, cantons et rames du jeu (voir docs/contrats/trafic.md).
	trafic = BranchementTrafic.new()
	add_child(trafic)
	trafic.brancher(session, audio, monde)
	# Horaires, radio du PCC, travaux, note d'exploitation (docs/contrats/trafic.md).
	exploitation = BranchementExploitation.new()
	add_child(exploitation)
	exploitation.brancher(session, ecran, trafic)
	# Terminus : changement de cabine, boucle de Nation, aiguilles commandées.
	terminus = BranchementTerminus.new()
	add_child(terminus)
	terminus.brancher(session, audio, monde, ecran, trajets, trafic, self)
	pieton = BranchementPieton.new()
	add_child(pieton)
	pieton.brancher(self)
	WebBridge.envoyer({"type": "etat", "en_partie": true})


func _arreter() -> void:
	if session == null:
		return
	session = null
	Voix.file.vider()
	if ecran != null:
		ecran.get_parent().queue_free()
	if monde != null:
		monde.queue_free()
	ecran = null
	monde = null
	if trafic != null:
		trafic.queue_free()
		trafic = null
	if exploitation != null:
		exploitation.queue_free()
		exploitation = null
	if terminus != null:
		terminus.queue_free()
		terminus = null
	if pieton != null:
		pieton.queue_free()
		pieton = null
	audio.mettre_a_jour({"vitesse_ms": 0.0, "zone": "tunnel", "arret": true}, 0.0)
	WebBridge.envoyer({"type": "etat", "en_partie": false})


func _physics_process(delta: float) -> void:
	if session == null:
		return
	session.avancer(delta)
	qualite.surveiller(delta)
	var s := session
	var zone: String = monde.zone(s.dyn.position)
	var etat_monde := {"vitesse_ms": s.dyn.vitesse, "portes_etat": s.portes.etat,
		"portes_cote": s.portes.cote, "phares_forts": ecran.phares_forts,
		"secousse": s.consequences.secousse}
	if "heure_jeu_s" in s:
		etat_monde["heure_jeu_s"] = s.get("heure_jeu_s")
	if "meteo" in s:
		etat_monde["meteo"] = s.get("meteo")
	monde.mettre_a_jour(s.dyn.position, delta, etat_monde)
	if monde.has_method("adherence"):
		s.dyn.facteur_adherence = float(monde.call("adherence"))
	audio.mettre_a_jour({"vitesse_ms": s.dyn.vitesse, "effort_traction": s.dyn.effort_traction,
		"effort_frein": s.dyn.effort_frein, "urgence": s.dyn.urgence, "zone": zone,
		"rayon_courbe_m": s.trajet.rayon(s.dyn.position), "arret": s.dyn.est_arrete(), "limite_kmh": s.limite_kmh()}, delta)
	_minuterie_telemetrie -= delta
	if _minuterie_telemetrie <= 0.0 and WebBridge.sur_le_web():
		_minuterie_telemetrie = 0.25
		WebBridge.envoyer({"type": "telemetrie", "r": s.dyn.position, "vitesse_kmh": s.vitesse_kmh(),
			"distance_repere": minf(s.arrets.distance_repere(), 99999.0), "portes": s.portes.etat, "arret": s.dyn.est_arrete(),
			"erreur": s.erreur_en_cours.get("code", ""), "zone": zone}.merged(CommandesExternes.telemetrie(s)).merged(_telemetrie_essai()))
	if not s.bloquee():
		_minuterie_sauvegarde -= delta
		if _minuterie_sauvegarde <= 0.0:
			_minuterie_sauvegarde = PERIODE_SAUVEGARDE
			_sauvegarder()


## Champs de télémétrie pour les essais automatiques (tests/web) : mémoire, voix, terminus.
func _telemetrie_essai() -> Dictionary:
	var t := {"memoire_noeuds": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"memoire_objets": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"memoire_statique_mo": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"memoire_video_mo": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"voix_clip": Voix.clip_en_cours(), "voix_clip_texte": str(Voix.file.en_cours.get("texte", "")) if Voix.clip_en_cours() else "",
		"signal_devant_m": minf(session.arret_impose_r - session.dyn.position, 99999.0) if session != null else 99999.0,
		"voix_clips_memoire": Voix.clips_en_memoire()}
	if terminus != null and terminus.terminus != null:
		t["terminus_actif"] = terminus.terminus.actif()
		t["terminus_etape"] = terminus.terminus.etape
		t["terminus_attente"] = terminus.terminus.attente > 0.0 or terminus.terminus.boucle.en_cours
		t["aiguille"] = terminus.etat_bouton
	return t


func _sauvegarder() -> void:
	if session != null and not session.termine:
		var d := session.vers_dict()
		d["station_depart"] = str(options_depart.get("station_depart", "")) # trajet tronqué au départ
		WebBridge.ecrire_sauvegarde(JSON.stringify(d))


func _mettre_en_pause(oui: bool) -> void:
	if session == null:
		return
	if oui:
		ecran.routeur.tout_relacher()
		_sauvegarder()
		Voix.file.vider()
	session.en_pause = oui
	audio.regler_volume_general(0.0 if oui else 1.0)


## Carré rouge « Sortir » de l'écran de conduite (conditions vérifiées par l'écran) : la
## sortie elle-même est celle du piéton (game/branchement_pieton.gd).
func _sur_sortie_demandee() -> void:
	var p := CommandesExternes.pieton_de(self)
	if p != null:
		p.sortir()
	else:
		Voix.dire("La sortie de la cabine n'est pas encore disponible.", 1, "sortir")


func _sur_pause_demandee() -> void:
	_mettre_en_pause(true)
	if WebBridge.sur_le_web():
		WebBridge.envoyer({"type": "demande_pause"})
	else:
		Voix.dire("Pause. Appuyez sur Échap pour reprendre.", 1, "pause")


func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k != null and k.pressed and k.keycode == KEY_ESCAPE and session != null and session.en_pause and not WebBridge.sur_le_web():
		_mettre_en_pause(false)


func _sur_fin(resume: Dictionary) -> void:
	WebBridge.effacer_sauvegarde()
	WebBridge.envoyer({"type": "trajet_termine", "resume": resume})
	if not WebBridge.sur_le_web():
		Voix.dire("Trajet terminé. Note moyenne des arrêts : %d sur 100." % resume["note_moyenne"], 1, "fin")


## Réglage « baisser_sons_voix » : le son du jeu ne baisse sous la voix que s'il est vrai.
func _sur_parole_active(actif: bool) -> void:
	audio.baisser_pour_voix(actif and bool(Reglages.get_val("baisser_sons_voix")))


func _sur_reglages(v: Dictionary) -> void:
	if audio != null and not bool(v.get("baisser_sons_voix", true)):
		audio.baisser_pour_voix(false)
	if session != null:
		session.notation = str(v.get("notation", "indulgente"))
		session.mode_simple = str(v.get("mode_commande", "complet")) == "simple"
	if monde != null:
		monde.regler(v)
		if str(v.get("qualite_graphique", "auto")) != qualite.niveau:
			qualite.appliquer(str(v.get("qualite_graphique", "auto")), get_viewport(), monde)
	if audio != null and audio.has_method("regler_volumes"):
		audio.call("regler_volumes", v)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_sauvegarder()

