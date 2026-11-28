class_name DialogueErreur
extends Control
## Explication d'une erreur, en plein écran : ce qui s'est passé, comment l'éviter.
## Le jeu attend. Boutons : « Compris, reprendre » et parfois « Replacer le train ».
## Le fond bloque les touchers (rien ne s'active par erreur derrière).

signal compris
signal replacer

var bouton_ok: GrosBouton
var bouton_replacer: GrosBouton
var _titre: Label
var _texte: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_titre = _label(StyleConduite.taille(34), StyleConduite.JAUNE)
	_texte = _label(StyleConduite.taille(24), StyleConduite.BLANC)
	bouton_ok = GrosBouton.new("Compris, reprendre", "ok")
	bouton_ok.active.connect(func(): compris.emit())
	bouton_replacer = GrosBouton.new("Replacer le train", "replacer")
	bouton_replacer.active.connect(func(): replacer.emit())
	add_child(bouton_ok)
	add_child(bouton_replacer)


func _label(t: int, c: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", StyleConduite.police())
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", c)
	add_child(l)
	return l


func montrer(e: Dictionary) -> void:
	_titre.text = e.get("titre", "Attention")
	_texte.text = e.get("texte", "")
	bouton_replacer.visible = "repositionner" in e.get("options", [])
	# Avec « Replacer », c'est la seule façon de continuer : pas de piège, un seul choix clair.
	bouton_ok.visible = not bouton_replacer.visible
	visible = true
	_disposer()


func cacher() -> void:
	visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_disposer()


func _disposer() -> void:
	var m := 24.0
	_titre.position = Vector2(m, m)
	_titre.size = Vector2(size.x - 2 * m, 48)
	_texte.position = Vector2(m, m + 60)
	_texte.size = Vector2(size.x - 2 * m, size.y - 60 - 2 * m - 112)
	var b := Rect2(m, size.y - m - 96, size.x - 2 * m, 96)
	bouton_ok.position = b.position
	bouton_ok.size = b.size
	bouton_replacer.position = b.position
	bouton_replacer.size = b.size


func toucher_debut(_p: Vector2) -> void:
	pass


func toucher_glisse(_p: Vector2) -> void:
	pass


func toucher_fin(_p: Vector2, _d: bool) -> void:
	pass


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.94))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-3), StyleConduite.JAUNE, false, 6)
