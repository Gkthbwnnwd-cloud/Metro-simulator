class_name LigneSousTitres
extends Control
## Sous-titres (réglage « sous_titres », désactivé par défaut) : une ligne fine sous le
## bandeau du haut, affichée le temps du message. Le fond s'ajuste à la longueur du texte.

var actif := false
var opacite := 0.8
var taille_police := 12
var _texte := ""
var _priorite := 1
var _temps := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func montrer(texte: String, priorite: int) -> void:
	if not actif:
		return
	_texte = texte
	_priorite = priorite
	_temps = 3.0 + texte.length() * 0.06
	queue_redraw()


func effacer() -> void:
	_temps = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _temps > 0.0:
		_temps -= delta
		if _temps <= 0.0:
			queue_redraw()


func _draw() -> void:
	if not actif or _temps <= 0.0 or _texte == "" or not _a_surface():
		return
	var S := StyleConduite
	var marge := 12.0
	var texte := S.ajuster(_texte, size.x - marge, taille_police)
	var l := minf(size.x, S.largeur(texte, taille_police) + marge)
	var r := Rect2((size.x - l) * 0.5, 0, l, size.y)
	draw_rect(r, S.fond(opacite))
	var securite := _priorite == 0
	draw_rect(r.grow(-1.0), S.ROUGE if securite else S.BLANC, false, S.CONTOUR_FIN)
	S.texte_centre(self, r, texte, taille_police, S.JAUNE if securite else S.BLANC, S.CONTOUR_TEXTE)


func _a_surface() -> bool:
	return size.x > 1.0 and size.y > 1.0
