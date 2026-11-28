class_name ManipulateurTactile
extends Control
## Grande barre verticale du manipulateur : on fait glisser le doigt.
## Haut = traction, milieu = neutre, bas = freinage. Doigt levé = neutre.

signal cran_demande(index: int)
signal relache

var index := Manipulateur.NEUTRE
var _doigt := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func hauteur_cran() -> float:
	return size.y / Manipulateur.CRANS.size()


func cran_a(pos: Vector2) -> int:
	return clampi(int(pos.y / hauteur_cran()), 0, Manipulateur.CRANS.size() - 1)


func toucher_debut(pos: Vector2) -> void:
	_doigt = true
	cran_demande.emit(cran_a(pos))
	queue_redraw()


func toucher_glisse(pos: Vector2) -> void:
	cran_demande.emit(cran_a(pos))


func toucher_fin(_pos: Vector2, _dedans: bool) -> void:
	_doigt = false
	relache.emit()
	queue_redraw()


func afficher(p_index: int) -> void:
	if p_index != index:
		index = p_index
		queue_redraw()


func _draw() -> void:
	var h := hauteur_cran()
	draw_rect(Rect2(Vector2.ZERO, size), StyleConduite.NOIR)
	for i in Manipulateur.CRANS.size():
		var c: Dictionary = Manipulateur.CRANS[i]
		var r := Rect2(0, i * h, size.x, h).grow(-3)
		var actif := i == index
		var fond := StyleConduite.NOIR
		if actif:
			fond = StyleConduite.JAUNE
		elif i == Manipulateur.NEUTRE:
			fond = StyleConduite.GRIS
		draw_rect(r, fond)
		var bord := StyleConduite.BLANC
		if c["frein"] > 0.0:
			bord = StyleConduite.ROUGE
		elif c["traction"] > 0.0:
			bord = StyleConduite.VERT
		draw_rect(r.grow(-2), bord, false, 4.0 if not actif else 6.0)
		var t: String = str(c["libelle"]).replace("Traction", "Trac.").replace("Freinage", "Frein")
		StyleConduite.texte_centre(self, r, t, StyleConduite.taille(24), StyleConduite.NOIR if actif else StyleConduite.BLANC)
	# Contour général épais : la barre se repère facilement.
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2), StyleConduite.JAUNE if _doigt else StyleConduite.BLANC, false, 4.0)
