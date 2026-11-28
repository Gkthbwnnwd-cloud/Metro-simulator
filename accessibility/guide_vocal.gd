extends Node
## Autoload « Voix » : fait parler le jeu (synthèse vocale de l'appareil).
## - Sur le web : passe par la page (MetroShell.speak, voix iOS).
## - Sur ordinateur : DisplayServer.tts_speak.
## - Sans affichage (tests) : écrit seulement dans le journal.
## Chaque message est aussi envoyé en sous-titre.

signal sous_titre(texte: String, priorite: int)
signal parole_active(actif: bool)

var file := FileVoix.new()
var debit := 1.0
var _voix_bureau := ""
var _id_bureau := {} # id DisplayServer → id file


func _ready() -> void:
	file.parler.connect(_parler)
	file.couper.connect(_couper)
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var voix := DisplayServer.tts_get_voices_for_language("fr")
		if voix.size() > 0:
			_voix_bureau = voix[0]
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _fin_bureau)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _fin_bureau)


func _process(delta: float) -> void:
	file.avancer(delta)


func dire(texte: String, priorite: int = 1, cle: String = "") -> void:
	file.demander(texte, priorite, cle)


func repeter() -> void:
	file.repeter()


func fin_parole(id: int) -> void:
	file.fin(id)
	if file.en_cours.is_empty():
		parole_active.emit(false)


func _parler(id: int, texte: String, interrompre: bool) -> void:
	sous_titre.emit(texte, int(file.en_cours.get("priorite", 1)))
	parole_active.emit(true)
	if OS.has_feature("web"):
		WebBridge.parler(id, texte, debit, interrompre)
	elif _voix_bureau != "":
		if interrompre:
			DisplayServer.tts_stop()
		var id_ds := randi() % 1000000
		_id_bureau[id_ds] = id
		DisplayServer.tts_speak(texte, _voix_bureau, 80, 1.0, debit, id_ds, interrompre)
	else:
		print("[voix] " + texte)


func _couper() -> void:
	if OS.has_feature("web"):
		WebBridge.couper_voix()
	elif _voix_bureau != "":
		DisplayServer.tts_stop()


func _fin_bureau(id_ds: int) -> void:
	if _id_bureau.has(id_ds):
		fin_parole.call_deferred(_id_bureau[id_ds])
		_id_bureau.erase(id_ds)
