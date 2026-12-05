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
signal choix(id: String)

const NB_CHOIX := 6

var mode := "" # "confirmation", "accident" ou "choix"
var _choix: Array[GrosBouton] = []
var _ids: Array[String] = []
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
	for i in NB_CHOIX:
		var g := GrosBouton.new("", "ok")
		g.visible = false
		g.active.connect(_sur_choix.bind(i))
		add_child(g)
		_choix.append(g)


func boutons() -> Array[Control]:
	var l: Array[Control] = [self, bouton_oui, bouton_non, bouton_reprendre]
	l.append_array(_choix)
	return l


## Liste de choix (grille de gros boutons) : options = [[id, libellé, icône], …] ; le
## dernier est en général « Retour ». Signal choix(id).
func choisir(titre: String, texte: String, options: Array) -> void:
	mode = "choix"
	_ids.clear()
	for i in NB_CHOIX:
		var g: GrosBouton = _choix[i]
		if i < options.size():
			var o: Array = options[i]
			g.definir(str(o[1]), str(o[2]) if o.size() > 2 else "ok")
			_ids.append(str(o[0]))
	_montrer(titre, texte)


func _sur_choix(i: int) -> void:
	if i >= _ids.size():
		return
	var id := _ids[i]
	cacher()
	choix.emit(id)


## Choix par son identifiant (couche VoiceOver, tests).
func choisir_id(id: String) -> void:
	var i := _ids.find(id)
	if mode == "choix" and i >= 0:
		_sur_choix(i)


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
	for i in NB_CHOIX:
		_choix[i].visible = mode == "choix" and i < _ids.size()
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
	# Choix : grille de 3 colonnes × 2 lignes sous le texte.
	var haut := m + 56.0 + 48.0
	var zone := Rect2(m, haut, size.x - 2.0 * m, size.y - haut - m)
	var cw := (zone.size.x - 2.0 * 12.0) / 3.0
	var ch := minf(96.0, (zone.size.y - 12.0) / 2.0)
	for i in NB_CHOIX:
		_choix[i].position = zone.position + Vector2(float(i % 3) * (cw + 12.0), float(i / 3) * (ch + 12.0))
		_choix[i].size = Vector2(cw, ch)
	if mode == "choix":
		_texte.size = Vector2(size.x - 2.0 * m, 44.0)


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
