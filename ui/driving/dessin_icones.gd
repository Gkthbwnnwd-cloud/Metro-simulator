class_name DessinIcones
extends RefCounted
## Icônes simples et épaisses, dessinées par code (aucun pictogramme officiel).

const EPAISSEUR := 6.0


static func dessiner(ci: CanvasItem, nom: String, zone: Rect2, c: Color) -> void:
	var cote := minf(zone.size.x, zone.size.y) * 0.8
	var centre := zone.get_center()
	var r := Rect2(centre - Vector2(cote, cote) * 0.5, Vector2(cote, cote))
	match nom:
		"portes":
			_portes(ci, r, c)
		"urgence":
			_octogone(ci, r, StyleConduite.ROUGE, c)
		"aide":
			_cercle_texte(ci, r, "?", c)
		"repeter":
			_repeter(ci, r, c)
		"commandes":
			for i in 3:
				var y := r.position.y + r.size.y * (0.25 + 0.25 * i)
				ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), c, EPAISSEUR)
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
				ci.draw_line(centre + d * cote * 0.32, centre + d * cote * 0.48, c, EPAISSEUR * 0.7)
		"klaxon":
			ci.draw_colored_polygon(PackedVector2Array([
				r.position + Vector2(0, r.size.y * 0.35), r.position + Vector2(r.size.x * 0.3, r.size.y * 0.35),
				r.position + Vector2(r.size.x * 0.75, r.size.y * 0.05), r.position + Vector2(r.size.x * 0.75, r.size.y * 0.95),
				r.position + Vector2(r.size.x * 0.3, r.size.y * 0.65), r.position + Vector2(0, r.size.y * 0.65)]), c)
			ci.draw_arc(r.position + Vector2(r.size.x * 0.75, r.size.y * 0.5), r.size.x * 0.2, -0.9, 0.9, 12, c, EPAISSEUR * 0.7)
		"retour":
			ci.draw_line(Vector2(r.end.x, centre.y), Vector2(r.position.x + 8, centre.y), c, EPAISSEUR)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, centre.y), Vector2(r.position.x + cote * 0.35, r.position.y + cote * 0.2), Vector2(r.position.x + cote * 0.35, r.end.y - cote * 0.2)]), c)
		"ok":
			ci.draw_polyline(PackedVector2Array([r.position + Vector2(0, r.size.y * 0.55), r.position + Vector2(r.size.x * 0.38, r.size.y * 0.9), r.position + Vector2(r.size.x, r.size.y * 0.1)]), c, EPAISSEUR * 1.3)
		"replacer":
			ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.3), Vector2(r.size.x, r.size.y * 0.4)), c, false, EPAISSEUR)
			ci.draw_line(Vector2(centre.x, r.position.y), Vector2(centre.x, r.end.y), c, EPAISSEUR)


static func _portes(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var l := r.size.x * 0.3
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.12, 0), Vector2(l, r.size.y)), c, false, EPAISSEUR)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.58, 0), Vector2(l, r.size.y)), c, false, EPAISSEUR)


static func _octogone(ci: CanvasItem, r: Rect2, fond: Color, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(r.get_center() + Vector2.RIGHT.rotated(TAU * (i + 0.5) / 8.0) * r.size.x * 0.5)
	ci.draw_colored_polygon(pts, fond)
	pts.append(pts[0])
	ci.draw_polyline(pts, c, EPAISSEUR * 0.6)


static func _cercle_texte(ci: CanvasItem, r: Rect2, t: String, c: Color) -> void:
	ci.draw_arc(r.get_center(), r.size.x * 0.46, 0, TAU, 32, c, EPAISSEUR * 0.8)
	StyleConduite.texte_centre(ci, r, t, int(r.size.y * 0.75), c)


static func _repeter(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var rayon := r.size.x * 0.4
	ci.draw_arc(r.get_center(), rayon, 0.6, TAU - 0.2, 24, c, EPAISSEUR)
	var bout := r.get_center() + Vector2.RIGHT.rotated(0.6) * rayon
	ci.draw_colored_polygon(PackedVector2Array([bout + Vector2(-14, -4), bout + Vector2(12, -10), bout + Vector2(4, 14)]), c)
