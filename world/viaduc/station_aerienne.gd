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
## Quais, repères, plaques et mobilier : API de world/station/ (docs/contrats/monde.md,
## « Construire un quai sans voûte »), avec le style de la station (StyleStation).

const Y_QUAI := SectionStation.Y_QUAI
const H_MUR := 3.0 # haut des murs de brique au-dessus du rail
const EPAIS_MUR := 0.35
const C_CARREAU := Color(0.95, 0.95, 0.92, 0.25) # CARRELAGE
const C_ARMOIRE := Color(0.9, 0.9, 0.88, 0.5) # ACIER laqué blanc
const C_POIGNEE := Color(0.15, 0.15, 0.15, 0.0) # UNI


static func construire(b: Balayage, z: Dictionary, quai: bool) -> void:
	var entraxe := b.plan.ligne.entraxe
	var a := SectionStation.demi_largeur(z, entraxe)
	var tranchee := str(z.get("situation", "")) == "tranchee"
	var hs := OutilsAirLibre.hauteurs_sol(b)
	var e := entraxe * 0.5 + PlanLigne.DEGAGEMENT
	OutilsAirLibre.ballast(b, a)
	SectionVoie.voies(b)
	var st := StyleStation.de_zone(b.plan.ligne.id, z)
	SectionStation.construire_quais(b, z, st)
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
		if not tranchee:
			_armoires(b, z, a)
		SectionStation.noms_sans_voute(b, z, a - 0.04, 2.3, st)
		MobilierStation.construire_sans_voute(b, z, a, st)
		Voyageurs.construire(b, z, entraxe)
	SectionStation.reperes(b, z)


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


## Armoires électriques blanches contre les murs, près des bouts de quai (photos de
## Quai de la Gare) : caisson, porte en léger retrait, poignée sombre.
static func _armoires(b: Balayage, z: Dictionary, a: float) -> void:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	for f in [-1.0, 1.0]:
		var pk: float = pk0 + float(f) * (demi - 7.0)
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var vers_quai := -tf.basis.x * sg
			var base := Basis(tf.basis.z, Vector3.UP, vers_quai).orthonormalized()
			var c := tf.origin + tf.basis.x * (sg * (a - 0.25)) + Vector3.UP * (Y_QUAI + 0.95)
			b.m.boite(Transform3D(base, c), Vector3(0.45, 0.95, 0.22), C_ARMOIRE, PlanLigne.AMB_STATION, 0.0)
			b.m.boite(Transform3D(base, c + vers_quai * 0.225 + Vector3.UP * 0.1), Vector3(0.02, 0.12, 0.01),
					C_POIGNEE, PlanLigne.AMB_STATION, 0.0)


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
