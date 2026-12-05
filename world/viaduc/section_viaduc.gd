class_name SectionViaduc
extends RefCounted
## Viaduc métallique de la ligne 6 (boulevard Vincent-Auriol, abords du pont de Bercy),
## d'après docs/ligne6/stations/viaduc_vincent_auriol.md : voies sur ballast, tablier en
## acier rivé peint gris-vert (poutres de rive à raidisseurs, ou en treillis aux abords des
## stations et des grands carrefours), voûtains de brique jaune sous le tablier, deux files
## de colonnes en fonte (une sous chaque voie) tous les 16 m, à base et chapiteau moulurés.
## Là où le rail est à moins de 3 m du sol, le tablier repose sur un mur de pierre ; là où
## le sol est plus haut que le rail, on bascule sur une tranchée (SectionTranchee).

const DEMI_TABLIER := 3.75
const Y_POUTRE_BAS := -1.7 # dessous des poutres de rive
const Y_POUTRE_HAUT := 0.45
const Y_SOUS_TABLIER := -0.95 # sous-face (voûtains)
const Y_MAIN_COURANTE := 1.1
const ESPACE_COLONNES := 16.0
const X_COLONNES := [-1.65, 1.65]
const ESPACE_RAIDISSEURS := 2.0
const PANNEAU_TREILLIS := 2.5
const H_MUR_PLEIN := 3.2 # sous ce dénivelé rail → sol, le tablier repose sur un mur



static func construire(b: Balayage) -> void:
	var hs := OutilsAirLibre.hauteurs_sol(b)
	var milieu := hs[hs.size() >> 1]
	if milieu > -0.6:
		SectionTranchee.construire(b, "rampe")
		return
	OutilsAirLibre.ballast(b, DEMI_TABLIER - 0.2)
	SectionVoie.voies(b)
	var treillis := _en_treillis(b.plan, (b.pk_a + b.pk_b) * 0.5)
	for s in [-1.0, 1.0]:
		var sg: float = s
		_poutre_de_rive(b, sg, treillis)
	dessous(b, DEMI_TABLIER, X_COLONNES, hs)


## Treillis (diagonales en N) près des stations aériennes, des grands carrefours et du pont.
static func _en_treillis(plan: PlanLigne, pk: float) -> bool:
	for z in plan.zones:
		if bool(z.get("air_libre", false)) and absf(pk - float(z["pk"])) < float(z["demi_quai"]) + 45.0:
			return true
	for f in plan.ligne.franchissements:
		var fd: Dictionary = f
		var t := str(fd.get("type_osm", ""))
		if absf(pk - float(fd.get("pk", -1e9))) < 30.0 and t in ["primary", "tertiary", "rail", "river"]:
			return true
	return false


## Poutre de rive côté sg (+1 droite, -1 gauche) : âme pleine à raidisseurs ou treillis,
## semelle haute, main courante.
static func _poutre_de_rive(b: Balayage, sg: float, treillis: bool) -> void:
	var x := sg * DEMI_TABLIER
	var xi := x - sg * 0.18
	# Face intérieure (côté voie) et semelle haute.
	b.ruban(Vector2(xi, SectionVoie.Y_SOL), Vector2(xi, Y_POUTRE_HAUT), Vector2(-sg, 0), OutilsAirLibre.C_FONTE)
	b.ruban(Vector2(xi, Y_POUTRE_HAUT), Vector2(x + sg * 0.06, Y_POUTRE_HAUT), Vector2(0, 1), OutilsAirLibre.C_FONTE)
	# Semelle basse (vue d'en dessous) et âme extérieure.
	b.ruban(Vector2(xi, Y_POUTRE_BAS), Vector2(x + sg * 0.06, Y_POUTRE_BAS), Vector2(0, -1), OutilsAirLibre.C_FONTE)
	if treillis:
		_treillis(b, x + sg * 0.05)
		b.ruban(Vector2(x, Y_POUTRE_HAUT - 0.3), Vector2(x, Y_POUTRE_HAUT), Vector2(sg, 0), OutilsAirLibre.C_FONTE)
		b.ruban(Vector2(x, Y_POUTRE_BAS), Vector2(x, Y_POUTRE_BAS + 0.3), Vector2(sg, 0), OutilsAirLibre.C_FONTE)
	else:
		b.ruban(Vector2(x, Y_POUTRE_BAS), Vector2(x, Y_POUTRE_HAUT), Vector2(sg, 0), OutilsAirLibre.C_FONTE)
		for pk in b.multiples(ESPACE_RAIDISSEURS, 1.0):
			var tf := b.repere(pk)
			var centre := tf.origin + tf.basis.x * (x + sg * 0.03) + Vector3.UP * ((Y_POUTRE_BAS + Y_POUTRE_HAUT) * 0.5)
			b.m.boite_vue(Transform3D(Basis(tf.basis.z, Vector3.UP, tf.basis.x * sg), centre),
					Vector3(0.06, (Y_POUTRE_HAUT - Y_POUTRE_BAS) * 0.5, 0.03), OutilsAirLibre.C_FONTE, b.plan.ambiance(pk), 0.0)
	# Main courante légère au-dessus de la poutre.
	OutilsAirLibre.garde_corps(b, x - sg * 0.05, Y_POUTRE_HAUT, Y_MAIN_COURANTE, sg, OutilsAirLibre.C_FONTE, 2.0)


## Treillis en N : montants et diagonales (bandes plates vues des deux côtés).
static func _treillis(b: Balayage, x: float) -> void:
	var y0 := Y_POUTRE_BAS + 0.3
	var y1 := Y_POUTRE_HAUT - 0.3
	for pk in b.multiples(PANNEAU_TREILLIS):
		var amb := b.plan.ambiance(pk)
		var p0 := _pt(b, pk, x, y0)
		var p1 := _pt(b, pk, x, y1)
		var pk2 := minf(pk + PANNEAU_TREILLIS, b.pk_b)
		var q1 := _pt(b, pk2, x, y1)
		OutilsAirLibre.poutre(b.m, p0, p1, Vector2(0.07, 0.04), OutilsAirLibre.C_FONTE, amb)
		OutilsAirLibre.poutre(b.m, p0, q1, Vector2(0.05, 0.03), OutilsAirLibre.C_FONTE, amb)


static func _pt(b: Balayage, pk: float, x: float, y: float) -> Vector3:
	var tf := b.repere(pk)
	return tf.origin + tf.basis.x * x + Vector3.UP * y


## Dessous du tablier (sous-face en voûtains, longerons, entretoises) et appuis : colonnes
## en fonte aux abscisses `xs` tous les 16 m, ou mur de pierre si le sol est proche.
## `hs` : hauteur du sol au-dessus du rail par tranche (OutilsAirLibre.hauteurs_sol).
static func dessous(b: Balayage, demi: float, xs: Array, hs: PackedFloat32Array) -> void:
	b.ruban(Vector2(-demi, Y_SOUS_TABLIER), Vector2(demi, Y_SOUS_TABLIER), Vector2(0, -1), OutilsAirLibre.C_BRIQUE_JAUNE)
	for xv in xs:
		var xl: float = xv
		b.ruban(Vector2(xl - 0.25, Y_POUTRE_BAS), Vector2(xl + 0.25, Y_POUTRE_BAS), Vector2(0, -1), OutilsAirLibre.C_FONTE)
		b.ruban(Vector2(xl - 0.25, Y_POUTRE_BAS), Vector2(xl - 0.25, Y_SOUS_TABLIER), Vector2(-1, 0), OutilsAirLibre.C_FONTE)
		b.ruban(Vector2(xl + 0.25, Y_POUTRE_BAS), Vector2(xl + 0.25, Y_SOUS_TABLIER), Vector2(1, 0), OutilsAirLibre.C_FONTE)
	for pk in b.multiples(4.0, 2.0):
		var tf := b.repere(pk)
		var centre := tf.origin + Vector3.UP * ((Y_POUTRE_BAS + Y_SOUS_TABLIER) * 0.5 + 0.1)
		b.m.boite(Transform3D(Basis(tf.basis.x, Vector3.UP, tf.basis.z), centre),
				Vector3(demi - 0.2, 0.3, 0.1), OutilsAirLibre.C_FONTE, b.plan.ambiance(pk), 0.0)
	# Murs de pierre là où le tablier est bas (rampes d'accès) : le haut est sous le tablier.
	var y_bas := PackedFloat32Array()
	var y_haut := PackedFloat32Array()
	var a_mur := false
	for i in hs.size():
		var bas := minf(hs[i], Y_SOUS_TABLIER)
		var plein := hs[i] > -H_MUR_PLEIN
		a_mur = a_mur or plein
		y_bas.append(bas - 0.3 if plein else Y_SOUS_TABLIER)
		y_haut.append(Y_SOUS_TABLIER)
	if a_mur:
		for s in [-1.0, 1.0]:
			var sg: float = s
			OutilsAirLibre.mur(b, sg * (demi - 0.15), y_bas, y_haut, sg, OutilsAirLibre.C_PIERRE_SOMBRE)
	for pk in b.multiples(ESPACE_COLONNES, 8.0):
		var h := b.plan.ligne.sol(pk) - b.plan.ligne.position_axe(pk).y
		var hauteur := Y_POUTRE_BAS - h
		if h > -H_MUR_PLEIN or hauteur < 1.0:
			continue
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var base_col := Basis(tf.basis.x, Vector3.UP, tf.basis.z)
		var tete := tf.origin + Vector3.UP * Y_POUTRE_BAS
		b.m.boite(Transform3D(base_col, tete - Vector3.UP * 0.2), Vector3(demi - 0.6, 0.2, 0.3), OutilsAirLibre.C_FONTE, amb, 0.0)
		for xv in xs:
			var xl: float = xv
			var pied := tf.origin + tf.basis.x * xl + Vector3.UP * (h - 0.3)
			_colonne_fonte(b.m, pied, hauteur + 0.1, base_col, amb)


## Colonne en fonte cannelée (12 pans) évasée vers le bas, socle et chapiteau moulurés.
static func _colonne_fonte(m: MaillageMonde, pied: Vector3, hauteur: float, base: Basis, amb: float) -> void:
	m.boite_vue(Transform3D(base, pied + Vector3.UP * 0.45), Vector3(0.42, 0.45, 0.42), OutilsAirLibre.C_FONTE, amb, 0.0)
	# Massif de fondation en pierre : le sol de la ville (grille IGN de 12,5 m) peut passer
	# jusqu'à 1,5 m plus bas que le profil de la ligne ; la colonne ne flotte jamais.
	m.boite_vue(Transform3D(base, pied - Vector3.UP * 0.75), Vector3(0.6, 0.75, 0.6), OutilsAirLibre.C_PIERRE_SOMBRE, amb, 0.0)
	m.boite_vue(Transform3D(base, pied + Vector3.UP * 1.0), Vector3(0.34, 0.1, 0.34), OutilsAirLibre.C_FONTE, amb, 0.0)
	var fut := maxf(hauteur - 1.75, 0.5)
	OutilsAirLibre.colonne(m, pied + Vector3.UP * 1.1, fut, 0.3, 0.24, 12, OutilsAirLibre.C_FONTE, amb)
	var haut := pied + Vector3.UP * (1.1 + fut)
	OutilsAirLibre.colonne(m, haut, 0.35, 0.25, 0.42, 12, OutilsAirLibre.C_FONTE, amb)
	m.boite_vue(Transform3D(base, haut + Vector3.UP * 0.45), Vector3(0.48, 0.1, 0.48), OutilsAirLibre.C_FONTE, amb, 0.0)
