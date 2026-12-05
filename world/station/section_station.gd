class_name SectionStation
extends RefCounted
## Station souterraine voûtée : voûte elliptique (carrelée ou peinte au-dessus d'un
## piédroit carrelé), bandeau lumineux (selon le style), quais latéraux ou central,
## nez de quai, bande claire de bord de quai, bande d'éveil, plaques du nom, repères
## d'arrêt. Le style vient de StyleStation (fichier <ligne>_stations_style.json ; sans
## fichier : style historique de la ligne 1). Habillage : DecorsStation ; mobilier :
## MobilierStation ; accès : AccesStation ; détails : DetailsStation ; voyageurs.
## API utilisable sans voûte (quais aériens) : voir docs/contrats/monde.md.

const Y0 := 1.0 # naissance de l'ellipse
const FLECHE := 4.9 # clé de voûte à 5,9 m au-dessus des pistes
const Y_QUAI := 0.95
const LARGEUR_BANDE := 0.3
const LARGEUR_EVEIL := 0.4
const ESPACE_NOMS := 15.0
const H_LETTRES := 0.36
const Y_NOM := 2.3 # centre des plaques du nom au-dessus des pistes
const AVANCE_REPERE := 7.0 # m entre le point d'arrêt de la tête et le panneau de visée

const C_CARREAU := Color(0.95, 0.95, 0.92, 0.25) # CARRELAGE
const C_SOL := Color(0.4, 0.39, 0.38, 0.375) # BETON (fond de voie)
const C_QUAI := Color(0.62, 0.6, 0.58, 0.75) # DALLES
const C_QUAI_L6 := Color(0.36, 0.355, 0.35, 0.75) # DALLES gris foncé (fiches ligne 6)
const C_EVEIL := Color(0.78, 0.77, 0.72, 0.75) # DALLES plus claires (bande d'éveil)
const C_EVEIL_SABLE := Color(0.74, 0.7, 0.64, 0.75) # bande d'éveil beige sable à pastilles (stations aériennes, vidéos du joueur à Quai de la Gare)
const C_NEZ := Color(0.3, 0.3, 0.3, 0.375) # BETON
const C_BANDE := Color(0.96, 0.95, 0.9, 1.0) # EMISSIF faible : bande claire
const C_LUMIERE := Color(1.0, 0.97, 0.9, 1.0) # EMISSIF : tubes du bandeau lumineux
const C_BANDEAU := Color(0.82, 0.82, 0.8, 0.5) # ACIER laqué (caisson du bandeau)


## Demi-largeur intérieure de la voûte (au niveau de la naissance). Le style peut
## imposer une valeur plus grande (ligne 6 : 14,14 m / 2).
static func demi_largeur(z: Dictionary, entraxe: float) -> float:
	var a: float
	if bool(z["central"]):
		a = entraxe * 0.5 + float(z["ecart"]) + 2.05
	else:
		a = entraxe * 0.5 + PlanLigne.DEGAGEMENT + PlanLigne.LARGEUR_QUAI
	var st: Dictionary = z.get("style", {})
	return maxf(a, float(st.get("demi_largeur", 0.0)))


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


## Pose plane sur le mur droit entre les hauteurs yb et yh (corde de l'ellipse, en avant
## du mur : le panneau ne passe jamais derrière la voûte). Renvoie
## [centre: Vector2, haut: Vector2 (unitaire), normale: Vector2, demi_hauteur, creux].
## « creux » : distance entre le panneau et le mur en son milieu (profondeur du cadre).
static func pose_corde(a: float, yb: float, yh: float, retrait: float = 0.03) -> Array:
	var pb: Vector2 = sur_mur(a, yb, retrait)[0]
	var ph: Vector2 = sur_mur(a, yh, retrait)[0]
	var centre := (pb + ph) * 0.5
	var haut := (ph - pb).normalized()
	var n := Vector2(-haut.y, haut.x)
	if n.x > 0.0:
		n = -n
	var mur: Vector2 = sur_mur(a, centre.y, retrait)[0]
	return [centre, haut, n, pb.distance_to(ph) * 0.5, maxf(mur.x - centre.x, 0.0)]


## Base (x le long de la voie, y vers le haut du panneau, z vers la station) d'une pose
## de corde sur le mur du côté sg, au PK de tf.
static func base_corde(tf: Transform3D, pose: Array, sg: float) -> Transform3D:
	var c: Vector2 = pose[0]
	var h: Vector2 = pose[1]
	var n: Vector2 = pose[2]
	var z := tf.basis.x * (n.x * sg) + Vector3.UP * n.y
	var y := tf.basis.x * (h.x * sg) + Vector3.UP * h.y
	return Transform3D(Basis(y.cross(z), y, z), tf.origin + tf.basis.x * (c.x * sg) + Vector3.UP * c.y)


## Demi-largeur du quai central (entre les deux nez) : dépend de l'écartement des voies.
static func demi_quai_central(z: Dictionary, entraxe: float) -> float:
	var h := entraxe * 0.5 + float(z["ecart"]) - PlanLigne.DEGAGEMENT
	return h if h > 0.5 else PlanLigne.DEMI_QUAI_CENTRAL


## Plateformes : [x_bas, x_haut, bords] ; un bord = [x, signe vers la voie].
static func quais(z: Dictionary, entraxe: float) -> Array:
	var a := demi_largeur(z, entraxe)
	if bool(z["central"]):
		var h := demi_quai_central(z, entraxe)
		return [[-h, h, [[-h, -1.0], [h, 1.0]]]]
	var e := entraxe * 0.5 + PlanLigne.DEGAGEMENT
	var f := minf(a, e + PlanLigne.LARGEUR_QUAI + 0.1) # bord côté mur
	return [[e, f, [[e, -1.0]]], [-f, -e, [[-e, 1.0]]]]


static func construire(b: Balayage, z: Dictionary, quai: bool) -> void:
	var entraxe := b.plan.ligne.entraxe
	var st := StyleStation.de_zone(b.plan.ligne.id, z)
	var a := demi_largeur(z, entraxe)
	DecorsStation.voute(b, z, a, st, quai)
	SectionVoie.voies(b)
	DecorsStation.bandeaux(b, z, a, st, quai) # luminaires seulement le long des quais (photos)
	if quai:
		construire_quais(b, z, st)
		_noms(b, z, a, st)
		MobilierStation.construire(b, z, a, st)
		Voyageurs.construire(b, z, entraxe)
	reperes(b, z)


## Quais seuls (sol, nez, bandes, bouts) : utilisable sans voûte (quais aériens).
static func construire_quais(b: Balayage, z: Dictionary, st: Dictionary) -> void:
	var entraxe := b.plan.ligne.entraxe
	_quais(b, z, entraxe, st)
	_bouts_de_quai(b, z, entraxe)


static func _quais(b: Balayage, z: Dictionary, entraxe: float, st: Dictionary) -> void:
	var historique: bool = st["historique"]
	var c_sol := C_QUAI if historique else C_QUAI_L6
	var c_bande := C_BANDE
	if st["bande_quai"] != null:
		var bq: Color = st["bande_quai"]
		c_bande = Color(bq.r, bq.g, bq.b, MaillageMonde.EMISSIF)
	var tremies := AccesStation.a_des_tremies(z, st)
	var c_eveil := C_EVEIL_SABLE if str(z.get("situation", "")) == "aerienne" else C_EVEIL
	for q in quais(z, entraxe):
		var pq: Array = q
		if tremies:
			TremiesStation.sol_central(b, z, st, float(pq[1]), c_sol)
		else:
			b.ruban(Vector2(float(pq[0]), Y_QUAI), Vector2(float(pq[1]), Y_QUAI), Vector2(0, 1), c_sol)
		for bord in pq[2]:
			var bd: Array = bord
			var xb: float = bd[0]
			var vv: float = bd[1] # signe vers la voie
			b.ruban(Vector2(xb, SectionTunnel.Y_SOL), Vector2(xb, Y_QUAI - 0.06), Vector2(vv, 0), C_NEZ)
			# Arête du nez et bande claire (faiblement émissives : visibles depuis le tunnel).
			b.ruban(Vector2(xb, Y_QUAI - 0.06), Vector2(xb, Y_QUAI + 0.005), Vector2(vv, 0), c_bande, 0.4, 0.5)
			var xi := xb - vv * LARGEUR_BANDE
			b.ruban(Vector2(xb, Y_QUAI + 0.005), Vector2(xi, Y_QUAI + 0.005), Vector2(0, 1), c_bande, 0.4, 0.7)
			b.ruban(Vector2(xi, Y_QUAI + 0.004), Vector2(xi - vv * LARGEUR_EVEIL, Y_QUAI + 0.004), Vector2(0, 1), c_eveil)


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


## Plaques du nom sur deux murs plans verticaux en x = ±x_mur, à la hauteur y (quais
## sans voûte : stations aériennes).
static func noms_sans_voute(b: Balayage, z: Dictionary, x_mur: float, y: float, st: Dictionary) -> void:
	for pk in multiples_centres(b, float(z["pk"]), ESPACE_NOMS, float(z["demi_quai"]) - 6.0):
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var centre := tf.origin + tf.basis.x * (sg * (x_mur - 0.04)) + Vector3.UP * y
			Signaletique.plaque_nom(b.ctx.racine, b.m, centre, -tf.basis.x * sg, str(st["nom"]), H_LETTRES,
					PlanLigne.AMB_STATION)


## Plaques du nom de station le long des deux murs, à 2,5 m (lisibles depuis la cabine).
static func _noms(b: Balayage, z: Dictionary, a: float, st: Dictionary) -> void:
	var nom: String = st["nom"]
	# Plaque plane et verticale : son bord haut touche le piédroit, le bas reste devant.
	var h_plaque := H_LETTRES * 1.75 + 0.1
	var p := Vector2(x_mur(a, Y_NOM + h_plaque * 0.5) - 0.05, Y_NOM)
	var n2 := Vector2(-1.0, 0.0)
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
## 2. panneau de visée AVANCE_REPERE m plus loin, à hauteur des yeux, HORS GABARIT :
##    - quai central souterrain (Nation) : fixé par une console au piédroit opposé au quai ;
##    - quais latéraux et aériens : sur un poteau posé SUR le quai, RECUL_REPERE m en retrait
##      du nez (le poteau est derrière le panneau et ne touche jamais la voie).
const RECUL_REPERE := 0.95 # m entre le nez du quai et le bord du panneau
const Y_REPERE := 2.45 # centre du panneau au-dessus des pistes (yeux du conducteur ≈ 1,9 m)
const Y_REPERE_MUR := 2.2 # sur un piédroit (plus bas : la voûte rentre en montant)


## Pose du panneau de visée d'un sens : {centre, face, support, pied, vers_mur, x, x_voie}
## (x, x_voie : abscisses dans le repère du PK, pour les tests de gabarit).
static func pose_repere(b: Balayage, z: Dictionary, sens: float, pk_panneau: float) -> Dictionary:
	var entraxe := b.plan.ligne.entraxe
	var central: bool = bool(z["central"])
	var tf := b.repere(pk_panneau)
	var x_voie := sens * (entraxe * 0.5 + b.plan.ecart(pk_panneau))
	var face := tf.basis.z * sens
	if central and not bool(z.get("air_libre", false)):
		var a := demi_largeur(z, entraxe)
		var y_haut := Y_REPERE_MUR + Signaletique.DEMI_REPERE.y
		var x := sens * (x_mur(a, y_haut) - 0.16)
		var c := tf.origin + tf.basis.x * x + Vector3.UP * Y_REPERE_MUR
		return {"centre": c, "face": face, "support": "mur", "pied": c, "vers_mur": tf.basis.x * sens, "x": x,
			"x_voie": x_voie}
	var cote_quai := -sens if central else sens
	var x2 := x_voie + cote_quai * (PlanLigne.DEGAGEMENT + RECUL_REPERE + Signaletique.DEMI_REPERE.x)
	var c2 := tf.origin + tf.basis.x * x2 + Vector3.UP * Y_REPERE
	var pied := tf.origin + tf.basis.x * x2 + Vector3.UP * Y_QUAI
	return {"centre": c2, "face": face, "support": "poteau", "pied": pied, "vers_mur": Vector3.ZERO, "x": x2,
		"x_voie": x_voie}


static func reperes(b: Balayage, z: Dictionary) -> void:
	var entraxe := b.plan.ligne.entraxe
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
			var p := pose_repere(b, z, sens, pk_panneau)
			Signaletique.repere_arret(b.ctx.racine, b.m, p["centre"], p["face"], b.plan.ambiance(pk_panneau),
					str(p["support"]), p["pied"], p["vers_mur"])
