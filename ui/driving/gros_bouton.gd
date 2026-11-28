class_name GrosBouton
extends Control
## Gros bouton tactile très contrasté : une icône dessinée + un mot.
## - mode normal : s'active quand le doigt se lève SUR le bouton ;
## - mode « maintenu » (Avancer, Freiner) : agit tant que le doigt reste posé.

signal active
signal maintenu(appuye: bool)

var libelle := ""
var icone := ""
var couleur_texte := StyleConduite.BLANC
var couleur_fond := StyleConduite.NOIR
var couleur_contour := StyleConduite.BLANC
var mode_maintenu := false
var allume := false # état « actif » (ex. phares forts) : fond jaune
var _appuye := false


func _init(p_libelle: String = "", p_icone: String = "", maintenu_: bool = false) -> void:
	libelle = p_libelle
	icone = p_icone
	mode_maintenu = maintenu_
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func definir(p_libelle: String, p_icone: String) -> void:
	if p_libelle != libelle or p_icone != icone:
		libelle = p_libelle
		icone = p_icone
		queue_redraw()


func toucher_debut(_pos: Vector2) -> void:
	_appuye = true
	if mode_maintenu:
		maintenu.emit(true)
	queue_redraw()


func toucher_glisse(_pos: Vector2) -> void:
	pass


func toucher_fin(_pos: Vector2, dedans: bool) -> void:
	_appuye = false
	queue_redraw()
	if mode_maintenu:
		maintenu.emit(false)
	elif dedans:
		active.emit()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var fond := couleur_fond
	var texte := couleur_texte
	if allume or _appuye:
		fond = StyleConduite.JAUNE
		texte = StyleConduite.NOIR
	draw_rect(r, fond)
	draw_rect(r.grow(-StyleConduite.CONTOUR * 0.5), couleur_contour if not _appuye else StyleConduite.BLANC, false, StyleConduite.CONTOUR)
	var h_texte := StyleConduite.taille(StyleConduite.TEXTE_BOUTON) + 8.0
	var zone_icone := Rect2(0, 6, size.x, size.y - h_texte - 6)
	DessinIcones.dessiner(self, icone, zone_icone, texte)
	StyleConduite.texte_centre(self, Rect2(0, size.y - h_texte - 4, size.x, h_texte), libelle, StyleConduite.taille(StyleConduite.TEXTE_BOUTON), texte)
