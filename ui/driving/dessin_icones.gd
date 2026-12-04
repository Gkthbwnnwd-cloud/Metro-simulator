class_name DessinIcones
extends RefCounted
## Icônes simples et nettes, dessinées par code (aucun pictogramme officiel).
## L'épaisseur des traits suit la taille de l'icône (petits boutons de conduite).


static func epaisseur(cote: float) -> float:
	return clampf(cote * 0.12, 2.0, 6.0)


static func dessiner(ci: CanvasItem, nom: String, zone: Rect2, c: Color) -> void:
	var cote := minf(zone.size.x, zone.size.y) * 0.85
	if cote <= 2.0:
		return
	var e := epaisseur(cote)
	var centre := zone.get_center()
	var r := Rect2(centre - Vector2(cote, cote) * 0.5, Vector2(cote, cote))
	match nom:
		"portes":
			var l := r.size.x * 0.3
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.12, 0), Vector2(l, r.size.y)), c, false, e)
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.58, 0), Vector2(l, r.size.y)), c, false, e)
		"urgence":
			_octogone(ci, r, StyleConduite.ROUGE, c, e)
		"aide":
			ci.draw_arc(centre, cote * 0.46, 0, TAU, 32, c, e)
			StyleConduite.texte_centre(ci, r, "?", maxi(12, int(cote * 0.75)), c)
		"repeter":
			_repeter(ci, r, c, e)
		"menu", "commandes":
			for i in 3:
				var y := r.position.y + r.size.y * (0.2 + 0.3 * i)
				ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), c, e)
		"vue":
			_oeil(ci, r, c, e)
		"camera":
			ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.3), Vector2(r.size.x * 0.62, r.size.y * 0.45)), c, false, e)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + r.size.x * 0.68, centre.y), Vector2(r.end.x, r.position.y + r.size.y * 0.28), Vector2(r.end.x, r.position.y + r.size.y * 0.78)]), c)
		"loupe":
			ci.draw_arc(centre - Vector2(cote, cote) * 0.12, cote * 0.3, 0, TAU, 24, c, e)
			ci.draw_line(centre + Vector2(cote, cote) * 0.1, r.end, c, e * 1.3)
		"pause":
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.2, 0), Vector2(r.size.x * 0.2, r.size.y)), c)
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.6, 0), Vector2(r.size.x * 0.2, r.size.y)), c)
		"avancer":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(centre.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), c)
		"freiner":
			ci.draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(centre.x, r.end.y)]), c)
		"phares":
			ci.draw_circle(centre, cote * 0.22, c)
			for i in 8:
				var d := Vector2.RIGHT.rotated(TAU * i / 8.0)
				ci.draw_line(centre + d * cote * 0.32, centre + d * cote * 0.48, c, e * 0.7)
		"klaxon":
			_klaxon(ci, r, c, e)
		"retour":
			ci.draw_line(Vector2(r.end.x, centre.y), Vector2(r.position.x + cote * 0.2, centre.y), c, e)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, centre.y), Vector2(r.position.x + cote * 0.35, r.position.y + cote * 0.2), Vector2(r.position.x + cote * 0.35, r.end.y - cote * 0.2)]), c)
		"ok":
			ci.draw_polyline(PackedVector2Array([r.position + Vector2(0, r.size.y * 0.55), r.position + Vector2(r.size.x * 0.38, r.size.y * 0.9), r.position + Vector2(r.size.x, r.size.y * 0.1)]), c, e * 1.3)
		"radio":
			# Poste radio : boîtier, antenne et ondes.
			var b := Rect2(r.position + Vector2(r.size.x * 0.3, r.size.y * 0.3), Vector2(r.size.x * 0.4, r.size.y * 0.7))
			ci.draw_rect(b, c, false, e)
			ci.draw_line(Vector2(b.position.x + b.size.x * 0.25, b.position.y), Vector2(b.position.x + b.size.x * 0.25, r.position.y), c, e)
			ci.draw_rect(Rect2(b.position + b.size * Vector2(0.2, 0.15), b.size * Vector2(0.6, 0.25)), c)
			for i in 2:
				var rr := cote * (0.18 + 0.14 * i)
				ci.draw_arc(Vector2(b.end.x, b.position.y + b.size.y * 0.1), rr, -PI * 0.45, -PI * 0.05, 8, c, e)
		"aiguille":
			# Aiguillage : une voie qui se sépare en deux (tracé simple, sans pictogramme officiel).
			var bas := Vector2(centre.x, r.end.y)
			var noeud := Vector2(centre.x, r.position.y + r.size.y * 0.55)
			ci.draw_line(bas, noeud, c, e)
			ci.draw_line(noeud, Vector2(centre.x, r.position.y), c, e)
			ci.draw_line(noeud, Vector2(r.end.x - cote * 0.08, r.position.y + cote * 0.08), c, e)
		"sortir":
			# Porte ouverte et flèche vers l'extérieur.
			var porte := Rect2(r.position + Vector2(r.size.x * 0.05, 0), Vector2(r.size.x * 0.42, r.size.y))
			ci.draw_rect(porte, c, false, e)
			var y := centre.y
			ci.draw_line(Vector2(porte.end.x - cote * 0.1, y), Vector2(r.end.x - cote * 0.15, y), c, e)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x, y), Vector2(r.end.x - cote * 0.3, y - cote * 0.2), Vector2(r.end.x - cote * 0.3, y + cote * 0.2)]), c)
		"replacer":
			ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.3), Vector2(r.size.x, r.size.y * 0.4)), c, false, e)
			ci.draw_line(Vector2(centre.x, r.position.y), Vector2(centre.x, r.end.y), c, e)


static func _octogone(ci: CanvasItem, r: Rect2, fond: Color, c: Color, e: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(r.get_center() + Vector2.RIGHT.rotated(TAU * (i + 0.5) / 8.0) * r.size.x * 0.5)
	ci.draw_colored_polygon(pts, fond)
	pts.append(pts[0])
	ci.draw_polyline(pts, c, maxf(2.0, e * 0.6))


static func _repeter(ci: CanvasItem, r: Rect2, c: Color, e: float) -> void:
	var rayon := r.size.x * 0.4
	ci.draw_arc(r.get_center(), rayon, 0.6, TAU - 0.2, 24, c, e)
	var bout := r.get_center() + Vector2.RIGHT.rotated(0.6) * rayon
	var u := r.size.x / 48.0 # pointe de flèche proportionnelle
	ci.draw_colored_polygon(PackedVector2Array([bout + Vector2(-14, -4) * u, bout + Vector2(12, -10) * u, bout + Vector2(4, 14) * u]), c)


## Œil ouvert : « Vue dégagée ».
static func _oeil(ci: CanvasItem, r: Rect2, c: Color, e: float) -> void:
	var centre := r.get_center()
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		pts.append(centre + Vector2(-cos(a) * r.size.x * 0.5, -sin(a) * r.size.y * 0.32))
	for i in range(1, 16):
		var a := PI * i / 16.0
		pts.append(centre + Vector2(cos(a) * r.size.x * 0.5, sin(a) * r.size.y * 0.32))
	pts.append(pts[0])
	ci.draw_polyline(pts, c, maxf(2.0, e * 0.8))
	ci.draw_circle(centre, r.size.y * 0.16, c)


static func _klaxon(ci: CanvasItem, r: Rect2, c: Color, e: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(0, r.size.y * 0.35), r.position + Vector2(r.size.x * 0.3, r.size.y * 0.35),
		r.position + Vector2(r.size.x * 0.75, r.size.y * 0.05), r.position + Vector2(r.size.x * 0.75, r.size.y * 0.95),
		r.position + Vector2(r.size.x * 0.3, r.size.y * 0.65), r.position + Vector2(0, r.size.y * 0.65)]), c)
	ci.draw_arc(r.position + Vector2(r.size.x * 0.75, r.size.y * 0.5), r.size.x * 0.2, -0.9, 0.9, 12, c, e * 0.7)
