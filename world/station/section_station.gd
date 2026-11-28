class_name SectionStation
extends RefCounted
## Station « classique » de la ligne 1 : voûte elliptique en carrelage blanc biseauté,
## frise de carreaux colorés, bandeau lumineux, quais latéraux ou central (données),
## nez de quai, bande claire de bord de quai, bande d'éveil, plaques du nom de station,
## repères d'arrêt. Mobilier et voyageurs : MobilierStation, Voyageurs.

const Y0 := 1.0 # naissance de l'ellipse
const FLECHE := 4.9 # clé de voûte à 5,9 m au-dessus des pistes
const Y_QUAI := 0.95
const LARGEUR_BANDE := 0.3
const LARGEUR_EVEIL := 0.4
const ESPACE_NOMS := 15.0
const H_LETTRES := 0.36
const AVANCE_REPERE := 7.0 # m entre le point d'arrêt de la tête et le panneau de visée

const C_CARREAU := Color(0.95, 0.95, 0.92, 0.25) # CARRELAGE
const C_SOL := Color(0.4, 0.39, 0.38, 0.375) # BETON (fond de voie)
const C_QUAI := Color(0.62, 0.6, 0.58, 0.75) # DALLES
const C_EVEIL := Color(0.78, 0.77, 0.72, 0.75) # DALLES plus claires (bande d'éveil)
const C_NEZ := Color(0.3, 0.3, 0.3, 0.375) # BETON
const C_BANDE := Color(0.96, 0.95, 0.9, 1.0) # EMISSIF faible : bande claire
const C_LUMIERE := Color(1.0, 0.97, 0.9, 1.0) # EMISSIF : tubes du bandeau lumineux
const C_BANDEAU := Color(0.82, 0.82, 0.8, 0.5) # ACIER laqué (caisson du bandeau)


static func demi_largeur(z: Dictionary, entraxe: float) -> float:
	if bool(z["central"]):
		return entraxe * 0.5 + float(z["ecart"]) + 2.05
	return entraxe * 0.5 + PlanLigne.DEGAGEMENT + PlanLigne.LARGEUR_QUAI


## Profil intérieur, du sol gauche au sol droit (même nombre de points que le tunnel).
static func profil(a: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(-a, SectionTunnel.Y_SOL))
	for i in SectionTunnel.SEGMENTS + 1:
		var ang := PI * (1.0 - float(i) / float(SectionTunnel.SEGMENTS))
		pts.append(Vector2(cos(ang) * a, Y0 + sin(ang) * FLECHE))
	pts.append(Vector2(a, SectionTunnel.Y_SOL))
	return pts


static func x_mur(a: float, y: float) -> float:
	if y <= Y0:
		return a
	var t := (y - Y0) / FLECHE
	return a * sqrt(maxf(0.0, 1.0 - t * t))


## Point et normale (vers l'intérieur) du mur droit à la hauteur y, décalé de `retrait`.
static func sur_mur(a: float, y: float, retrait: float) -> Array:
	var x := x_mur(a, y)
	var n := Vector2(-1.0, 0.0)
	if y > Y0:
		n = -Vector2(x / (a * a), (y - Y0) / (FLECHE * FLECHE)).normalized()
	return [Vector2(x, y) + n * retrait, n]


## Plateformes : [x_bas, x_haut, bords] ; un bord = [x, signe vers la voie].
static func quais(z: Dictionary, entraxe: float) -> Array:
	var a := demi_largeur(z, entraxe)
	if bool(z["central"]):
		var h := PlanLigne.DEMI_QUAI_CENTRAL
		return [[-h, h, [[-h, -1.0], [h, 1.0]]]]
	var e := entraxe * 0.5 + PlanLigne.DEGAGEMENT
	return [[e, a, [[e, -1.0]]], [-a, -e, [[-e, 1.0]]]]


static func construire(b: Balayage, z: Dictionary, quai: bool) -> void:
	var entraxe := b.plan.ligne.entraxe
	var a := demi_largeur(z, entraxe)
	var decor := DecorsStation.decor(z["station"])
	b.profil(profil(a), Vector2(0.0, 2.5), C_CARREAU)
	b.ruban(Vector2(-a, SectionTunnel.Y_SOL), Vector2(a, SectionTunnel.Y_SOL), Vector2(0, 1), C_SOL)
	SectionVoie.voies(b)
	var frise: Color = decor["frise"]
	for s in [-1.0, 1.0]:
		var sg: float = s
		# Bandeau lumineux : caisson clair et tubes lumineux dessous, à 4,3 m.
		var xr := x_mur(a, 4.3)
		b.ruban(Vector2(sg * (xr - 0.55), 4.3), Vector2(sg * (xr - 0.1), 4.3), Vector2(0, -1), C_LUMIERE, 0.0, 1.5)
		b.ruban(Vector2(sg * (xr - 0.55), 4.3), Vector2(sg * (xr - 0.55), 4.48), Vector2(-sg, 0), C_BANDEAU)
		# Frise de carreaux colorés sous le bandeau.
		var f0: Array = sur_mur(a, 3.55, 0.004)
		var f1: Array = sur_mur(a, 3.75, 0.004)
		var p0: Vector2 = f0[0]
		var p1: Vector2 = f1[0]
		var nf: Vector2 = f0[1]
		b.ruban(Vector2(p0.x * sg, p0.y), Vector2(p1.x * sg, p1.y), Vector2(nf.x * sg, nf.y), frise)
	if quai:
		_quais(b, z, entraxe)
		_bouts_de_quai(b, z, entraxe)
		_noms(b, z, a)
		MobilierStation.construire(b, z, a, decor)
		Voyageurs.construire(b, z, entraxe)
	_reperes(b, z, entraxe)


static func _quais(b: Balayage, z: Dictionary, entraxe: float) -> void:
	for q in quais(z, entraxe):
		var pq: Array = q
		b.ruban(Vector2(float(pq[0]), Y_QUAI), Vector2(float(pq[1]), Y_QUAI), Vector2(0, 1), C_QUAI)
		for bord in pq[2]:
			var bd: Array = bord
			var xb: float = bd[0]
			var vv: float = bd[1] # signe vers la voie
			b.ruban(Vector2(xb, SectionTunnel.Y_SOL), Vector2(xb, Y_QUAI - 0.06), Vector2(vv, 0), C_NEZ)
			# Arête du nez et bande claire (faiblement émissives : visibles depuis le tunnel).
			b.ruban(Vector2(xb, Y_QUAI - 0.06), Vector2(xb, Y_QUAI + 0.005), Vector2(vv, 0), C_BANDE, 0.4, 0.5)
			var xi := xb - vv * LARGEUR_BANDE
			b.ruban(Vector2(xb, Y_QUAI + 0.005), Vector2(xi, Y_QUAI + 0.005), Vector2(0, 1), C_BANDE, 0.4, 0.7)
			b.ruban(Vector2(xi, Y_QUAI + 0.004), Vector2(xi - vv * LARGEUR_EVEIL, Y_QUAI + 0.004), Vector2(0, 1), C_EVEIL)


## Faces verticales aux extrémités des quais.
static func _bouts_de_quai(b: Balayage, z: Dictionary, entraxe: float) -> void:
	var pk: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var bouts: Array = []
	if absf(b.pk_a - (pk - demi)) < 0.05:
		bouts.append([0, 1.0])
	if absf(b.pk_b - (pk + demi)) < 0.05:
		bouts.append([b.pks.size() - 1, -1.0])
	for bout in bouts:
		var bt: Array = bout
		var i: int = bt[0]
		var n := b.repere(b.pks[i]).basis.z * float(bt[1])
		for q in quais(z, entraxe):
			var pq: Array = q
			var x0: float = pq[0]
			var x1: float = pq[1]
			b.m.quad(b.point(i, x0, SectionTunnel.Y_SOL), b.point(i, x1, SectionTunnel.Y_SOL),
					b.point(i, x1, Y_QUAI), b.point(i, x0, Y_QUAI), n, C_NEZ, b.amb[i], 0.0)


## PK régulièrement espacés autour du centre de la station, dans [pk_a, pk_b[.
static func multiples_centres(b: Balayage, centre: float, pas: float, demi: float) -> PackedFloat64Array:
	var liste := PackedFloat64Array()
	var k := ceili(-demi / pas)
	while float(k) * pas <= demi:
		var pk := centre + float(k) * pas
		if pk >= b.pk_a and pk < b.pk_b:
			liste.append(pk)
		k += 1
	return liste


## Plaques du nom de station le long des deux murs, à 2,5 m (lisibles depuis la cabine).
static func _noms(b: Balayage, z: Dictionary, a: float) -> void:
	var nom := str((z["station"] as Dictionary).get("nom", ""))
	var pose: Array = sur_mur(a, 2.5, 0.04)
	var p: Vector2 = pose[0]
	var n2: Vector2 = pose[1]
	for pk in multiples_centres(b, float(z["pk"]), ESPACE_NOMS, float(z["demi_quai"]) - 6.0):
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var centre := tf.origin + tf.basis.x * (p.x * sg) + Vector3.UP * p.y
			var face := tf.basis.x * (n2.x * sg) + Vector3.UP * n2.y
			Signaletique.plaque_nom(b.ctx.racine, b.m, centre, face, nom, H_LETTRES, PlanLigne.AMB_STATION)


## Repères d'arrêt de chaque sens :
## 1. marque au sol (bande jaune et noire + plaquette sur le nez du quai) au point d'arrêt
##    exact de la tête : visible pendant l'approche ;
## 2. panneau de visée AVANCE_REPERE m plus loin, côté quai, à hauteur des yeux : il reste
##    dans le champ de vision (≈ 15° à droite) quand la rame est arrêtée au bon endroit.
static func _reperes(b: Balayage, z: Dictionary, entraxe: float) -> void:
	var central: bool = bool(z["central"])
	for s in [1.0, -1.0]:
		var sens: float = s
		var cote_quai := -sens if central else sens
		var pk_arret := PlanLigne.pk_repere(z, sens)
		if pk_arret >= b.pk_a and pk_arret < b.pk_b:
			var tf := b.repere(pk_arret)
			var xb := sens * (entraxe * 0.5 + b.plan.ecart(pk_arret)) + cote_quai * PlanLigne.DEGAGEMENT
			var vers_voie := -tf.basis.x * cote_quai
			var bande := tf.origin + tf.basis.x * (xb + cote_quai * LARGEUR_BANDE * 0.5) + Vector3.UP * Y_QUAI
			var nez := tf.origin + tf.basis.x * xb + Vector3.UP * (Y_QUAI - 0.15)
			Signaletique.marque_arret(b.m, bande, nez, vers_voie, tf.basis.z, PlanLigne.AMB_STATION)
		var pk_panneau := pk_arret + sens * AVANCE_REPERE
		if pk_panneau >= b.pk_a and pk_panneau < b.pk_b:
			var tf2 := b.repere(pk_panneau)
			var x := sens * (entraxe * 0.5 + b.plan.ecart(pk_panneau)) + cote_quai * 1.7
			var pied := tf2.origin + tf2.basis.x * x + Vector3.UP * SectionTunnel.Y_SOL
			Signaletique.repere_arret(b.ctx.racine, b.m, pied, tf2.basis.z * sens, b.plan.ambiance(pk_panneau))
