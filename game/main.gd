extends Node
## Scène principale : reçoit les ordres des menus (page web), lance un trajet,
## fait tourner la simulation à pas fixe, relie monde 3D, son, voix et écran de conduite,
## et sauvegarde automatiquement.

const LIGNE := "res://data/lines/M1.json"
const RAME := "res://data/rolling_stock/MP89CC.json"
const TRAJETS := "res://data/trajets.json"
const PERIODE_SAUVEGARDE := 5.0

var ligne: LineData
var spec: TrainSpec
var trajets: Dictionary = {}
var session: SessionConduite
var trajet_id := ""
var ecran: EcranConduite
var monde: Monde
var audio: AudioDirector
var vue: SubViewportContainer
var _minuterie_sauvegarde := 0.0


func _ready() -> void:
	ligne = LineData.charger(LIGNE)
	spec = TrainSpec.charger(RAME)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TRAJETS))
	trajets = d if typeof(d) == TYPE_DICTIONARY else {}
	audio = AudioDirector.new()
	add_child(audio)
	Voix.parole_active.connect(audio.baisser_pour_voix)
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
			demarrer(str(c.get("trajet", "vincennes_saint_mande")))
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
			demarrer(trajet_id if trajet_id != "" else "vincennes_saint_mande")
		"quitter_vers_menu":
			_sauvegarder()
			_arreter()
		"fin_parole":
			Voix.fin_parole(int(c.get("id", -1)))
		"visibilite":
			if not bool(c.get("visible", true)):
				_mettre_en_pause(true)


func demarrer(id: String) -> void:
	if not trajets.has(id):
		push_error("Trajet inconnu : " + id)
		return
	_arreter()
	WebBridge.effacer_sauvegarde()
	_creer_session(id)
	session.demarrer()


func _reprendre() -> bool:
	var texte := WebBridge.lire_sauvegarde()
	var d: Variant = JSON.parse_string(texte) if texte != "" else null
	if typeof(d) != TYPE_DICTIONARY or not trajets.has(str(d.get("trajet", ""))):
		return false
	_arreter()
	_creer_session(str(d["trajet"]))
	session.depuis_dict(d)
	var a: Dictionary = session.arrets.arret_vise()
	Voix.dire("Partie reprise. Vous roulez à %d kilomètres heure vers %s." % [int(session.vitesse_kmh()), a.get("nom", "la fin du trajet")], 1, "conseil")
	return true


func _creer_session(id: String) -> void:
	trajet_id = id
	var t := Trajet.creer(id, trajets[id], ligne, spec.longueur_m)
	session = SessionConduite.new(t, spec)
	session.notation = str(Reglages.get_val("notation"))
	session.mode_simple = Reglages.mode_simple()
	session.message.connect(func(texte: String, prio: int, cle: String) -> void: Voix.dire(texte, prio, cle))
	session.son.connect(audio.jouer)
	session.trajet_termine.connect(_sur_fin)
	vue = SubViewportContainer.new()
	vue.stretch = true
	var sv := SubViewport.new()
	sv.handle_input_locally = false
	vue.add_child(sv)
	add_child(vue)
	monde = Monde.new()
	sv.add_child(monde)
	monde.construire(t)
	ecran = EcranConduite.new()
	var calque := CanvasLayer.new()
	calque.add_child(ecran)
	add_child(calque)
	ecran.zone_vue_changee.connect(_placer_vue)
	ecran.brancher(session)
	ecran.pause_demandee.connect(_sur_pause_demandee)
	_placer_vue(ecran.zone_vue)
	_sur_reglages(Reglages.valeurs)
	_diagnostic.call_deferred()
	WebBridge.envoyer({"type": "etat", "en_partie": true})


func _placer_vue(r: Rect2) -> void:
	if vue != null:
		vue.position = r.position
		vue.size = r.size


func _arreter() -> void:
	if session == null:
		return
	session = null
	Voix.file.vider()
	if ecran != null:
		ecran.get_parent().queue_free()
	if vue != null:
		vue.queue_free()
	ecran = null
	vue = null
	monde = null
	audio.mettre_a_jour({"vitesse_ms": 0.0, "zone": "tunnel", "arret": true}, 0.0)
	WebBridge.envoyer({"type": "etat", "en_partie": false})


func _physics_process(delta: float) -> void:
	if session == null:
		return
	session.avancer(delta)
	var s := session
	var zone: String = monde.zone(s.dyn.position)
	monde.mettre_a_jour(s.dyn.position, delta, {"vitesse_ms": s.dyn.vitesse, "portes_etat": s.portes.etat,
		"portes_cote": s.portes.cote, "phares_forts": ecran.phares_forts})
	audio.mettre_a_jour({"vitesse_ms": s.dyn.vitesse, "effort_traction": s.dyn.effort_traction,
		"effort_frein": s.dyn.effort_frein, "urgence": s.dyn.urgence, "zone": zone,
		"rayon_courbe_m": s.trajet.rayon(s.dyn.position), "arret": s.dyn.est_arrete()}, delta)
	if not s.bloquee():
		_minuterie_sauvegarde -= delta
		if _minuterie_sauvegarde <= 0.0:
			_minuterie_sauvegarde = PERIODE_SAUVEGARDE
			_sauvegarder()


func _sauvegarder() -> void:
	if session != null and not session.termine:
		WebBridge.ecrire_sauvegarde(JSON.stringify(session.vers_dict()))


func _mettre_en_pause(oui: bool) -> void:
	if session == null:
		return
	if oui:
		ecran.routeur.tout_relacher()
		_sauvegarder()
		Voix.file.vider()
	session.en_pause = oui
	audio.regler_volume_general(0.0 if oui else 1.0)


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


func _sur_reglages(v: Dictionary) -> void:
	if session != null:
		session.notation = str(v.get("notation", "indulgente"))
		session.mode_simple = str(v.get("mode_commande", "complet")) == "simple"
	if monde != null:
		monde.regler(v)
	if vue != null:
		vue.stretch_shrink = 2 if bool(v.get("economie_batterie", false)) else 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_sauvegarder()


## Diagnostic temporaire (journal de la console du navigateur).
func _diagnostic() -> void:
	await get_tree().create_timer(2.0).timeout
	if vue == null:
		return
	var sv := vue.get_child(0) as SubViewport
	print("[diag] vue=", vue.get_global_rect(), " sv=", sv.size, " cam=", sv.get_camera_3d(), " enfants_monde=", monde.get_child_count())
	print("[diag] infos=", ecran.infos.get_global_rect(), " visible=", ecran.infos.is_visible_in_tree(), " bandeaux=", ecran.bandeaux.get_global_rect())
