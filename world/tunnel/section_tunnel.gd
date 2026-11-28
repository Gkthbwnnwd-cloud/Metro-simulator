class_name SectionTunnel
extends RefCounted
## Tunnel maçonné à deux voies (voûte en plein cintre surbaissé sur piédroits),
## voies sur pneus, chemins de câbles, lampes, niches de sécurité, panneaux de PK.

const DEMI_LARGEUR := 3.55
const H_PIEDROIT := 2.2
const H_CLE := 5.0
const Y_SOL := -0.15
const SEGMENTS := 16 # même nombre que la voûte de station (raccord des tympans)
const CENTRE := Vector2(0.0, 2.0)

const C_MUR := Color(0.62, 0.58, 0.52, 0.5) # maçonnerie
const C_SOL := Color(0.34, 0.33, 0.32, 0.0)
const C_PISTE := Color(0.78, 0.78, 0.75, 0.0) # béton / acier clair
const C_RAIL := Color(0.58, 0.6, 0.64, 0.0)
const C_BARRE := Color(0.66, 0.66, 0.7, 0.0)
const C_CHEMIN := Color(0.42, 0.42, 0.44, 0.0)
const C_CABLE := Color(0.08, 0.08, 0.09, 0.0)
const C_LAMPE := Color(1.0, 0.88, 0.62, 0.0)
const C_NICHE := Color(0.04, 0.04, 0.045, 0.0)
const C_CADRE := Color(0.92, 0.92, 0.88, 0.0)
const C_PANNEAU := Color(0.04, 0.04, 0.05, 0.0)


## Profil intérieur, du sol gauche au sol droit (SEGMENTS + 3 points).
static func profil() -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(-DEMI_LARGEUR, Y_SOL))
	var fleche := H_CLE - H_PIEDROIT
	var rayon := (DEMI_LARGEUR * DEMI_LARGEUR + fleche * fleche) / (2.0 * fleche)
	var yc := H_CLE - rayon
	var a0 := atan2(H_PIEDROIT - yc, -DEMI_LARGEUR)
	var a1 := atan2(H_PIEDROIT - yc, DEMI_LARGEUR)
	for i in SEGMENTS + 1:
		var ang := lerpf(a0, a1, float(i) / float(SEGMENTS))
		pts.append(Vector2(cos(ang) * rayon, yc + sin(ang) * rayon))
	pts.append(Vector2(DEMI_LARGEUR, Y_SOL))
	return pts


static func construire(b: Balayage, parent: Node3D) -> void:
	b.profil(profil(), CENTRE, C_MUR)
	b.ruban(Vector2(-DEMI_LARGEUR, Y_SOL), Vector2(DEMI_LARGEUR, Y_SOL), Vector2(0, 1), C_SOL)
	voies(b, b.plan.ligne.entraxe)
	for s in [-1.0, 1.0]:
		var sg: float = s
		for y in [1.45, 1.8]:
			var yf: float = y
			_caisson_cote(b, sg, DEMI_LARGEUR - 0.24, DEMI_LARGEUR - 0.02, yf, yf + 0.05, C_CHEMIN)
			_caisson_cote(b, sg, DEMI_LARGEUR - 0.2, DEMI_LARGEUR - 0.06, yf + 0.05, yf + 0.11, C_CABLE)
	_lampes(b)
	_niches(b)
	_panneaux_pk(b, parent)


## Caisson côté droit (sg = 1) ou gauche (sg = -1), entre les distances d0 < d1 de l'axe.
static func _caisson_cote(b: Balayage, sg: float, d0: float, d1: float, y0: float, y1: float, c: Color) -> void:
	if sg > 0.0:
		b.caisson(d0, d1, y0, y1, c)
	else:
		b.caisson(-d1, -d0, y0, y1, c)


## Deux voies : pistes de roulement, rails de sécurité, barres de guidage (alimentation).
## Utilisé aussi en station (les voies suivent l'écartement du plan).
static func voies(b: Balayage, entraxe: float) -> void:
	for s in [-1.0, 1.0]:
		var sg: float = s
		var xc := sg * entraxe * 0.5
		for cote in [-1.0, 1.0]:
			var c: float = cote
			var xp := xc + c * 0.99
			b.caisson(xp - 0.14, xp + 0.14, -0.14, 0.0, C_PISTE, 1.15, 0.0, sg)
			var xr := xc + c * 0.7175
			b.caisson(xr - 0.035, xr + 0.035, -0.18, -0.03, C_RAIL, 1.0, 0.0, sg)
			var xg := xc + c * 1.29
			b.caisson(xg - 0.045, xg + 0.045, 0.02, 0.25, C_BARRE, 1.0, 0.0, sg)


static func _multiples(b: Balayage, pas: float, decalage: float) -> PackedFloat64Array:
	var liste := PackedFloat64Array()
	var pk := ceilf((b.pk_a - decalage) / pas) * pas + decalage
	while pk < b.pk_b:
		liste.append(pk)
		pk += pas
	return liste


## Lampes émissives tous les 25 m sur les deux piédroits.
static func _lampes(b: Balayage) -> void:
	for pk in _multiples(b, PlanLigne.ESPACE_LAMPES, 0.0):
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			b.m.boite(tf.translated_local(Vector3(sg * (DEMI_LARGEUR - 0.08), 2.55, 0.0)),
					Vector3(0.07, 0.09, 0.32), C_LAMPE, 0.0, 1.6)


## Niches de sécurité tous les 50 m, en alternance à droite et à gauche :
## fond sombre encadré de blanc (bien visible à la lumière des phares).
static func _niches(b: Balayage) -> void:
	for pk in _multiples(b, 50.0, 12.5):
		var k := roundi((pk - 12.5) / 50.0)
		var sg := 1.0 if k % 2 == 0 else -1.0
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var x := sg * (DEMI_LARGEUR - 0.03)
		b.m.boite(tf.translated_local(Vector3(x, 0.9, 0.0)), Vector3(0.02, 1.0, 0.5), C_NICHE, amb, 0.0)
		var xc := sg * (DEMI_LARGEUR - 0.05)
		for z in [-0.58, 0.58]:
			var zf: float = z
			b.m.boite(tf.translated_local(Vector3(xc, 0.94, zf)), Vector3(0.025, 1.04, 0.08), C_CADRE, amb, 0.0)
		b.m.boite(tf.translated_local(Vector3(xc, 1.98, 0.0)), Vector3(0.025, 0.08, 0.66), C_CADRE, amb, 0.0)


## Panneaux de PK tous les 100 m (hors station), sur le piédroit à droite du train
## de chaque sens, tournés vers le train qui arrive.
static func _panneaux_pk(b: Balayage, parent: Node3D) -> void:
	for pk in _multiples(b, 100.0, 0.0):
		if not b.plan.zone_a(pk).is_empty():
			continue
		var tf := b.repere(pk)
		var txt := "PK\n" + ("%.1f" % (pk / 1000.0)).replace(".", ",")
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var centre := tf.origin + tf.basis.x * (sg * 3.25) + Vector3.UP * 2.0
			var face := tf.basis.z * sg # sens 1 arrive des PK plus petits
			Signaletique.cartouche(b.m, parent, centre, face, txt, 0.24, C_PANNEAU,
					Color(1, 1, 1), amb, 0.0, true, Vector2(0.6, 0.66))
