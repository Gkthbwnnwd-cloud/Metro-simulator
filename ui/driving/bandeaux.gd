class_name Bandeaux
extends Control
## Grand bandeau du nom de station (à l'approche) et sous-titres de la voix.

const DUREE_STATION := 7.0

var _station := ""
var _cote := ""
var _correspondances := ""
var _temps_station := 0.0
var _sous_titre: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_sous_titre = Label.new()
	_sous_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sous_titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sous_titre.add_theme_font_override("font", StyleConduite.police())
	_sous_titre.add_theme_font_size_override("font_size", StyleConduite.taille(24))
	_sous_titre.add_theme_color_override("font_color", StyleConduite.BLANC)
	var fond := StyleBoxFlat.new()
	fond.bg_color = StyleConduite.NOIR
	fond.set_border_width_all(4)
	fond.border_color = StyleConduite.BLANC
	fond.set_content_margin_all(8)
	_sous_titre.add_theme_stylebox_override("normal", fond)
	_sous_titre.max_lines_visible = 3
	_sous_titre.visible = false
	add_child(_sous_titre)


func montrer_station(nom: String, cote: String, correspondances: Array) -> void:
	_station = nom
	_cote = cote
	_correspondances = "" if correspondances.is_empty() else "Correspondance : " + ", ".join(correspondances)
	_temps_station = DUREE_STATION
	queue_redraw()


func sous_titre(texte: String, priorite: int) -> void:
	_sous_titre.text = texte
	_sous_titre.visible = true
	var fond := _sous_titre.get_theme_stylebox("normal") as StyleBoxFlat
	fond.border_color = StyleConduite.ROUGE if priorite == 0 else StyleConduite.BLANC
	_sous_titre.add_theme_color_override("font_color", StyleConduite.JAUNE if priorite == 0 else StyleConduite.BLANC)


func _process(delta: float) -> void:
	if _temps_station > 0.0:
		_temps_station -= delta
		if _temps_station <= 0.0:
			queue_redraw()
	# Largeur fixée d'abord, hauteur remise à zéro : le texte reprend sa hauteur
	# minimale (3 lignes au plus) et reste collé en bas de la vue.
	_sous_titre.size = Vector2(size.x, 0)
	_sous_titre.position = Vector2(0, size.y - _sous_titre.size.y)


func _draw() -> void:
	if _temps_station <= 0.0:
		return
	var S := StyleConduite
	var h := 150.0 if _correspondances != "" else 120.0
	var r := Rect2(0, size.y * 0.30, size.x, h)
	draw_rect(r, S.NOIR)
	draw_rect(r.grow(-3), S.JAUNE, false, 6)
	S.texte_centre(self, Rect2(r.position.x, r.position.y + 6, r.size.x, 68), _station, S.taille(S.TEXTE_STATION), S.BLANC)
	S.texte_centre(self, Rect2(r.position.x, r.position.y + 76, r.size.x, 36), "Quai à " + _cote, S.taille(28), S.JAUNE)
	if _correspondances != "":
		S.texte_centre(self, Rect2(r.position.x, r.position.y + 112, r.size.x, 32), _correspondances, S.taille(22), S.BLANC)
