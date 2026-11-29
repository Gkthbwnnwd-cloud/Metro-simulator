class_name PontBercy
extends RefCounted
## Pont de Bercy (docs/ligne6/stations/pont_de_bercy.md) : pont en pierre à deux étages.
## Étage du métro (ici) : deux longues arcades en pierre de taille claire, arcs en plein
## cintre sur piles massives à bossages, une lanterne sur potence par pile côté chaussée ;
## entre les deux arcades, passage couvert sous un tablier métallique gris foncé ; au
## sommet, corniche moulurée et balustrade de pierre à balustres. Étage routier et arches
## sur la Seine : PontBercyRoutier.

const RAIL_SUR_ROUTE := 8.0 # m (estimation des données : 8,5 ; fiche : 7 à 8)
const PAS_ARCADE := 4.5 # m entre deux piles de l'arcade (≈ 36 arcs sur 160 m)
const DEMI_PILE := 0.62
const X_INT := 3.0 # face intérieure des piles (côté passage)
const X_EXT := 4.45 # parement extérieur de l'arcade
const H_NAISSANCE := 4.1 # naissance des arcs au-dessus de la chaussée
const Y_CORNICHE := -0.75 # dessous de la corniche (rail = 0)
const Y_BALUSTRADE := Vector2(-0.3, 0.95) # bas du socle, haut de la tablette
const ESPACE_BALUSTRES := 0.3
const SEGMENTS_ARC := 8

const C_PIERRE := OutilsAirLibre.C_PIERRE
const C_JOINT := OutilsAirLibre.C_PIERRE_SOMBRE
const C_TABLIER := Color(0.24, 0.25, 0.26, 0.5) # ACIER gris foncé (sous-face du tablier)


## `sec` : la section "pont" des données (pk_eau, altitude de l'eau…).
static func construire(b: Balayage, sec: Dictionary) -> void:
	OutilsAirLibre.ballast(b, X_EXT - 0.4)
	SectionVoie.voies(b)
	var y_route := -RAIL_SUR_ROUTE
	var debut := float(sec.get("pk_debut", b.pk_a))
	for s in [-1.0, 1.0]:
		var sg: float = s
		_arcade(b, sg, y_route, debut)
		_corniche_balustrade(b, sg, debut)
	# Tablier métallique du métro vu du passage couvert : sous-face et longerons.
	b.ruban(Vector2(-X_INT, -1.15), Vector2(X_INT, -1.15), Vector2(0, -1), C_TABLIER)
	for xv in [-1.65, 1.65]:
		var x: float = xv
		b.caisson(x - 0.22, x + 0.22, -1.75, -1.15, C_TABLIER)
		b.ruban(Vector2(x - 0.22, -1.75), Vector2(x + 0.22, -1.75), Vector2(0, -1), C_TABLIER)
	for pk in b.multiples(PAS_ARCADE, fmod(debut, PAS_ARCADE)):
		var tf := b.repere(pk)
		b.m.boite(Transform3D(Basis(tf.basis.x, Vector3.UP, tf.basis.z), tf.origin + Vector3.UP * -1.45),
				Vector3(X_INT, 0.3, 0.12), C_TABLIER, b.plan.ambiance(pk), 0.0)
	PontBercyRoutier.construire(b, sec, y_route)


static func _pt(b: Balayage, pk: float, x: float, y: float) -> Vector3:
	return _p(b.repere(pk), x, y)


static func _p(tf: Transform3D, x: float, y: float) -> Vector3:
	return tf.origin + tf.basis.x * x + Vector3.UP * y


## Arcade côté sg : piles (parement et tableaux), intrados des arcs, tympans au-dessus.
static func _arcade(b: Balayage, sg: float, y_route: float, debut: float) -> void:
	var m := b.m
	var y_n := y_route + H_NAISSANCE
	var xe := sg * X_EXT
	var xi := sg * X_INT
	var rayon := PAS_ARCADE * 0.5 - DEMI_PILE
	var dehors := Vector3.ZERO
	var k0 := floori((b.pk_a - debut) / PAS_ARCADE) - 1
	var k1 := ceili((b.pk_b - debut) / PAS_ARCADE)
	for k in range(k0, k1 + 1):
		var c := debut + float(k) * PAS_ARCADE # axe d'une pile
		var amb := b.plan.ambiance(clampf(c, b.pk_a, b.pk_b))
		var tf := b.repere(clampf(c, b.pk_a, b.pk_b))
		dehors = tf.basis.x * sg
		# Pile : parement de la chaussée à la corniche, découpé au morceau.
		var p0 := maxf(c - DEMI_PILE, b.pk_a)
		var p1 := minf(c + DEMI_PILE, b.pk_b)
		if p1 > p0:
			var tp0 := b.repere(p0)
			var tp1 := b.repere(p1)
			m.quad(_p(tp0, xe, y_route), _p(tp1, xe, y_route), _p(tp1, xe, Y_CORNICHE),
					_p(tp0, xe, Y_CORNICHE), dehors, C_PIERRE, amb, 0.0,
					Vector2(p0 - b.base_u, y_route), Vector2(p1 - p0, Y_CORNICHE - y_route))
		if p1 > p0 and c >= b.pk_a and c < b.pk_b:
			# Bossages : trois rangs de blocs saillants sur le parement de la pile.
			for r in 3:
				var y := y_route + 0.6 + float(r) * 1.2
				var centre := _pt(b, (p0 + p1) * 0.5, xe + sg * 0.06, y)
				m.boite_vue(Transform3D(Basis(tf.basis.z, Vector3.UP, dehors), centre),
						Vector3((p1 - p0) * 0.5 - 0.04, 0.5, 0.06), C_JOINT, amb, 0.0)
			OutilsAirLibre.lanterne(m, _pt(b, (p0 + p1) * 0.5, xe + sg * 0.12, y_route + 3.7), dehors, amb)
		# Tableaux de la pile (faces en long) jusqu'à la naissance de l'arc.
		for bord in [[c - DEMI_PILE, -1.0], [c + DEMI_PILE, 1.0]]:
			var bd: Array = bord
			var pk_b: float = bd[0]
			if pk_b < b.pk_a or pk_b > b.pk_b:
				continue
			var nb: Vector3 = -tf.basis.z * float(bd[1])
			var tb := b.repere(pk_b)
			m.quad(_p(tb, xi, y_route), _p(tb, xe, y_route), _p(tb, xe, y_n), _p(tb, xi, y_n), nb, C_PIERRE, amb, 0.0, Vector2(0, y_route), Vector2(1.45, H_NAISSANCE))
		# Arc entre cette pile et la suivante : intrados et tympan (parement au-dessus).
		var o0 := c + DEMI_PILE
		var cc := c + PAS_ARCADE * 0.5
		for j in SEGMENTS_ARC:
			var a0 := PI * (1.0 - float(j) / float(SEGMENTS_ARC))
			var a1 := PI * (1.0 - float(j + 1) / float(SEGMENTS_ARC))
			var q0 := cc + cos(a0) * rayon
			var q1 := cc + cos(a1) * rayon
			if q0 < b.pk_a or q1 > b.pk_b or q0 < o0 - 0.01:
				continue
			var y0 := y_n + sin(a0) * rayon
			var y1 := y_n + sin(a1) * rayon
			var t0 := b.repere(q0)
			var t1 := b.repere(q1)
			var n_int := -Vector3.UP * (sin(a0) + sin(a1)) * 0.5 + t0.basis.z * (cos(a0) + cos(a1)) * 0.5
			m.quad(_p(t0, xi, y0), _p(t0, xe, y0), _p(t1, xe, y1), _p(t1, xi, y1),
					n_int.normalized(), C_PIERRE, amb, 0.0)
			m.quad(_p(t0, xe, y0), _p(t1, xe, y1), _p(t1, xe, Y_CORNICHE), _p(t0, xe, Y_CORNICHE),
					dehors, C_PIERRE, amb, 0.0, Vector2(q0 - b.base_u, y0), Vector2(q1 - q0, Y_CORNICHE - y0))
		# Clé d'arc saillante.
		if cc >= b.pk_a and cc < b.pk_b:
			m.boite_vue(Transform3D(Basis(tf.basis.z, Vector3.UP, dehors), _pt(b, cc, xe + sg * 0.05, y_n + rayon + 0.15)),
					Vector3(0.2, 0.3, 0.06), C_JOINT, amb, 0.0)


## Corniche moulurée en encorbellement, socle, balustres et tablette de la balustrade.
static func _corniche_balustrade(b: Balayage, sg: float, debut: float) -> void:
	var xe := sg * X_EXT
	var n_ext := Vector2(sg, 0)
	# Corniche : trois ressauts (dessous, face, dessus en glacis).
	b.ruban(Vector2(xe, Y_CORNICHE), Vector2(xe + sg * 0.25, Y_CORNICHE), Vector2(0, -1), C_JOINT)
	b.ruban(Vector2(xe + sg * 0.25, Y_CORNICHE), Vector2(xe + sg * 0.25, Y_CORNICHE + 0.28), n_ext, C_PIERRE)
	b.ruban(Vector2(xe + sg * 0.25, Y_CORNICHE + 0.28), Vector2(xe + sg * 0.12, Y_BALUSTRADE.x), Vector2(sg, 1).normalized(), C_PIERRE)
	# Socle plein de la balustrade (deux faces et dessus).
	var x0 := sg * (X_EXT - 0.4)
	var x1 := sg * (X_EXT + 0.1)
	b.ruban(Vector2(x0, SectionVoie.Y_SOL), Vector2(x0, Y_BALUSTRADE.x + 0.35), Vector2(-sg, 0), C_PIERRE)
	b.ruban(Vector2(x1, Y_BALUSTRADE.x), Vector2(x1, Y_BALUSTRADE.x + 0.35), n_ext, C_PIERRE)
	b.ruban(Vector2(x0, Y_BALUSTRADE.x + 0.35), Vector2(x1, Y_BALUSTRADE.x + 0.35), Vector2(0, 1), C_PIERRE)
	# Tablette (main courante en pierre) : dessous, faces, dessus.
	var yt := Y_BALUSTRADE.y
	b.ruban(Vector2(x0 - sg * 0.04, yt - 0.16), Vector2(x1 + sg * 0.04, yt - 0.16), Vector2(0, -1), C_JOINT)
	b.ruban(Vector2(x0 - sg * 0.04, yt - 0.16), Vector2(x0 - sg * 0.04, yt), Vector2(-sg, 0), C_PIERRE)
	b.ruban(Vector2(x1 + sg * 0.04, yt - 0.16), Vector2(x1 + sg * 0.04, yt), n_ext, C_PIERRE)
	b.ruban(Vector2(x0 - sg * 0.04, yt), Vector2(x1 + sg * 0.04, yt), Vector2(0, 1), C_PIERRE)
	# Balustres (galbe : partie basse plus large) ; dé plein au droit de chaque pile.
	var y_bas := Y_BALUSTRADE.x + 0.35
	var h := yt - 0.16 - y_bas
	var xm := sg * (X_EXT - 0.15)
	for pk in b.multiples(ESPACE_BALUSTRES, 0.15):
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var face := Basis(tf.basis.z, Vector3.UP, tf.basis.x * sg)
		var pied := tf.origin + tf.basis.x * xm + Vector3.UP * y_bas
		var de := absf(fposmod(pk - debut + PAS_ARCADE * 0.5, PAS_ARCADE) - PAS_ARCADE * 0.5) < ESPACE_BALUSTRES * 0.6
		if de:
			b.m.boite_vue(Transform3D(face, pied + Vector3.UP * h * 0.5), Vector3(0.22, h * 0.5, 0.24), C_PIERRE, amb, 0.0)
			continue
		b.m.panneau(Transform3D(face, pied + Vector3.UP * h * 0.3), Vector2(0.075, h * 0.3), C_PIERRE, amb, 0.0)
		b.m.panneau(Transform3D(face, pied + Vector3.UP * h * 0.78), Vector2(0.045, h * 0.22), C_PIERRE, amb, 0.0)
		var lat := Basis(tf.basis.x * sg, Vector3.UP, -tf.basis.z)
		b.m.panneau(Transform3D(lat, pied + Vector3.UP * h * 0.3), Vector2(0.075, h * 0.3), C_JOINT, amb, 0.0)
