extends Node
## Autoload « Voix » : fait parler le jeu.
## - Voix pré-enregistrées (audio/voix/*.ogg, voir CatalogueVoix) : une phrase du catalogue,
##   demandée par son id (dire_id) ou retrouvée d'après son texte, est jouée par un
##   AudioStreamPlayer dédié sur le bus « Voix » (jamais atténué, au-dessus du reste).
## - Sinon synthèse vocale de l'appareil :
##   sur le web la page (MetroShell.speak, voix iOS), sur ordinateur DisplayServer.tts_speak,
##   sans affichage (tests) le journal seulement.
## Chaque message est aussi envoyé en sous-titre. File à priorités : FileVoix.

signal sous_titre(texte: String, priorite: int)
signal parole_active(actif: bool)

const BUS := "Master" ## les voix passent par le bus principal (voir _preparer_lecteur)

var file := FileVoix.new()
var catalogue := CatalogueVoix.new()
var debit := 1.0
var _voix_bureau := ""
var _id_bureau := {} # id DisplayServer → id file
var _lecteur: AudioStreamPlayer
var _flux := {} # id → AudioStream (chargé à la première lecture)
var _clips_restants: Array = []
var _id_clip := -1 # id file du message joué en clip, -1 sinon
var _sans_son := false
var _ticks_prec := -1
## Message confié à la synthèse (page ou bureau) qui peut encore parler : coupé avant tout clip.
var _id_synthese := -1
## Clips gardés en mémoire (les plus récents) : le reste est rechargé à la demande.
const CLIPS_EN_MEMOIRE := 6
var _ordre_flux: Array[String] = []


func _ready() -> void:
	file.parler.connect(_parler)
	file.couper.connect(_couper)
	_sans_son = DisplayServer.get_name() == "headless"
	_preparer_lecteur()
	if not OS.has_feature("web") and not _sans_son:
		var voix := DisplayServer.tts_get_voices_for_language("fr")
		if voix.size() > 0:
			_voix_bureau = voix[0]
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _fin_bureau)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _fin_bureau)


func _process(_delta: float) -> void:
	# Horloge RÉELLE (la voix ne suit pas Engine.time_scale ni les à-coups d'images).
	var maintenant := Time.get_ticks_msec()
	if _ticks_prec >= 0:
		file.debit = debit
		file.avancer(minf((maintenant - _ticks_prec) / 1000.0, 1.0))
	_ticks_prec = maintenant


func dire(texte: String, priorite: int = 1, cle: String = "") -> void:
	var id := catalogue.id_pour(texte)
	if id != "":
		file.demander(texte, priorite, cle, [id], catalogue.duree(id))
	else:
		file.demander(texte, priorite, cle)


## Dit un message du catalogue par son id (ou une suite d'ids, joués à la suite,
## ex. ["prochaine_station", "st_bercy"]). priorite -1 : celle du catalogue.
func dire_id(id: Variant, priorite: int = -1) -> void:
	var ids: Array = id if id is Array else [id]
	ids = ids.filter(func(x): return catalogue.contient(str(x)))
	if ids.is_empty():
		push_warning("Voix : id inconnu %s" % str(id))
		return
	var textes: PackedStringArray = []
	var duree := 0.0
	for x in ids:
		textes.append(catalogue.texte(x))
		duree += catalogue.duree(x)
	var p := catalogue.priorite(ids[0]) if priorite < 0 else priorite
	file.demander(" ".join(textes), p, catalogue.cle(ids[0]), ids, duree)


func repeter() -> void:
	file.repeter()


func fin_parole(id: int) -> void:
	if id == _id_synthese:
		_id_synthese = -1
	file.fin(id)
	if file.en_cours.is_empty():
		parole_active.emit(false)


func _parler(id: int, texte: String, interrompre: bool) -> void:
	sous_titre.emit(texte, int(file.en_cours.get("priorite", 1)))
	parole_active.emit(true)
	# Une seule voix : la file a décidé que le message précédent est fini (ou coupé). Ce qui
	# pourrait encore parler (clip en retard, synthèse plus lente que prévu) est coupé, que le
	# nouveau message interrompe ou non : jamais un clip et la synthèse en même temps.
	_arreter_clip()
	var clips: Array = file.en_cours.get("clips", [])
	# Une seule voix : avec VoiceOver ou « Aucune », les voix enregistrées se taisent et le
	# texte passe par la page (lu par VoiceOver, ou seulement en sous-titre).
	var voix_du_jeu := str(Reglages.get_val("source_voix")) == "jeu" or not OS.has_feature("web")
	if voix_du_jeu and not clips.is_empty() and not _sans_son and _flux_de(clips[0]) != null:
		if interrompre or _id_synthese >= 0:
			_couper_synthese()
		_id_synthese = -1
		_id_clip = id
		_clips_restants = clips.duplicate()
		_clip_suivant()
		return
	var couper_avant := interrompre or _id_synthese >= 0
	_id_synthese = id
	if OS.has_feature("web"):
		WebBridge.parler(id, texte, debit, couper_avant)
	elif _voix_bureau != "":
		if couper_avant:
			DisplayServer.tts_stop()
		var id_ds := randi() % 1000000
		_id_bureau[id_ds] = id
		DisplayServer.tts_speak(texte, _voix_bureau, 80, 1.0, debit, id_ds, couper_avant)
	else:
		print("[voix] " + texte)


func _couper() -> void:
	_arreter_clip()
	_couper_synthese()


func _couper_synthese() -> void:
	if OS.has_feature("web"):
		WebBridge.couper_voix()
	elif _voix_bureau != "":
		DisplayServer.tts_stop()


func _fin_bureau(id_ds: int) -> void:
	if _id_bureau.has(id_ds):
		fin_parole.call_deferred(_id_bureau[id_ds])
		_id_bureau.erase(id_ds)


# ---------- Clips pré-enregistrés ----------

func _preparer_lecteur() -> void:
	# Pas de bus créé en cours de jeu : dans le navigateur, le moteur reliait alors le bus
	# principal en boucle avec ce nouveau bus, et le navigateur coupait TOUT le son.
	_lecteur = AudioStreamPlayer.new()
	_lecteur.name = "LecteurVoix"
	_lecteur.bus = BUS
	# Lecture en flux, pas en « échantillon » (défaut du web) : en mode échantillon, Godot 4.7
	# décode CHAQUE clip joué en PCM dans le navigateur et ne le libère jamais, même quand le
	# flux est libéré (bogue godotengine/godot#106098, corrigé en 4.8). Avec 390 phrases
	# (1 687 s), la mémoire montait à chaque nouvelle phrase pendant la conduite jusqu'au
	# plantage de Safari sur iPhone (page rechargée : retour au menu d'accueil).
	_lecteur.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_lecteur.finished.connect(_clip_suivant)
	add_child(_lecteur)


func _flux_de(id: String) -> AudioStream:
	if not _flux.has(id):
		var chemin := catalogue.chemin_clip(id)
		_flux[id] = load(chemin) as AudioStream if ResourceLoader.exists(chemin) else null
	_ordre_flux.erase(id)
	_ordre_flux.append(id)
	_oublier_vieux_clips()
	return _flux[id]


## Ne garde que les CLIPS_EN_MEMOIRE derniers clips (jamais celui qui joue ni ceux du message
## en cours) : la mémoire reste stable sur un trajet entier.
func _oublier_vieux_clips() -> void:
	var gardes := _clips_restants.map(func(x): return str(x))
	var i := 0
	while _ordre_flux.size() > CLIPS_EN_MEMOIRE and i < _ordre_flux.size():
		var vieux := _ordre_flux[i]
		var flux: AudioStream = _flux.get(vieux)
		if vieux in gardes or (_lecteur != null and flux != null and _lecteur.stream == flux):
			i += 1
			continue
		_ordre_flux.remove_at(i)
		_flux.erase(vieux)


## Nombre de clips gardés en mémoire (tests).
func clips_en_memoire() -> int:
	return _flux.size()


## Joue le clip suivant du message ; quand il n'en reste plus, la parole est finie.
func _clip_suivant() -> void:
	if _id_clip < 0:
		return
	while not _clips_restants.is_empty():
		var flux := _flux_de(str(_clips_restants.pop_front()))
		if flux != null:
			_lecteur.stream = flux
			_lecteur.volume_db = linear_to_db(maxf(_volume(), 0.001))
			if _lecteur.is_inside_tree(): # hors de l'arbre (tests) : le chien de garde finit le message
				_lecteur.play()
			return
	var fini := _id_clip
	_id_clip = -1
	fin_parole(fini)


## Vrai pendant qu'un clip pré-enregistré joue (essais : voix simultanées).
## (_lecteur.playing peut rester vrai jusqu'au mixage suivant après stop() : on suit aussi _id_clip.)
func clip_en_cours() -> bool:
	return _id_clip >= 0 and _lecteur != null and _lecteur.playing


func _arreter_clip() -> void:
	_id_clip = -1
	_clips_restants.clear()
	if _lecteur != null and _lecteur.playing:
		_lecteur.stop()


## Réglage « volume_voix » (0 .. 1.5) ; la voix reste au-dessus du reste du jeu.
func _volume() -> float:
	var r := get_node_or_null("/root/Reglages") if is_inside_tree() else null
	return float(r.get_val("volume_voix")) if r != null else 1.0
