class_name StationAerienne
extends RefCounted
## Stations à l'air libre de la ligne 6 (docs/ligne6/stations/_gabarits_communs.md) :
## - sur viaduc (Quai de la Gare, Chevaleret, Nationale) : tablier élargi sur colonnes de
##   fonte, murs de brique à motifs côté extérieur (carreaux blancs biseautés à l'intérieur),
##   piliers d'angle en pierre, grande verrière à deux versants (VerriereStation) ;
## - en tranchée (Bel-Air) : murs de soutènement, deux marquises à un versant.
## Quais latéraux de 4 m (même géométrie que SectionStation.quais : les voyageurs et les
## repères d'arrêt y retrouvent leurs marques), bande claire de bord de quai, bande d'éveil,
## plaques du nom, repères d'arrêt (même règle que les stations souterraines), sièges.
## NB : l'API publique de world/station/ n'étant pas encore documentée dans
## docs/contrats/monde.md, les quais sont construits ici (simples).

const Y_QUAI := SectionStation.Y_QUAI
const LARGEUR_BANDE := SectionStation.LARGEUR_BANDE
const LARGEUR_EVEIL := SectionStation.LARGEUR_EVEIL
const H_MUR := 3.0 # haut des murs de brique au-dessus du rail
const EPAIS_MUR := 0.35
const ESPACE_NOMS := 15.0
const C_QUAI := Color(0.36, 0.36, 0.37, 0.75) # DALLES gris foncé (fiches : sol gris foncé)
const C_BANDE := Color(0.96, 0.95, 0.9, 1.0) # EMISSIF faible
const C_EVEIL := Color(0.7, 0.7, 0.68, 0.75)
const C_POINTILLE := Color(0.95, 0.95, 0.92, 0.0)
const C_NEZ := Color(0.32, 0.32, 0.32, 0.375)
const C_CARREAU := Color(0.95, 0.95, 0.92, 0.25) # CARRELAGE
## Couleur des sièges par station (fiches) : blancs (Quai de la Gare), rouges (Chevaleret),
## bancs bordeaux (Nationale), rouge-orangé (Bel-Air).
const SIEGES := {"quai_de_la_gare": Color(0.92, 0.92, 0.9, 0.0), "chevaleret": Color(0.72, 0.1, 0.08, 0.0),
		"nationale": Color(0.45, 0.08, 0.08, 0.625), "bel_air": Color(0.88, 0.36, 0.12, 0.0)}


static func construire(b: Balayage, z: Dictionary, quai: bool) -> void:
	var entraxe := b.plan.ligne.entraxe
	var a := SectionStation.demi_largeur(z, entraxe)
	var tranchee := str(z.get("situation", "")) == "tranchee"
	var hs := OutilsAirLibre.hauteurs_sol(b)
	var e := entraxe * 0.5 + PlanLigne.DEGAGEMENT
	OutilsAirLibre.ballast(b, a)
	SectionVoie.voies(b)
	_quais(b, z, entraxe)
	if tranchee:
		SectionTranchee.murs(b, a, hs, OutilsAirLibre.C_BLANC)
		for s in [-1.0, 1.0]:
			var sg: float = s
			b.ruban(Vector2(sg * (a - 0.01), Y_QUAI), Vector2(sg * (a - 0.01), 2.8), Vector2(-sg, 0), C_CARREAU)
		VerriereStation.marquises(b, z, e, a)
		_pignons(b, z, SectionTranchee.DEMI_LARGEUR, a, SectionVoie.Y_SOL, -1.0, SectionTranchee.C_MUR)
	else:
		_murs(b, a)
		SectionViaduc.dessous(b, a + EPAIS_MUR, [-5.2, -1.65, 1.65, 5.2], hs)
		VerriereStation.verriere(b, z, a + EPAIS_MUR, H_MUR + 0.2)
		_pignons(b, z, SectionViaduc.DEMI_TABLIER, a + EPAIS_MUR, SectionViaduc.Y_POUTRE_BAS, H_MUR + 0.2,
				OutilsAirLibre.C_BRIQUE)
		_piliers_angle(b, z, a + EPAIS_MUR)
	if quai:
		_noms(b, z, a)
		_sieges(b, z, a)
		Voyageurs.construire(b, z, entraxe)
	_reperes(b, z, entraxe)


## Quais : dessus, nez, arête et bande claire faiblement lumineuses, bande d'éveil,
## ligne pointillée blanche (stations aériennes).
static func _quais(b: Balayage, z: Dictionary, entraxe: float) -> void:
	var pk: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	if b.pk_b <= pk - demi + 0.01 or b.pk_a >= pk + demi - 0.01:
		return
	for q in SectionStation.quais(z, entraxe):
		var pq: Array = q
		b.ruban(Vector2(float(pq[0]), Y_QUAI), Vector2(float(pq[1]), Y_QUAI), Vector2(0, 1), C_QUAI)
		for bord in pq[2]:
			var bd: Array = bord
			var xb: float = bd[0]
			var vv: float = bd[1]
			b.ruban(Vector2(xb, SectionVoie.Y_SOL), Vector2(xb, Y_QUAI - 0.06), Vector2(vv, 0), C_NEZ)
			b.ruban(Vector2(xb, Y_QUAI - 0.06), Vector2(xb, Y_QUAI + 0.005), Vector2(vv, 0), C_BANDE, 1.0, 0.5)
			var xi := xb - vv * LARGEUR_BANDE
			b.ruban(Vector2(xb, Y_QUAI + 0.005), Vector2(xi, Y_QUAI + 0.005), Vector2(0, 1), C_BANDE, 1.0, 0.7)
			b.ruban(Vector2(xi, Y_QUAI + 0.004), Vector2(xi - vv * LARGEUR_EVEIL, Y_QUAI + 0.004), Vector2(0, 1), C_EVEIL)
			var xp := xi - vv * (LARGEUR_EVEIL + 0.25)
			for p in b.multiples(0.6):
				var tf := b.repere(p)
				var c := tf.origin + tf.basis.x * xp + Vector3.UP * (Y_QUAI + 0.006)
				b.m.panneau(Transform3D(Basis(tf.basis.x, -tf.basis.z, Vector3.UP), c), Vector2(0.04, 0.15),
						C_POINTILLE, b.plan.ambiance(p), 0.0)


## Murs de rive : carreaux blancs côté quai, brique à motifs côté rue (deux bandeaux clairs),
## chaperon ; poutre de rive sous le quai.
static func _murs(b: Balayage, a: float) -> void:
	var ae := a + EPAIS_MUR
	for s in [-1.0, 1.0]:
		var sg: float = s
		b.ruban(Vector2(sg * a, Y_QUAI), Vector2(sg * a, H_MUR), Vector2(-sg, 0), C_CARREAU)
		var n := Vector2(sg, 0)
		var bas := SectionViaduc.Y_POUTRE_BAS
		b.ruban(Vector2(sg * ae, bas), Vector2(sg * ae, 1.1), n, OutilsAirLibre.C_FONTE)
		OutilsAirLibre.mur(b, sg * ae, _cst(b, 1.1), _cst(b, H_MUR + 0.2), sg, OutilsAirLibre.C_BRIQUE,
				OutilsAirLibre.ECHELLE_BRIQUE)
		for yb in [1.6, 2.55]:
			var y: float = yb
			b.ruban(Vector2(sg * (ae + 0.02), y), Vector2(sg * (ae + 0.02), y + 0.16), n, OutilsAirLibre.C_BRIQUE_JAUNE)
		b.ruban(Vector2(sg * (a - 0.03), H_MUR + 0.2), Vector2(sg * (ae + 0.05), H_MUR + 0.2), Vector2(0, 1),
				OutilsAirLibre.C_PIERRE)
		b.ruban(Vector2(sg * (a + 0.05), bas), Vector2(sg * ae, bas), Vector2(0, -1), OutilsAirLibre.C_FONTE)


static func _cst(b: Balayage, v: float) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(b.pks.size())
	t.fill(v)
	return t


## Murs en travers aux deux bouts de la station (passage de la largeur courante à la station).
## y1 < 0 : jusqu'au haut des murs de tranchée (sol).
static func _pignons(b: Balayage, z: Dictionary, x0: float, x1: float, y0: float, y_haut: float, c: Color) -> void:
	for bout in [[float(z["debut"]), 1.0], [float(z["fin"]), -1.0]]:
		var bt: Array = bout
		var pk: float = bt[0]
		if pk < b.pk_a - 0.05 or pk > b.pk_b + 0.05:
			continue
		var tf := b.repere(pk)
		var n: Vector3 = tf.basis.z * float(bt[1])
		var amb := b.plan.ambiance(pk)
		var y1 := y_haut
		if y1 < 0.0:
			y1 = clampf(b.plan.ligne.sol(pk) - b.plan.ligne.position_axe(pk).y, SectionTranchee.H_MIN, SectionTranchee.H_MAX)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var p0 := tf.origin + tf.basis.x * (sg * x0)
			var p1 := tf.origin + tf.basis.x * (sg * x1)
			b.m.quad(p0 + Vector3.UP * y0, p1 + Vector3.UP * y0, p1 + Vector3.UP * y1, p0 + Vector3.UP * y1, n, c, amb, 0.0,
					Vector2(0, y0), Vector2(x1 - x0, y1 - y0) * OutilsAirLibre.ECHELLE_BRIQUE)


## Piliers d'angle en pierre (décor : couronnement sculpté), du sol au-dessus des murs.
static func _piliers_angle(b: Balayage, z: Dictionary, ae: float) -> void:
	for pk_v in [float(z["pk"]) - float(z["demi_quai"]) - 3.0, float(z["pk"]) + float(z["demi_quai"]) + 3.0]:
		var pk: float = pk_v
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var sol := b.plan.ligne.sol(pk) - b.plan.ligne.position_axe(pk).y
		var h := H_MUR + 1.0 - sol
		for s in [-1.0, 1.0]:
			var sg: float = s
			var base := Basis(tf.basis.x, Vector3.UP, tf.basis.z)
			var c := tf.origin + tf.basis.x * (sg * (ae + 0.25)) + Vector3.UP * (sol + h * 0.5)
			b.m.boite(Transform3D(base, c), Vector3(0.75, h * 0.5, 0.75), OutilsAirLibre.C_PIERRE, amb, 0.0)
			var haut := c + Vector3.UP * (h * 0.5 + 0.35)
			b.m.boite(Transform3D(base, haut), Vector3(0.9, 0.35, 0.9), OutilsAirLibre.C_PIERRE_SOMBRE, amb, 0.0)
			b.m.disque(Transform3D(Basis(tf.basis.z, Vector3.UP, tf.basis.x * sg), c + tf.basis.x * (sg * 0.77) + Vector3.UP * (h * 0.3)),
					0.45, 12, OutilsAirLibre.C_PIERRE_SOMBRE, amb, 0.0)


## Plaques du nom sur les murs, côté quai, tous les 15 m.
static func _noms(b: Balayage, z: Dictionary, a: float) -> void:
	var nom := str((z["station"] as Dictionary).get("nom", ""))
	for pk in SectionStation.multiples_centres(b, float(z["pk"]), ESPACE_NOMS, float(z["demi_quai"]) - 6.0):
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var centre := tf.origin + tf.basis.x * (sg * (a - 0.04)) + Vector3.UP * 2.3
			Signaletique.plaque_nom(b.ctx.racine, b.m, centre, -tf.basis.x * sg, nom, SectionStation.H_LETTRES,
					b.plan.ambiance(pk))


## Sièges (groupes de 4) ou bancs contre les murs, tous les 15 m entre les plaques.
static func _sieges(b: Balayage, z: Dictionary, a: float) -> void:
	var id := str((z["station"] as Dictionary).get("id", ""))
	var c: Color = SIEGES.get(id, Color(0.8, 0.8, 0.78, 0.0))
	for pk in SectionStation.multiples_centres(b, float(z["pk"]) + 7.5, ESPACE_NOMS, float(z["demi_quai"]) - 10.0):
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var base := Basis(tf.basis.z, Vector3.UP, -tf.basis.x * sg)
			var pied := tf.origin + tf.basis.x * (sg * (a - 0.45)) + Vector3.UP * Y_QUAI
			b.m.boite_vue(Transform3D(base, pied + Vector3.UP * 0.2), Vector3(1.0, 0.2, 0.2), OutilsAirLibre.C_FONTE, amb, 0.0)
			for k in 4:
				var p := pied + tf.basis.z * (float(k) - 1.5) * 0.52
				b.m.boite_vue(Transform3D(base, p + Vector3.UP * 0.45), Vector3(0.23, 0.04, 0.22), c, amb, 0.0)
				b.m.boite_vue(Transform3D(base, p + Vector3.UP * 0.75 + tf.basis.x * (sg * 0.2)), Vector3(0.23, 0.26, 0.03),
						c, amb, 0.0)


## Repères d'arrêt (même règle que SectionStation : marque au sol au point d'arrêt exact,
## panneau de visée 7 m plus loin côté quai).
static func _reperes(b: Balayage, z: Dictionary, entraxe: float) -> void:
	for s in [1.0, -1.0]:
		var sens: float = s
		var cote_quai := sens
		var pk_arret := PlanLigne.pk_repere(z, sens)
		if pk_arret >= b.pk_a and pk_arret < b.pk_b:
			var tf := b.repere(pk_arret)
			var xb := sens * entraxe * 0.5 + cote_quai * PlanLigne.DEGAGEMENT
			var vers_voie := -tf.basis.x * cote_quai
			var bande := tf.origin + tf.basis.x * (xb + cote_quai * LARGEUR_BANDE * 0.5) + Vector3.UP * Y_QUAI
			var nez := tf.origin + tf.basis.x * xb + Vector3.UP * (Y_QUAI - 0.15)
			Signaletique.marque_arret(b.m, bande, nez, vers_voie, tf.basis.z, b.plan.ambiance(pk_arret))
		var pk_panneau := pk_arret + sens * SectionStation.AVANCE_REPERE
		if pk_panneau >= b.pk_a and pk_panneau < b.pk_b:
			var tf2 := b.repere(pk_panneau)
			var x := sens * entraxe * 0.5 + cote_quai * 1.7
			var pied := tf2.origin + tf2.basis.x * x + Vector3.UP * SectionTunnel.Y_SOL
			Signaletique.repere_arret(b.ctx.racine, b.m, pied, tf2.basis.z * sens, b.plan.ambiance(pk_panneau))
