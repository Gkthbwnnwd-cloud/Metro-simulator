class_name TremiesStation
extends RefCounted
## Trémies d'escalier au milieu d'un quai central (Nation, ligne 6) : sol du quai percé
## (bords exacts quel que soit le découpage en tranches), parapets carrelés avec main
## courante, escalier qui descend vers un couloir sombre, panneaux suspendus.

const MARCHES := 12
const GIRON := 0.3
const HAUTEUR_MARCHE := 0.18
const H_PARAPET := 1.0
const EP_PARAPET := 0.15


## Sol du quai central entre -h et h, sauf les trémies.
static func sol_central(b: Balayage, z: Dictionary, st: Dictionary, h: float, c_sol: Color) -> void:
	var w := AccesStation.DEMI_TREMIE
	var y := SectionStation.Y_QUAI
	b.ruban(Vector2(-h, y), Vector2(-w, y), Vector2(0, 1), c_sol)
	b.ruban(Vector2(w, y), Vector2(h, y), Vector2(0, 1), c_sol)
	var trous := AccesStation.tremies(z, st)
	for i in b.pks.size() - 1:
		var p0: float = b.pks[i]
		var p1: float = b.pks[i + 1]
		var morceaux: Array = [[p0, p1]]
		for t in trous:
			var tr: Array = t
			var suite: Array = []
			for mc in morceaux:
				var s: Array = mc
				var s0: float = s[0]
				var s1: float = s[1]
				var t0: float = tr[0]
				var t1: float = tr[1]
				if t1 <= s0 or t0 >= s1:
					suite.append(s)
					continue
				if t0 > s0:
					suite.append([s0, t0])
				if t1 < s1:
					suite.append([t1, s1])
			morceaux = suite
		for mc in morceaux:
			var s: Array = mc
			var f0: float = (float(s[0]) - p0) / (p1 - p0)
			var f1: float = (float(s[1]) - p0) / (p1 - p0)
			var a0 := b.point(i, -w, y).lerp(b.point(i + 1, -w, y), f0)
			var a1 := b.point(i, w, y).lerp(b.point(i + 1, w, y), f0)
			var b1 := b.point(i, w, y).lerp(b.point(i + 1, w, y), f1)
			var b0 := b.point(i, -w, y).lerp(b.point(i + 1, -w, y), f1)
			var amb := lerpf(b.amb[i], b.amb[i + 1], (f0 + f1) * 0.5)
			b.m.quad(a0, a1, b1, b0, Vector3.UP, c_sol, amb, 0.0, Vector2(float(s[0]) - b.base_u, 0.0),
					Vector2(float(s[1]) - float(s[0]), 2.0 * w))


## Trémie centrée sur pk_t ; `seulement_panneau` : une deuxième annonce (correspondance)
## pour une trémie déjà construite, accrochée au-dessus de la première.
static func tremie(b: Balayage, z: Dictionary, st: Dictionary, pk_t: float, texte: String, fond: Color,
		seulement_panneau: bool) -> void:
	var amb := PlanLigne.AMB_STATION
	var tf := b.repere(pk_t)
	var tt := -tf.basis.z # vers les PK croissants : sens de la descente
	var xx := tf.basis.x
	var o := tf.origin
	var w := AccesStation.DEMI_TREMIE
	var l := AccesStation.DEMI_L_TREMIE
	var y_q := SectionStation.Y_QUAI
	var p := func(x: float, y: float, u: float) -> Vector3: return o + xx * x + Vector3.UP * y + tt * u
	var y_panneau := 3.75 if seulement_panneau else 3.0
	Signaletique.suspendu(b.ctx.racine, b.m, p.call(0.0, y_panneau, -l - 1.0), -tt, texte, 0.15, fond, Color(1, 1, 1),
			amb, SectionStation.Y0 + SectionStation.FLECHE)
	if seulement_panneau:
		return
	var c_mur: Color = st["c_carrelage"]
	var y_bas := y_q - float(MARCHES) * HAUTEUR_MARCHE
	for k in MARCHES:
		var u := -l + float(k) * GIRON
		var y_haut := y_q - float(k) * HAUTEUR_MARCHE
		var y_marche := y_haut - HAUTEUR_MARCHE
		b.m.quad(p.call(-w, y_marche, u), p.call(w, y_marche, u), p.call(w, y_haut, u), p.call(-w, y_haut, u), -tt,
				c_mur, amb, 0.0)
		b.m.quad(p.call(-w, y_marche, u), p.call(w, y_marche, u), p.call(w, y_marche, u + GIRON),
				p.call(-w, y_marche, u + GIRON), Vector3.UP, AccesStation.C_MARCHE, amb, 0.0)
	var u_fin := -l + float(MARCHES) * GIRON
	b.m.quad(p.call(-w, y_bas, u_fin), p.call(w, y_bas, u_fin), p.call(w, y_bas, l), p.call(-w, y_bas, l), Vector3.UP,
			AccesStation.C_MARCHE, amb * 0.7, 0.0)
	var y_par := y_q + H_PARAPET
	# Murs intérieurs (côtés et fond), couloir sombre au fond.
	for s in [-1.0, 1.0]:
		var sg: float = s
		b.m.quad(p.call(sg * w, y_bas, -l), p.call(sg * w, y_bas, l), p.call(sg * w, y_par, l), p.call(sg * w, y_par, -l),
				-xx * sg, c_mur, amb, 0.0, Vector2.ZERO, Vector2(2.0 * l, y_par - y_bas))
	b.m.quad(p.call(-w, y_bas, l), p.call(w, y_bas, l), p.call(w, y_par, l), p.call(-w, y_par, l), -tt, c_mur, amb, 0.0,
			Vector2.ZERO, Vector2(2.0 * w, y_par - y_bas))
	AccesStation.baie(b.m, Transform3D(Basis(xx, Vector3.UP, -tt), p.call(0.0, y_bas, l - 0.005)), 0.9, 1.1,
			st["c_debouche"], amb)
	# Parapets : faces extérieures, dessus, abouts côté entrée, mains courantes.
	var we := w + EP_PARAPET
	for s in [-1.0, 1.0]:
		var sg: float = s
		b.m.quad(p.call(sg * we, y_q, -l), p.call(sg * we, y_q, l + EP_PARAPET), p.call(sg * we, y_par, l + EP_PARAPET),
				p.call(sg * we, y_par, -l), xx * sg, c_mur, amb, 0.0, Vector2.ZERO, Vector2(2.0 * l, H_PARAPET))
		b.m.quad(p.call(sg * w, y_par, -l), p.call(sg * we, y_par, -l), p.call(sg * we, y_par, l + EP_PARAPET),
				p.call(sg * w, y_par, l), Vector3.UP, c_mur, amb, 0.0)
		b.m.quad(p.call(sg * w, y_q, -l), p.call(sg * we, y_q, -l), p.call(sg * we, y_par, -l), p.call(sg * w, y_par, -l),
				-tt, c_mur, amb, 0.0)
		_main_courante(b.m, p.call(sg * (w + EP_PARAPET * 0.5), y_par + 0.04, 0.0), tt, l + EP_PARAPET * 0.5, amb)
	b.m.quad(p.call(-we, y_q, l + EP_PARAPET), p.call(we, y_q, l + EP_PARAPET), p.call(we, y_par, l + EP_PARAPET),
			p.call(-we, y_par, l + EP_PARAPET), tt, c_mur, amb, 0.0)
	b.m.quad(p.call(-w, y_par, l), p.call(w, y_par, l), p.call(w, y_par, l + EP_PARAPET), p.call(-w, y_par, l + EP_PARAPET),
			Vector3.UP, c_mur, amb, 0.0)
	_main_courante(b.m, p.call(0.0, y_par + 0.04, l + EP_PARAPET * 0.5), xx, w + EP_PARAPET, amb)


## Main courante métallique (barre plate) centrée sur c, le long de `dir`.
static func _main_courante(m: MaillageMonde, c: Vector3, dir: Vector3, demi: float, amb: float) -> void:
	var bx := dir.normalized()
	var bz := Vector3.UP.cross(bx).normalized()
	m.boite_vue(Transform3D(Basis(bx, Vector3.UP, bz), c), Vector3(demi, 0.025, 0.03), AccesStation.C_MAIN, amb, 0.0)
