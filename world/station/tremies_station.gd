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


## Trémie centrée sur pk_t ; `ac` : l'accès du style ({texte, pictos, fleche}) ;
## `seulement_panneau` : une deuxième annonce (correspondance) pour une trémie déjà
## construite, accrochée au-dessus de la première.
static func tremie(b: Balayage, z: Dictionary, st: Dictionary, pk_t: float, ac: Dictionary, fond: Color,
		seulement_panneau: bool) -> void:
	var texte := str(ac["texte"])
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
	panneau_acces(b, p.call(0.0, y_panneau, -l - 1.0), -tt, ac, fond, amb, o.y + SectionStation.Y0 + SectionStation.FLECHE)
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


## Panneau d'un accès : pictogrammes (PictosStation) si le style en donne, sinon texte.
## `y_plafond` : y (repère du morceau) de la voûte au-dessus du panneau.
static func panneau_acces(b: Balayage, centre: Vector3, face: Vector3, ac: Dictionary, fond: Color, amb: float,
		y_plafond: float) -> void:
	var pictos: Array = ac.get("pictos", [])
	if pictos.is_empty():
		Signaletique.suspendu(b.ctx.racine, b.m, centre, face, str(ac["texte"]), 0.15, fond, Color(1, 1, 1), amb,
				y_plafond)
	else:
		PictosStation.panneau(b.ctx.racine, b.m, centre, face, pictos, str(ac.get("fleche", "")), 0.42, amb,
				y_plafond)


## Escalier montant de bout de quai central (Nation, photo nation_01 : au fond du quai,
## dans l'axe, une volée monte entre deux murets vers une baie dans le mur de tête).
const MARCHES_BOUT := 14
const H_MARCHE_BOUT := 0.16
const DEMI_L_BOUT := 1.4 # largeur 2,8 m
const RECUL_BOUT := 0.4 # m entre la dernière marche et le bout du quai


static func longueur_escalier_bout() -> float:
	return float(MARCHES_BOUT) * GIRON + RECUL_BOUT


## Construit les escaliers de bout de quai (accès de type "escalier_bout") de ce morceau.
static func escaliers_de_bout(b: Balayage, z: Dictionary, st: Dictionary) -> void:
	if not AccesStation.a_des_tremies(z, st):
		return
	var fait := {}
	for groupe in [[st["sorties"], AccesStation.C_SORTIE], [st["correspondances"], AccesStation.C_CORRESP]]:
		var gr: Array = groupe
		for e in gr[0]:
			var ac: Dictionary = e
			if str(ac["type"]) != "escalier_bout":
				continue
			var d := 1.0 if float(ac["f"]) >= 0.0 else -1.0
			var bout := float(z["pk"]) + d * float(z["demi_quai"])
			var pk_pied := bout - d * longueur_escalier_bout()
			if pk_pied < b.pk_a or pk_pied >= b.pk_b:
				continue
			if fait.has(d):
				_panneau_bout(b, z, st, bout, d, ac, gr[1], 3.95)
				continue
			fait[d] = true
			_escalier_bout(b, z, st, bout, d)
			_panneau_bout(b, z, st, bout, d, ac, gr[1], 3.3)


static func _panneau_bout(b: Balayage, z: Dictionary, st: Dictionary, bout: float, d: float, ac: Dictionary,
		fond: Color, y: float) -> void:
	var tf := b.repere(bout - d * (longueur_escalier_bout() + 1.0))
	panneau_acces(b, tf.origin + Vector3.UP * y, tf.basis.z * d, ac, fond, PlanLigne.AMB_STATION,
			tf.origin.y + SectionStation.Y0 + SectionStation.FLECHE)


static func _escalier_bout(b: Balayage, z: Dictionary, st: Dictionary, bout: float, d: float) -> void:
	var amb := PlanLigne.AMB_STATION
	var tf := b.repere(bout)
	var tt := -tf.basis.z * d # sens de la montée (vers le bout du quai)
	var xx := tf.basis.x
	var o := tf.origin
	var w := DEMI_L_BOUT
	var y_q := SectionStation.Y_QUAI
	var u0 := -longueur_escalier_bout() # pied de la volée (u = 0 : bout du quai)
	var p := func(x: float, y: float, u: float) -> Vector3: return o + xx * x + Vector3.UP * y + tt * u
	var c_mur: Color = st["c_carrelage"]
	var montee := float(MARCHES_BOUT) * H_MARCHE_BOUT
	for k in MARCHES_BOUT:
		var u := u0 + float(k) * GIRON
		var y0 := y_q + float(k) * H_MARCHE_BOUT
		var y1 := y0 + H_MARCHE_BOUT
		b.m.quad(p.call(-w, y0, u), p.call(w, y0, u), p.call(w, y1, u), p.call(-w, y1, u), -tt, c_mur, amb, 0.0)
		b.m.quad(p.call(-w, y1, u), p.call(w, y1, u), p.call(w, y1, u + GIRON), p.call(-w, y1, u + GIRON), Vector3.UP,
				AccesStation.C_MARCHE, amb, 0.0)
	var u_haut := u0 + float(MARCHES_BOUT) * GIRON
	# Palier jusqu'au mur de tête.
	b.m.quad(p.call(-w, y_q + montee, u_haut), p.call(w, y_q + montee, u_haut), p.call(w, y_q + montee, 0.0),
			p.call(-w, y_q + montee, 0.0), Vector3.UP, AccesStation.C_MARCHE, amb, 0.0)
	# Murets latéraux carrelés (suivent la pente, 1 m au-dessus des nez de marche) et mains courantes.
	var we := w + EP_PARAPET
	for s in [-1.0, 1.0]:
		var sg: float = s
		for x in [sg * w, sg * we]:
			var xf: float = x
			var n := -xx * sg if absf(xf) < w + 0.01 else xx * sg
			b.m.quad(p.call(xf, y_q, u0), p.call(xf, y_q, 0.0), p.call(xf, y_q + montee + H_PARAPET, 0.0),
					p.call(xf, y_q + H_PARAPET, u0), n, c_mur, amb, 0.0)
		b.m.quad(p.call(sg * w, y_q + H_PARAPET, u0), p.call(sg * we, y_q + H_PARAPET, u0),
				p.call(sg * we, y_q + montee + H_PARAPET, 0.0), p.call(sg * w, y_q + montee + H_PARAPET, 0.0),
				Vector3.UP, c_mur, amb, 0.0)
		b.m.quad(p.call(sg * w, y_q, u0), p.call(sg * we, y_q, u0), p.call(sg * we, y_q + H_PARAPET, u0),
				p.call(sg * w, y_q + H_PARAPET, u0), -tt, c_mur, amb, 0.0)
		var a0: Vector3 = p.call(sg * (w - 0.06), y_q + 0.9, u0)
		var a1: Vector3 = p.call(sg * (w - 0.06), y_q + montee + 0.9, 0.0)
		var bx := (a1 - a0).normalized()
		var bz := xx * sg
		m_main(b.m, (a0 + a1) * 0.5, bx, bz, a0.distance_to(a1) * 0.5, amb)
	# Mur de tête : massif carrelé de la largeur de l'escalier (murets compris), du sol de voie
	# à la voûte, percé d'une baie au-dessus du palier (couloir sombre vers la salle des
	# correspondances). Pas plus large : un massif aussi large que le quai se dressait à 1,3 m
	# de la vitre au départ de Nation (aplat brun sur la moitié gauche de l'écran).
	var a := SectionStation.demi_largeur(z, b.plan.ligne.entraxe)
	var demi_massif := w + EP_PARAPET + 0.1
	var y_top := AccesStation.y_voute(a, 0.0) # dépasse dans la voûte sur les côtés : pas de jour
	var base := Basis(xx, Vector3.UP, -tt)
	var prof := 2.0
	b.m.boite_vue(Transform3D(base, p.call(0.0, (SectionTunnel.Y_SOL + y_top) * 0.5, prof * 0.5)),
			Vector3(demi_massif, (y_top - SectionTunnel.Y_SOL) * 0.5, prof * 0.5), c_mur, amb, 0.0)
	AccesStation.baie(b.m, Transform3D(base, p.call(0.0, y_q + montee, -0.005)), w - 0.1, 1.5, st["c_debouche"], amb)


static func m_main(m: MaillageMonde, c: Vector3, bx: Vector3, bz: Vector3, demi: float, amb: float) -> void:
	var by := bz.cross(bx).normalized()
	if by.y < 0.0:
		by = -by
	m.boite_vue(Transform3D(Basis(bx, by, bz).orthonormalized(), c), Vector3(demi, 0.025, 0.03), AccesStation.C_MAIN,
			amb, 0.0)
