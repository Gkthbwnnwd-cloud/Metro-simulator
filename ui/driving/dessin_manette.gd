class_name DessinManette
extends RefCounted
## Dessin original (par code) de la manette « simulateur » : plaque métallique grise à coins
## arrondis et 4 vis, fente sombre arrondie avec léger relief, graduations discrètes de
## chaque côté, poignée horizontale en T (barre cylindrique, embouts plus foncés, reflet).

const METAL := Color(0.56, 0.57, 0.6)
const METAL_FONCE := Color(0.3, 0.31, 0.34)
const METAL_CLAIR := Color(0.85, 0.86, 0.88)
const FENTE := Color(0.06, 0.06, 0.07)


static func _boite(fond: Color, bord: Color, rayon: int, epaisseur: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fond
	b.border_color = bord
	b.set_border_width_all(epaisseur)
	b.set_corner_radius_all(rayon)
	b.anti_aliasing = true
	return b


## Plaque, vis, fente et graduations. bandes : une par cran (coordonnées locales).
static func plaque(ci: CanvasItem, r: Rect2, fente: Rect2, bandes: Array[Rect2], index: int) -> void:
	var S := StyleConduite
	ci.draw_style_box(_boite(METAL, METAL_FONCE, 8, 2), r)
	# 4 vis aux coins.
	var e := minf(8.0, r.size.x * 0.18)
	for c in [r.position + Vector2(e, e), Vector2(r.end.x - e, r.position.y + e),
			Vector2(r.position.x + e, r.end.y - e), r.end - Vector2(e, e)]:
		var cv: Vector2 = c
		ci.draw_circle(cv, 3.5, METAL_FONCE)
		ci.draw_line(cv - Vector2(2.5, 0), cv + Vector2(2.5, 0), METAL_CLAIR, 1.0)
	# Fente arrondie, noir mat, léger relief (bord clair à droite, ombre à gauche).
	ci.draw_style_box(_boite(FENTE, Color(0, 0, 0), int(fente.size.x * 0.5), 1), fente)
	ci.draw_line(Vector2(fente.end.x + 1.0, fente.position.y + 6.0), Vector2(fente.end.x + 1.0, fente.end.y - 6.0), METAL_CLAIR, 1.5)
	# Graduations discrètes de chaque côté de la fente.
	var l := maxf(4.0, (r.size.x - fente.size.x) * 0.5 - e - 2.0)
	for i in mini(bandes.size(), Manipulateur.CRANS.size()):
		var cy := bandes[i].get_center().y
		var neutre := i == Manipulateur.NEUTRE
		var lt := l + (3.0 if neutre else 0.0)
		var couleur := S.NOIR
		if i == Manipulateur.URGENCE:
			couleur = S.ROUGE_FONCE
		elif neutre:
			couleur = S.BLANC
		for sens in [-1.0, 1.0]:
			var s: float = sens
			var x0 := fente.get_center().x + s * (fente.size.x * 0.5 + 2.0)
			var a := Vector2(x0, cy)
			var b := Vector2(x0 + s * lt, cy)
			if i == index:
				ci.draw_line(a, b, S.NOIR, 5.0)
				ci.draw_line(a, b, S.JAUNE, 3.0)
			else:
				ci.draw_line(a, b, couleur, 3.0 if neutre or i == Manipulateur.URGENCE else 2.0)


## Poignée horizontale en T centrée sur rp (embouts rouges en urgence).
static func poignee(ci: CanvasItem, rp: Rect2, urgence: bool) -> void:
	var S := StyleConduite
	var h := rp.size.y
	ci.draw_style_box(_boite(METAL, S.NOIR, int(h * 0.45), 2), rp)
	# Volume cylindrique : bande sombre en bas, reflet clair en haut.
	ci.draw_rect(Rect2(rp.position.x + h * 0.4, rp.position.y + h * 0.62, rp.size.x - h * 0.8, h * 0.22), METAL_FONCE)
	ci.draw_rect(Rect2(rp.position.x + h * 0.4, rp.position.y + h * 0.2, rp.size.x - h * 0.8, h * 0.16), METAL_CLAIR)
	# Embouts plus foncés.
	var we := rp.size.x * 0.17
	var embout := S.ROUGE if urgence else METAL_FONCE
	for x in [rp.position.x, rp.end.x - we]:
		var xe: float = x
		ci.draw_style_box(_boite(embout, S.NOIR, int(h * 0.45), 2), Rect2(xe, rp.position.y, we, h))
	# Repère central (là où la poignée entre dans la fente).
	ci.draw_line(Vector2(rp.get_center().x, rp.position.y + 3.0), Vector2(rp.get_center().x, rp.end.y - 3.0), S.NOIR, 2.0)
