class_name SectionStation
extends RefCounted
## Station « classique » : voûte elliptique carrelée, quais latéraux ou central,
## bande lumineuse de bord de quai, repères d'arrêt, nom de station, bancs, éclairage fort.

const Y0 := 1.0 # naissance de l'ellipse
const FLECHE := 4.9 # clé de voûte à 5,9 m au-dessus du rail
const Y_QUAI := 0.95
const LARGEUR_BANDE := 0.4 # ≥ 30 cm (charte)
const ESPACE_NOMS := 28.0
const ESPACE_BANCS := 15.0

const C_CARREAU := Color(0.93, 0.93, 0.9, 1.0)
const C_SOL := Color(0.3, 0.3, 0.3, 0.0)
const C_QUAI := Color(0.42, 0.42, 0.44, 0.0)
const C_NEZ := Color(0.22, 0.22, 0.23, 0.0)
const C_BANDE := Color(1.0, 0.86, 0.3, 0.0)
const C_RAMPE := Color(1.0, 0.96, 0.88, 0.0)
const C_SIEGE := Color(0.85, 0.42, 0.12, 0.0)
const C_PIED := Color(0.15, 0.15, 0.16, 0.0)
const C_CARTOUCHE := Color(0.03, 0.09, 0.26, 0.0)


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


## Plateformes : [x_bas, x_haut, bords] ; un bord = [x, signe vers la voie].
static func quais(z: Dictionary, entraxe: float) -> Array:
	var a := demi_largeur(z, entraxe)
	if bool(z["central"]):
		var h := PlanLigne.DEMI_QUAI_CENTRAL
		return [[-h, h, [[-h, -1.0], [h, 1.0]]]]
	var e := entraxe * 0.5 + PlanLigne.DEGAGEMENT
	return [[e, a, [[e, -1.0]]], [-a, -e, [[-e, 1.0]]]]


static func construire(b: Balayage, z: Dictionary, quai: bool, parent: Node3D) -> void:
	var entraxe := b.plan.ligne.entraxe
	var a := demi_largeur(z, entraxe)
	b.profil(profil(a), Vector2(0.0, 2.5), C_CARREAU)
	b.ruban(Vector2(-a, SectionTunnel.Y_SOL), Vector2(a, SectionTunnel.Y_SOL), Vector2(0, 1), C_SOL)
	SectionTunnel.voies(b, entraxe)
	# Rampes lumineuses sous la voûte, des deux côtés.
	var xr := x_mur(a, 4.4)
	for s in [-1.0, 1.0]:
		var sg: float = s
		b.ruban(Vector2(sg * (xr - 0.45), 4.35), Vector2(sg * (xr - 0.1), 4.35), Vector2(0, -1), C_RAMPE, 0.0, 1.4)
	if not quai:
		return
	for q in quais(z, entraxe):
		var pq: Array = q
		var x0: float = pq[0]
		var x1: float = pq[1]
		b.ruban(Vector2(x0, Y_QUAI), Vector2(x1, Y_QUAI), Vector2(0, 1), C_QUAI)
		for bord in pq[2]:
			var bd: Array = bord
			var xb: float = bd[0]
			var vers_voie: float = bd[1]
			b.ruban(Vector2(xb, SectionTunnel.Y_SOL), Vector2(xb, Y_QUAI - 0.12), Vector2(vers_voie, 0), C_NEZ)
			# Nez de quai et bande lumineuse épaisse (émissifs : visibles même phares éteints).
			b.ruban(Vector2(xb, Y_QUAI - 0.12), Vector2(xb, Y_QUAI + 0.01), Vector2(vers_voie, 0), C_BANDE, 0.0, 1.3)
			b.ruban(Vector2(xb, Y_QUAI + 0.01), Vector2(xb - vers_voie * LARGEUR_BANDE, Y_QUAI + 0.01),
					Vector2(0, 1), C_BANDE, 0.0, 1.5)
	_bouts_de_quai(b, z, entraxe)
	_bancs(b, z, a)
	_noms(b, z, a, parent)
	_reperes(b, z, entraxe, parent)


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


static func _multiples(b: Balayage, centre: float, pas: float, demi: float) -> PackedFloat64Array:
	var liste := PackedFloat64Array()
	var k := ceili(-demi / pas)
	while float(k) * pas <= demi:
		var pk := centre + float(k) * pas
		if pk >= b.pk_a and pk < b.pk_b:
			liste.append(pk)
		k += 1
	return liste


static func _bancs(b: Balayage, z: Dictionary, a: float) -> void:
	var central: bool = bool(z["central"])
	var pks := _multiples(b, float(z["pk"]), ESPACE_BANCS, float(z["demi_quai"]) - 6.0)
	for pk in pks:
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			# Le banc tourne le dos au mur (latéral) ou au milieu du quai (central).
			var x_siege := sg * (0.55 if central else a - 0.75)
			var dos := sg * (-0.25 if central else 0.25)
			var amb := PlanLigne.AMB_STATION
			b.m.boite(tf.translated_local(Vector3(x_siege, Y_QUAI + 0.45, 0.0)), Vector3(0.22, 0.04, 0.9), C_SIEGE, amb, 0.0)
			b.m.boite(tf.translated_local(Vector3(x_siege + dos, Y_QUAI + 0.75, 0.0)), Vector3(0.03, 0.26, 0.9), C_SIEGE, amb, 0.0)
			for zp in [-0.7, 0.7]:
				var zf: float = zp
				b.m.boite(tf.translated_local(Vector3(x_siege, Y_QUAI + 0.21, zf)), Vector3(0.18, 0.21, 0.04), C_PIED, amb, 0.0)


## Nom de la station en très grand, répété sur les deux murs (cartouche bleu foncé,
## filet jaune, texte blanc).
static func _noms(b: Balayage, z: Dictionary, a: float, parent: Node3D) -> void:
	var st: Dictionary = z["station"]
	var nom := str(st.get("nom", ""))
	var h := 1.0
	var hb := h * 1.6
	var y_b := 2.0
	var y_t := y_b + hb
	for pk in _multiples(b, float(z["pk"]), ESPACE_NOMS, float(z["demi_quai"]) - 10.0):
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var bas := Vector2(x_mur(a, y_b) - 0.05, y_b)
			var haut := Vector2(x_mur(a, y_t) - 0.05, y_t)
			var corde := (haut - bas).normalized()
			var n2 := Vector2(-corde.y, corde.x) # vers l'intérieur pour le mur droit
			var c2 := (bas + haut) * 0.5 + n2 * 0.05
			var centre := tf.origin + tf.basis.x * (c2.x * sg) + Vector3.UP * c2.y
			var face := tf.basis.x * (n2.x * sg) + Vector3.UP * n2.y
			var taille := Vector2(Signaletique.largeur_texte(nom, h) + h, hb)
			Signaletique.cartouche(b.m, parent, centre, face, nom, h, C_CARTOUCHE, Color(1, 1, 1),
					PlanLigne.AMB_STATION, 0.0, true, taille)


## Repère d'arrêt de chaque sens, au point d'arrêt de la tête : pk ± (L/2 − 1,5).
static func _reperes(b: Balayage, z: Dictionary, entraxe: float, parent: Node3D) -> void:
	var central: bool = bool(z["central"])
	for s in [1.0, -1.0]:
		var sens: float = s
		var pk: float = float(z["pk"]) + sens * (float(z["demi_quai"]) - Trajet.MARGE_REPERE)
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		var x_voie := sens * (entraxe * 0.5 + b.plan.ecart(pk))
		var vers_quai := -sens if central else sens
		var x := x_voie + vers_quai * (PlanLigne.DEGAGEMENT + 0.6)
		var pied := tf.origin + tf.basis.x * x + Vector3.UP * Y_QUAI
		Signaletique.repere_arret(b.m, parent, pied, tf.basis.z * sens, PlanLigne.AMB_STATION)
