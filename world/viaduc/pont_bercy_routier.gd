class_name PontBercyRoutier
extends RefCounted
## Étage routier du pont de Bercy : chaussées de part et d'autre des arcades du métro,
## trottoirs, parapets à réverbères ; sous la chaussée, cinq arches surbaissées en pierre
## sur la Seine (pk_eau des données), piles à avant-becs arrondis, médaillons ronds
## sculptés dans les écoinçons, corniche. Les culées ferment le pont sur les deux rives.

const DEMI_LARGEUR := 20.0 # 40 m de largeur totale (fiche)
const X_TROTTOIR := 17.2
const NB_ARCHES := 5
const DEMI_PILE := 1.9
const SEGMENTS := 12
const ESPACE_REVERBERES := 22.0
const C_ASPHALTE := OutilsAirLibre.C_ASPHALTE
const C_TROTTOIR := OutilsAirLibre.C_TROTTOIR
const C_PIERRE := OutilsAirLibre.C_PIERRE
const C_SOMBRE := OutilsAirLibre.C_PIERRE_SOMBRE
const C_BETON := Color(0.62, 0.6, 0.57, 0.375) # BETON nu (sous-face du doublement de 1992)


static func construire(b: Balayage, sec: Dictionary, y_route: float) -> void:
	_chaussees(b, y_route)
	var ligne := b.plan.ligne
	var eau_abs := float(sec.get("altitude_eau_ngf_m", ligne.altitude_reference_ngf - 16.0)) - ligne.altitude_reference_ngf
	var pk_eau: Array = sec.get("pk_eau", [float(sec.get("pk_debut", b.pk_a)) + 10.0, float(sec.get("pk_fin", b.pk_b)) - 10.0])
	var e0: float = float(pk_eau[0])
	var e1: float = float(pk_eau[1])
	var travee := (e1 - e0) / float(NB_ARCHES)
	# Culées : pleines entre le bout du pont et la première (dernière) arche.
	var culees := [[float(sec.get("pk_debut", b.pk_a)), e0], [e1, float(sec.get("pk_fin", b.pk_b))]]
	for k in NB_ARCHES:
		var a0 := e0 + float(k) * travee + (DEMI_PILE if k > 0 else 0.0)
		var a1 := e0 + float(k + 1) * travee - (DEMI_PILE if k < NB_ARCHES - 1 else 0.0)
		_arche(b, a0, a1, y_route, eau_abs)
		if k > 0:
			_pile(b, e0 + float(k) * travee, y_route, eau_abs)
	for cu in culees:
		var c: Array = cu
		_plein(b, float(c[0]), float(c[1]), y_route, eau_abs - 1.0)


static func _p(tf: Transform3D, x: float, y: float) -> Vector3:
	return tf.origin + tf.basis.x * x + Vector3.UP * y


## Chaussées, trottoirs, bordures, parapets, corniche et réverbères (deux côtés).
static func _chaussees(b: Balayage, y: float) -> void:
	var xa := PontBercy.X_EXT
	b.ruban(Vector2(-PontBercy.X_INT, y), Vector2(PontBercy.X_INT, y), Vector2(0, 1), C_TROTTOIR)
	for s in [-1.0, 1.0]:
		var sg: float = s
		b.ruban(Vector2(sg * xa, y), Vector2(sg * X_TROTTOIR, y), Vector2(0, 1), C_ASPHALTE)
		b.ruban(Vector2(sg * X_TROTTOIR, y), Vector2(sg * X_TROTTOIR, y + 0.15), Vector2(-sg, 0), C_SOMBRE)
		b.ruban(Vector2(sg * X_TROTTOIR, y + 0.15), Vector2(sg * (DEMI_LARGEUR - 0.45), y + 0.15), Vector2(0, 1), C_TROTTOIR)
		# Marquage : ligne de rive blanche discontinue.
		b.ruban(Vector2(sg * (X_TROTTOIR - 0.5), y + 0.01), Vector2(sg * (X_TROTTOIR - 0.65), y + 0.01), Vector2(0, 1),
				Color(0.85, 0.85, 0.82, 0.0))
		# Parapet plein en pierre et corniche du pont.
		var xp := sg * (DEMI_LARGEUR - 0.45)
		var xq := sg * DEMI_LARGEUR
		b.ruban(Vector2(xp, y + 0.15), Vector2(xp, y + 1.05), Vector2(-sg, 0), C_PIERRE)
		b.ruban(Vector2(xp - sg * 0.05, y + 1.05), Vector2(xq + sg * 0.05, y + 1.05), Vector2(0, 1), C_PIERRE)
		b.ruban(Vector2(xq, y - 0.15), Vector2(xq, y + 1.05), Vector2(sg, 0), C_PIERRE)
		b.ruban(Vector2(xq, y - 0.15), Vector2(xq + sg * 0.3, y - 0.15), Vector2(0, -1), C_SOMBRE)
		b.ruban(Vector2(xq + sg * 0.3, y - 0.15), Vector2(xq + sg * 0.3, y - 0.6), Vector2(sg, 0), C_SOMBRE)
		b.ruban(Vector2(xq + sg * 0.3, y - 0.6), Vector2(xq, y - 0.6), Vector2(0, -1), C_SOMBRE)
		for pk in b.multiples(ESPACE_REVERBERES, 6.0 if sg > 0.0 else 17.0):
			var tf := b.repere(pk)
			OutilsAirLibre.reverbere(b.m, _p(tf, sg * (DEMI_LARGEUR - 0.25), y + 1.05), -tf.basis.x * sg, 4.2,
					b.plan.ambiance(pk))


## Arche surbaissée (arc de cercle) entre les PK a0 et a1 : intrados sur toute la largeur,
## tympans (écoinçons) sur les deux parements, bandeau d'archivolte.
static func _arche(b: Balayage, a0: float, a1: float, y_route: float, eau_abs: float) -> void:
	var lo := maxf(a0, b.pk_a)
	var hi := minf(a1, b.pk_b)
	if hi <= lo:
		return
	var portee := a1 - a0
	var milieu := (a0 + a1) * 0.5
	var rail_m := b.plan.ligne.position_axe(milieu).y
	var y_n := eau_abs - rail_m + 1.4 # naissance au-dessus de l'eau
	var y_c := y_route - 1.0 # clé sous la chaussée
	var f := maxf(y_c - y_n, 0.8)
	var r := (portee * portee * 0.25 + f * f) / (2.0 * f)
	var yc := y_c - r # centre du cercle
	var m := b.m
	var top := y_route - 0.15
	var amb := b.plan.ambiance(milieu)
	for j in SEGMENTS:
		var q0 := lerpf(a0, a1, float(j) / float(SEGMENTS))
		var q1 := lerpf(a0, a1, float(j + 1) / float(SEGMENTS))
		if q1 <= lo or q0 >= hi:
			continue
		q0 = maxf(q0, lo)
		q1 = minf(q1, hi)
		var y0 := yc + sqrt(maxf(r * r - pow(q0 - milieu, 2.0), 0.0))
		var y1 := yc + sqrt(maxf(r * r - pow(q1 - milieu, 2.0), 0.0))
		var t0 := b.repere(q0)
		var t1 := b.repere(q1)
		var n := (Vector3.UP * (yc - (y0 + y1) * 0.5) + t0.basis.z * ((q0 + q1) * 0.5 - milieu)).normalized()
		m.quad(_p(t0, -DEMI_LARGEUR, y0), _p(t0, DEMI_LARGEUR, y0), _p(t1, DEMI_LARGEUR, y1), _p(t1, -DEMI_LARGEUR, y1),
				n, C_BETON, amb, 0.0, Vector2(q0 - b.base_u, 0.0), Vector2(q1 - q0, DEMI_LARGEUR * 2.0))
		for s in [-1.0, 1.0]:
			var sg: float = s
			var x := sg * DEMI_LARGEUR
			var dehors := t0.basis.x * sg
			m.quad(_p(t0, x, y0), _p(t1, x, y1), _p(t1, x, top), _p(t0, x, top), dehors, C_PIERRE, amb, 0.0,
					Vector2(q0 - b.base_u, y0), Vector2(q1 - q0, top - y0))
			# Archivolte : bandeau de claveaux en léger relief.
			var xa := x + sg * 0.12
			m.quad(_p(t0, xa, y0), _p(t1, xa, y1), _p(t1, xa, y1 + 0.7), _p(t0, xa, y0 + 0.7), dehors, C_SOMBRE, amb, 0.0)


## Pile en rivière (axe pk) : fût sur toute la largeur, avant-becs arrondis sur les deux
## faces, chapeau, médaillon sculpté dans l'écoinçon au-dessus.
static func _pile(b: Balayage, pk: float, y_route: float, eau_abs: float) -> void:
	if pk < b.pk_a - DEMI_PILE or pk >= b.pk_b + DEMI_PILE:
		return
	var tf := b.repere(clampf(pk, b.pk_a, b.pk_b))
	var y_eau := eau_abs - b.plan.ligne.position_axe(pk).y
	var amb := b.plan.ambiance(clampf(pk, b.pk_a, b.pk_b))
	var lo := maxf(pk - DEMI_PILE, b.pk_a)
	var hi := minf(pk + DEMI_PILE, b.pk_b)
	if hi > lo:
		_plein(b, lo, hi, y_route, y_eau + b.plan.ligne.position_axe(pk).y - 1.0)
	if pk < b.pk_a or pk >= b.pk_b:
		return
	var y_haut := y_eau + 2.6
	for s in [-1.0, 1.0]:
		var sg: float = s
		var dehors := tf.basis.x * sg
		var long := -tf.basis.z
		var centre := _p(tf, sg * DEMI_LARGEUR, y_eau - 1.0)
		# Avant-bec : demi-prisme à 6 pans, puis chapeau en pierre plus sombre.
		var base := b.m.sommets.size()
		for k in 7:
			var ang := PI * float(k) / 6.0
			var d := long * cos(ang) + dehors * sin(ang)
			b.m.sommet(centre + d * DEMI_PILE, d, C_PIERRE, Vector2(float(k) * 1.0, 0.0), amb, 0.0)
			b.m.sommet(centre + d * DEMI_PILE + Vector3.UP * (y_haut - y_eau + 1.0), d, C_PIERRE,
					Vector2(float(k) * 1.0, y_haut - y_eau + 1.0), amb, 0.0)
		for k in 6:
			var j := base + k * 2
			b.m.quad_idx(j, j + 1, j + 3, j + 2)
		var cap := centre + Vector3.UP * (y_haut - y_eau + 1.15) + dehors * (DEMI_PILE * 0.45)
		b.m.boite(Transform3D(Basis(long, Vector3.UP, dehors), cap), Vector3(DEMI_PILE, 0.15, DEMI_PILE * 0.6),
				C_SOMBRE, amb, 0.0)
		# Médaillon : disque sculpté entouré d'une couronne, au-dessus de la pile.
		var y_med := (y_haut + y_route) * 0.5 + 0.2
		var tf_med := Transform3D(Basis(long, Vector3.UP, dehors), _p(tf, sg * (DEMI_LARGEUR + 0.06), y_med))
		b.m.disque(tf_med, 1.15, 16, C_SOMBRE, amb, 0.0)
		tf_med.origin += dehors * 0.05
		b.m.disque(tf_med, 0.85, 16, C_PIERRE, amb, 0.0)


## Maçonnerie pleine entre deux PK (culées, fûts des piles) : parements, et faces en
## travers aux extrémités ; du bas `y_bas_abs` (altitude) jusque sous la chaussée.
static func _plein(b: Balayage, a: float, c: float, y_route: float, y_bas_abs: float) -> void:
	var lo := maxf(a, b.pk_a)
	var hi := minf(c, b.pk_b)
	if hi <= lo:
		return
	var t0 := b.repere(lo)
	var t1 := b.repere(hi)
	var y0 := y_bas_abs - b.plan.ligne.position_axe(lo).y
	var y1 := y_bas_abs - b.plan.ligne.position_axe(hi).y
	var top := y_route - 0.15
	var amb := b.plan.ambiance((lo + hi) * 0.5)
	for s in [-1.0, 1.0]:
		var sg: float = s
		var x := sg * DEMI_LARGEUR
		b.m.quad(_p(t0, x, y0), _p(t1, x, y1), _p(t1, x, top), _p(t0, x, top), t0.basis.x * sg, C_PIERRE, amb, 0.0,
				Vector2(lo - b.base_u, y0), Vector2(hi - lo, top - y0))
	for e in [[a, t0, y0, 1.0], [c, t1, y1, -1.0]]:
		var ed: Array = e
		if float(ed[0]) < b.pk_a or float(ed[0]) > b.pk_b:
			continue
		var tf: Transform3D = ed[1]
		var yb: float = ed[2]
		var n: Vector3 = tf.basis.z * float(ed[3])
		b.m.quad(_p(tf, -DEMI_LARGEUR, yb), _p(tf, DEMI_LARGEUR, yb), _p(tf, DEMI_LARGEUR, top), _p(tf, -DEMI_LARGEUR, top),
				n, C_PIERRE, amb, 0.0, Vector2(0.0, yb), Vector2(DEMI_LARGEUR * 2.0, top - yb))
