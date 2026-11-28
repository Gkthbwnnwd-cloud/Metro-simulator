extends Node
## Autoload « WebBridge » : dialogue avec la page web (menus HTML, voix, sauvegarde).
## Voir docs/contrats/pont_web.md. Hors navigateur, tout passe par des fichiers user://.

## Commande reçue de la page (type « demarrer », « pause », « conduite »… : voir le contrat).
## Les commandes « conduite » (couche VoiceOver) sont exécutées par game/commandes_externes.gd.
signal commande(d: Dictionary)

const FICHIER_SAUVEGARDE := "user://sauvegarde.json"
const FICHIER_REGLAGES := "user://reglages.json"

var _shell: JavaScriptObject = null
var _rappel: JavaScriptObject = null # gardé en mémoire, sinon le rappel est détruit


func sur_le_web() -> bool:
	return _shell != null


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_shell = JavaScriptBridge.get_interface("MetroShell")
	if _shell == null:
		push_warning("MetroShell absent : page web sans menus.")
		return
	_rappel = JavaScriptBridge.create_callback(_sur_commande)
	var jeu: JavaScriptObject = JavaScriptBridge.create_object("Object")
	jeu.command = _rappel
	JavaScriptBridge.get_interface("window").MetroGame = jeu
	envoyer({"type": "pret"})


func _sur_commande(args: Array) -> void:
	if args.is_empty():
		return
	var d: Variant = JSON.parse_string(str(args[0]))
	if typeof(d) == TYPE_DICTIONARY:
		commande.emit.call_deferred(d)


func envoyer(d: Dictionary) -> void:
	if _shell != null:
		_shell.fromGame(JSON.stringify(d))


func parler(id: int, texte: String, debit: float, interrompre: bool) -> void:
	if _shell != null:
		_shell.speak(JSON.stringify({"id": id, "texte": texte, "debit": debit, "interrompre": interrompre}))
	else:
		Voix.fin_parole.call_deferred(id)


func couper_voix() -> void:
	if _shell != null:
		_shell.cancelSpeech()


func lire_sauvegarde() -> String:
	if _shell != null:
		var v: Variant = _shell.loadSave()
		return "" if v == null else str(v)
	return FileAccess.get_file_as_string(FICHIER_SAUVEGARDE) if FileAccess.file_exists(FICHIER_SAUVEGARDE) else ""


func ecrire_sauvegarde(json: String) -> void:
	if _shell != null:
		_shell.writeSave(json)
		return
	var f := FileAccess.open(FICHIER_SAUVEGARDE, FileAccess.WRITE)
	if f != null:
		f.store_string(json)


func effacer_sauvegarde() -> void:
	if _shell != null:
		_shell.clearSave()
	elif FileAccess.file_exists(FICHIER_SAUVEGARDE):
		DirAccess.remove_absolute(FICHIER_SAUVEGARDE)


func lire_reglages() -> Dictionary:
	var texte := ""
	if _shell != null:
		var v: Variant = _shell.getSettings()
		texte = "" if v == null else str(v)
	elif FileAccess.file_exists(FICHIER_REGLAGES):
		texte = FileAccess.get_file_as_string(FICHIER_REGLAGES)
	var d: Variant = JSON.parse_string(texte) if texte != "" else null
	return d if typeof(d) == TYPE_DICTIONARY else {}


func ecrire_reglages(d: Dictionary) -> void:
	if _shell != null:
		return # sur le web, la page est la seule à écrire les réglages
	var f := FileAccess.open(FICHIER_REGLAGES, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
