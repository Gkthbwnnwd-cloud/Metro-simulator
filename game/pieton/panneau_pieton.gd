class_name PanneauPieton
extends Control
## Fenêtre plein écran de l'écran à pied : confirmation (deux gros boutons Oui / Non) ou
## accident (écran sobre : fond noir, titre, explication, « Reprendre » ; aucune image).
## Le fond bloque les touchers. Le jeu attend la réponse (aucune course contre la montre).

signal reponse(oui: bool)
signal reprendre

var bouton_oui: GrosBouton
var bouton_non: GrosBouton
var bouton_reprendre: GrosBouton
var mode := "" # "confirmation" ou "accident"
var _titre: Label
var _texte: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_titre = _label(StyleConduite.taille(30), StyleConduite.JAUNE)
	_texte = _label(StyleConduite.taille(22), StyleConduite.BLANC)
	bouton_oui = GrosBouton.new("Oui, descendre", "ok")
	bouton_oui.couleur_contour = StyleConduite.ROUGE
	bouton_non = GrosBouton.new("Non, rester sur le quai", "retour")
	bouton_reprendre = GrosBouton.new("Reprendre", "ok")
	bouton_oui.active.connect(func() -> void: repondre(true))
	bouton_non.active.connect(func() -> void: repondre(false))
	bouton_reprendre.active.connect(valider_reprise)
	for b in [bouton_oui, bouton_non, bouton_reprendre]:
		add_child(b)


func boutons() -> Array[Control]:
	return [self, bouton_oui, bouton_non, bouton_reprendre]


func _label(t: int, c: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", StyleConduite.police())
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", c)
	add_child(l)
	return l


func confirmer(titre: String, question: String, oui: String = "Oui", non: String = "Non") -> void:
	mode = "confirmation"
	bouton_oui.definir(oui, "ok")
	bouton_non.definir(non, "retour")
	_montrer(titre, question)


func accident(titre: String, texte: String) -> void:
	mode = "accident"
	_montrer(titre, texte)


func cacher() -> void:
	visible = false
	mode = ""


func _montrer(titre: String, texte: String) -> void:
	_titre.text = titre
	_texte.text = texte
	bouton_oui.visible = mode == "confirmation"
	bouton_non.visible = mode == "confirmation"
	bouton_reprendre.visible = mode == "accident"
	visible = true
	_disposer()
	queue_redraw()


func repondre(oui: bool) -> void:
	cacher()
	reponse.emit(oui)


func valider_reprise() -> void:
	cacher()
	reprendre.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_disposer()


func _disposer() -> void:
	var m := 24.0
	_titre.position = Vector2(m, m)
	_titre.size = Vector2(size.x - 2.0 * m, 44.0)
	_texte.position = Vector2(m, m + 56.0)
	_texte.size = Vector2(size.x - 2.0 * m, size.y - 56.0 - 3.0 * m - 96.0)
	var bas := Rect2(m, size.y - m - 88.0, size.x - 2.0 * m, 88.0)
	bouton_reprendre.position = bas.position
	bouton_reprendre.size = bas.size
	var demi := (bas.size.x - 16.0) * 0.5
	bouton_non.position = bas.position
	bouton_non.size = Vector2(demi, bas.size.y)
	bouton_oui.position = bas.position + Vector2(demi + 16.0, 0.0)
	bouton_oui.size = Vector2(demi, bas.size.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.94 if mode == "accident" else 0.85))
	var c := StyleConduite.ROUGE if mode == "accident" else StyleConduite.JAUNE
	draw_rect(Rect2(Vector2.ZERO, size).grow(-4.0), c, false, StyleConduite.CONTOUR)


func toucher_debut(_p: Vector2) -> void:
	pass


func toucher_glisse(_p: Vector2) -> void:
	pass


func toucher_fin(_p: Vector2, _dedans: bool) -> void:
	pass
