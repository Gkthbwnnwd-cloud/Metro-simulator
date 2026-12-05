class_name EquipementsTunnel
extends RefCounted
## Équipements ponctuels du tunnel :
## - lampes émissives tous les 25 m sur le piédroit gauche (sens des PK croissants) ;
##   leurs positions servent aussi à l'éclairage du shader (Monde → EclairageMonde.regler_lampes) ;
## - niches de sécurité tous les 50 m, en alternance, avec une petite plaque orange ;
## - plaques de PK tous les 100 m (plaque blanche, chiffres noirs) ;
## - boîtiers électriques tous les 50 m sur le piédroit droit ;
## - tableaux de vitesse (TIV) à l'entrée de chaque limitation plus basse.

const X_LAMPE := -3.41 # piédroit gauche (DEMI_LARGEUR - 0,14)
const Y_LAMPE := 2.45

const C_BOITIER_LAMPE := Color(0.16, 0.16, 0.17, 0.0) # UNI
const C_LAMPE := Color(1.0, 0.84, 0.58, 1.0) # EMISSIF (sodium/incandescence, chaud)
const C_NICHE := Color(0.035, 0.035, 0.04, 0.0) # UNI (fond noir de la niche)
const C_CADRE := Color(0.82, 0.82, 0.78, 0.0) # UNI (peinture blanche salie)
const C_PLAQUE_NICHE := Color(0.95, 0.45, 0.08, 0.0) # UNI orange
const C_PLAQUE_PK := Color(0.92, 0.92, 0.9, 0.0) # UNI blanc
const C_BOITIER := Color(0.46, 0.47, 0.46, 0.5) # ACIER
const C_TIV := Color(0.03, 0.03, 0.03, 0.0)
const C_TIV_BORD := Color(1.0, 0.8, 0.0, 1.0) # EMISSIF (faible)


## Position (repère de la ligne, sans l'origine du morceau) de la lampe du PK donné.
static func position_lampe(ligne: LineData, pk: float) -> Vector3:
	return ligne.position_axe(pk) + ligne.droite(pk) * X_LAMPE + Vector3.UP * Y_LAMPE


static func construire(b: Balayage) -> void:
	_lampes(b)
	_niches(b)
	_boitiers(b)
	_panneaux_pk(b)
	_tiv(b)


static func _lampes(b: Balayage) -> void:
	for pk in b.multiples(PlanLigne.ESPACE_LAMPES, 0.0):
		if not b.plan.lampe_a(pk):
			continue
		var tf := b.repere(pk)
		var vers_voie := tf.basis.x # la lampe est sur le piédroit gauche : elle regarde vers +x
		var p := position_lampe(b.plan.ligne, pk) - b.origine
		var base := Basis(tf.basis.z, Vector3.UP, vers_voie)
		b.m.boite_vue(Transform3D(base, p - vers_voie * 0.04), Vector3(0.18, 0.07, 0.05), C_BOITIER_LAMPE, 0.0, 0.0)
		b.m.panneau(Transform3D(base, p + vers_voie * 0.015), Vector2(0.15, 0.045), C_LAMPE, 0.0, 2.2)


## Niche de sécurité : renfoncement noir encadré de blanc, plaque orange au-dessus.
static func _niches(b: Balayage) -> void:
	for pk in b.multiples(50.0, 12.5):
		var k := roundi((pk - 12.5) / 50.0)
		var sg := 1.0 if k % 2 == 0 else -1.0
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var vers_voie := -tf.basis.x * sg
		var base := Basis(tf.basis.z, Vector3.UP, vers_voie)
		var mur := tf.origin + tf.basis.x * (sg * (SectionTunnel.DEMI_LARGEUR - 0.02))
		b.m.panneau(Transform3D(base, mur + Vector3.UP * 1.0), Vector2(0.55, 0.95), C_NICHE, amb, 0.0)
		for z in [-0.62, 0.62]:
			var zf: float = z
			b.m.panneau(Transform3D(base, mur + vers_voie * 0.005 + tf.basis.z * zf + Vector3.UP * 1.0),
					Vector2(0.07, 1.0), C_CADRE, amb, 0.0)
		b.m.panneau(Transform3D(base, mur + vers_voie * 0.005 + Vector3.UP * 2.03), Vector2(0.69, 0.07), C_CADRE, amb, 0.0)
		b.m.panneau(Transform3D(base, mur + vers_voie * 0.01 + Vector3.UP * 2.3), Vector2(0.12, 0.12), C_PLAQUE_NICHE, amb, 0.0)


## Boîtiers électriques gris (et leur gaine vers le chemin de câbles) sur le piédroit droit.
static func _boitiers(b: Balayage) -> void:
	for pk in b.multiples(50.0, 37.5):
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var vers_voie := -tf.basis.x
		var base := Basis(tf.basis.z, Vector3.UP, vers_voie)
		var mur := tf.origin + tf.basis.x * (SectionTunnel.DEMI_LARGEUR - 0.02)
		b.m.boite_vue(Transform3D(base, mur + vers_voie * 0.08 + Vector3.UP * 1.0), Vector3(0.22, 0.3, 0.08),
				C_BOITIER, amb, 0.0)
		b.m.panneau(Transform3D(base, mur + vers_voie * 0.03 + Vector3.UP * 1.5), Vector2(0.025, 0.2),
				SectionTunnel.C_CABLES, amb, 0.0)


## Plaques de PK tous les 100 m (hors station), sur le piédroit à droite du train
## de chaque sens, tournées vers le train qui arrive.
static func _panneaux_pk(b: Balayage) -> void:
	for pk in b.multiples(100.0, 0.0):
		if not b.plan.zone_a(pk).is_empty():
			continue
		var tf := b.repere(pk)
		var txt := ("%.1f" % (pk / 1000.0)).replace(".", ",")
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var centre := tf.origin + tf.basis.x * (sg * (SectionTunnel.DEMI_LARGEUR - 0.2)) + Vector3.UP * 1.95
			var face := (tf.basis.z * sg - tf.basis.x * sg * 0.6).normalized() # vers le train qui arrive
			# Plaque tournée vers le train : écartée du piédroit (sinon un coin entre dans le mur)
			# et tenue par une patte.
			_patte(b, tf, sg, centre, amb)
			Signaletique.cartouche(b.ctx.racine, b.m, centre, face, txt, 0.13, C_PLAQUE_PK,
					Color(0.05, 0.05, 0.05), amb, Vector2(0.4, 0.22))


## Tableau de vitesse (TIV) au début de chaque limitation plus basse, pour chaque sens.
static func _tiv(b: Balayage) -> void:
	var ligne := b.plan.ligne
	for l in ligne.limites:
		var lim: Dictionary = l
		var kmh: float = float(lim.get("kmh", 70.0))
		for s in [1.0, -1.0]:
			var sens: float = s
			var pk: float = float(lim.get("pk_debut", 0.0)) if sens > 0.0 else float(lim.get("pk_fin", 0.0))
			if pk < b.pk_a or pk >= b.pk_b or ligne.limite_kmh(pk - sens * 2.0) <= kmh:
				continue
			var tf := b.repere(pk)
			var centre := tf.origin + tf.basis.x * (sens * (SectionTunnel.DEMI_LARGEUR - 0.3)) + Vector3.UP * 2.15
			_patte(b, tf, sens, centre, b.plan.ambiance(pk))
			var face := (tf.basis.z * sens - tf.basis.x * sens * 0.5).normalized()
			var base := Signaletique.base_face(face)
			b.m.panneau(Transform3D(base, centre - base.z * 0.01), Vector2(0.27, 0.27), C_TIV_BORD, 0.0, 0.6)
			Signaletique.cartouche(b.ctx.racine, b.m, centre, face, "%d" % int(kmh), 0.22, C_TIV,
					Color(1, 1, 1), b.plan.ambiance(pk), Vector2(0.46, 0.46))


## Patte de fixation (fer plat) entre le piédroit (côté sg) et un panneau centré en `centre`.
static func _patte(b: Balayage, tf: Transform3D, sg: float, centre: Vector3, amb: float) -> void:
	var mur := tf.origin + tf.basis.x * (sg * SectionTunnel.DEMI_LARGEUR)
	mur.y = centre.y
	var milieu := (mur + centre) * 0.5
	var demi := mur.distance_to(centre) * 0.5 + 0.02
	b.m.boite(Transform3D(Basis(tf.basis.x, Vector3.UP, tf.basis.z), milieu), Vector3(demi, 0.03, 0.02), C_BOITIER, amb, 0.0)
