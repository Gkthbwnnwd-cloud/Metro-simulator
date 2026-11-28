class_name ManipulateurTactile
extends Control
## Grande manette verticale (MP89CC) : T4 tout en haut (très vite) … Neutre … F4, puis
## Urgence, cran à part tout en bas. Le Control couvre toute la colonne : on pose le doigt
## et on le fait glisser ; la poignée jaune suit le doigt, le cran actif est jaune et son
## petit libellé (« T3 », « N », « F2 ») s'affiche à côté de la poignée.
## Chaque cran garde le doigt tant qu'il reste dans sa zone de maintien (≥ 44 pt).
## Urgence protégée : il faut descendre au moins jusqu'au milieu de son cran.
## Doigt levé = neutre (signal « relache »). Le son et la vibration de cran viennent de la session.

signal cran_demande(index: int)
signal relache

var index := Manipulateur.NEUTRE
var urgence_active := false # freinage d'urgence en cours
## Coordonnées locales (posées par PoseConduite d'après DispositionConduite).
var bandes: Array[Rect2] = [] # une par cran, de T4 (en haut) à Urgence (en bas)
var captures: Array[Rect2] = [] # zone de maintien de chaque cran
var barre := Rect2() # barre graduée
var taille_poignee := Vector2(40, 26)
var zone_libelle := Rect2() # colonne du libellé (seuls x et la largeur servent)
var seuil_urgence := 0.0
var taille_police := 12
var opacite := 0.8
var _doigt := false
var _y_doigt := 0.0
var _cran_doigt := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleConduite.nommer(self, "Manette : vers le haut traction, vers le bas freinage")


## Cran choisi pour un doigt à la hauteur y (coordonnées locales).
func cran_a(y: float) -> int:
	if bandes.size() < Manipulateur.CRANS.size():
		return Manipulateur.NEUTRE
	if _cran_doigt >= 0 and _cran_doigt < captures.size():
		var c := captures[_cran_doigt]
		if y >= c.position.y and y <= c.end.y:
			return _cran_doigt
	var i := 0
	for j in bandes.size():
		if y >= bandes[j].position.y:
			i = j
	if i == Manipulateur.URGENCE and y < seuil_urgence:
		i = Manipulateur.DERNIER_FREIN
	return i


func _aller(i: int) -> void:
	if i != _cran_doigt:
		_cran_doigt = i
		cran_demande.emit(i)
	queue_redraw()


func toucher_debut(pos: Vector2) -> void:
	_doigt = true
	_y_doigt = pos.y
	_cran_doigt = -1
	_aller(cran_a(pos.y))


func toucher_glisse(pos: Vector2) -> void:
	_y_doigt = pos.y
	_aller(cran_a(pos.y))


func toucher_fin(_pos: Vector2, _dedans: bool) -> void:
	_doigt = false
	_cran_doigt = -1
	relache.emit()
	queue_redraw()


func afficher(p_index: int, p_urgence: bool) -> void:
	if p_index != index or p_urgence != urgence_active:
		index = p_index
		urgence_active = p_urgence
		queue_redraw()


static func libelle_court(i: int) -> String:
	return str(Manipulateur.CRANS[clampi(i, 0, Manipulateur.CRANS.size() - 1)]["court"])


func _couleur_graduation(i: int) -> Color:
	var c: Dictionary = Manipulateur.CRANS[i]
	if i == index:
		return StyleConduite.JAUNE
	if float(c["traction"]) > 0.0:
		return StyleConduite.VERT
	if float(c["frein"]) > 0.0:
		return StyleConduite.ROUGE
	return StyleConduite.BLANC


func _draw() -> void:
	var S := StyleConduite
	if bandes.size() < Manipulateur.CRANS.size() or not barre.has_area():
		return
	# Barre : fond noir, contour blanc ; une graduation nette par cran.
	var corps := Rect2(barre.position, Vector2(barre.size.x, bandes[Manipulateur.DERNIER_FREIN].end.y - barre.position.y))
	draw_rect(corps, S.fond(opacite))
	draw_rect(corps.grow(-1.0), S.BLANC, false, S.CONTOUR_FIN)
	for i in Manipulateur.URGENCE:
		var cy := bandes[i].get_center().y
		var neutre := i == Manipulateur.NEUTRE
		var e := 6.0 if neutre or i == index else 3.0
		var dep := 6.0 if neutre else 0.0 # le neutre dépasse de la barre : repère au toucher des yeux
		draw_line(Vector2(barre.position.x + 3.0 - dep, cy), Vector2(barre.end.x - 3.0 + dep, cy), _couleur_graduation(i), e)
	# Urgence : cran à part, rouge, sous un espace.
	var bu := bandes[Manipulateur.URGENCE]
	var ru := Rect2(barre.position.x, bu.position.y + 2.0, barre.size.x, bu.size.y - 4.0)
	draw_rect(ru, S.ROUGE if (urgence_active or index == Manipulateur.URGENCE) else S.ROUGE_FONCE)
	draw_rect(ru.grow(-1.0), S.BLANC if index == Manipulateur.URGENCE else S.ROUGE, false, S.CONTOUR_FIN)
	_dessiner_poignee()


func _dessiner_poignee() -> void:
	var S := StyleConduite
	var cy := bandes[index].get_center().y
	if _doigt:
		cy = _y_doigt # la poignée suit le doigt
	var h := taille_poignee.y
	cy = clampf(cy, barre.position.y + h * 0.5, barre.end.y - h * 0.5)
	var xc := barre.get_center().x
	var rp := Rect2(xc - taille_poignee.x * 0.5, cy - h * 0.5, taille_poignee.x, h)
	var urg := index == Manipulateur.URGENCE
	draw_rect(rp, S.ROUGE if urg else S.JAUNE)
	draw_rect(rp.grow(-1.5), S.NOIR, false, 3.0)
	draw_line(Vector2(rp.position.x + 5.0, cy), Vector2(rp.end.x - 5.0, cy), S.BLANC if urg else S.NOIR, 2.0)
	# Petit libellé à côté de la poignée.
	if not zone_libelle.has_area():
		return
	var hl := roundf(taille_police * 1.3) + 4.0
	var rl := Rect2(zone_libelle.position.x, cy - hl * 0.5, zone_libelle.size.x, hl)
	rl.position.y = clampf(rl.position.y, 0.0, size.y - hl)
	draw_rect(rl, S.ROUGE_FONCE if urg else S.NOIR)
	draw_rect(rl.grow(-1.0), S.ROUGE if urg else S.JAUNE, false, S.CONTOUR_FIN)
	S.texte_centre(self, rl, libelle_court(index), taille_police, S.BLANC if urg else S.JAUNE)
