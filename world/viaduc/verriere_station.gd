class_name VerriereStation
extends RefCounted
## Couvertures des stations à l'air libre de la ligne 6 :
## - verrière à deux grands versants vitrés (Quai de la Gare, Chevaleret, Nationale) sur
##   fermes métalliques à treillis gris clair, bas des versants en tôle, pannes, lanterneau
##   de faîtage, pignons vitrés aux extrémités, suspensions coniques bleu-gris ;
## - marquises à un versant de Bel-Air : sous-face blanche lambrissée, poutre treillis
##   blanche en rive, colonnes de fonte blanches, réglettes lumineuses.
## Le vitrage est un maillage à part (transparent, world/viaduc/verre.gdshader).

const DEBORD := 7.0 # m de verrière au-delà de chaque bout de quai
const PENTE := 0.58 # tan(30°) environ
const LARGEUR_TOLE := 2.4
const ESPACE_FERMES := 5.0
const ESPACE_SUSPENSIONS := 7.5
const Y_GABARIT := 4.3 # rien en dessous au-dessus des voies (passage des rames)
const C_TOLE := Color(0.6, 0.62, 0.62, 0.5) # ACIER : tôle nervurée
const C_SUSPENSION := Color(0.36, 0.44, 0.52, 0.0) # UNI : émail bleu-gris
const C_AMPOULE := Color(1.0, 0.95, 0.85, 1.0) # EMISSIF (allumée jour et nuit)
const C_VERRE := Color(0.5, 0.53, 0.54, 0.0) # teinte des petits-bois (verre.gdshader)
const C_LAMBRIS := Color(0.93, 0.93, 0.9, 0.0)
## Projecteurs bleus posés sur la charpente, allumés la nuit seulement (fiches Quai de la Gare,
## Glacière, Nationale : « projecteurs bleus sur la charpente la nuit », Wikipédia).
const C_PROJECTEUR := Color(0.3, 0.5, 1.0, 1.0) # EMISSIF bleu
const NUIT_PROJECTEUR := -0.9 # UV2.y < 0 : la nuit seulement, discret (pas d'éblouissement)
const ESPACE_PROJECTEURS := 10.0

static var _materiau_verre: ShaderMaterial = null


static func materiau_verre() -> ShaderMaterial:
	if _materiau_verre == null:
		_materiau_verre = ShaderMaterial.new()
		_materiau_verre.shader = load("res://world/viaduc/verre.gdshader") as Shader
		_materiau_verre.render_priority = 1
		MeteoMonde.inscrire(_materiau_verre)
	return _materiau_verre


## Balayage restreint à [lo, hi] (même morceau), ou null si vide.
static func _sous(b: Balayage, lo: float, hi: float) -> Balayage:
	var a := maxf(lo, b.pk_a)
	var c := minf(hi, b.pk_b)
	if c - a < 0.05:
		return null
	return Balayage.new(b.ctx, b.plan, a, c, b.base_u)


## Bande d'un profil dans un autre maillage que b.m (le vitrage).
static func _ruban_dans(b: Balayage, m: MaillageMonde, p: Vector2, q: Vector2, n2: Vector2, c: Color) -> void:
	var base := m.sommets.size()
	var lg := p.distance_to(q)
	for i in b.pks.size():
		var nv := (b.dr[i] * n2.x + Vector3.UP * n2.y).normalized()
		var u := float(b.pks[i] - b.base_u)
		m.sommet(b.point(i, p.x, p.y), nv, c, Vector2(u, 0.0), b.amb[i], 0.0)
		m.sommet(b.point(i, q.x, q.y), nv, c, Vector2(u, lg), b.amb[i], 0.0)
	for i in b.pks.size() - 1:
		var j := base + i * 2
		m.quad_idx(j, j + 1, j + 3, j + 2)


static func verriere(b0: Balayage, z: Dictionary, ae: float, y_mur: float) -> void:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"]) + DEBORD
	var b := _sous(b0, pk0 - demi, pk0 + demi)
	if b == null:
		return
	var y_faite := y_mur + ae * PENTE
	var verre := MaillageMonde.new()
	for s in [-1.0, 1.0]:
		var sg: float = s
		var n2 := Vector2(sg * PENTE, 1.0).normalized()
		var x_tole := ae - LARGEUR_TOLE
		var y_tole := y_mur + LARGEUR_TOLE * PENTE
		b.ruban(Vector2(sg * (ae + 0.3), y_mur - 0.17), Vector2(sg * x_tole, y_tole), n2, C_TOLE)
		_ruban_dans(b, verre, Vector2(sg * x_tole, y_tole), Vector2(sg * 0.6, y_faite - 0.6 * PENTE), n2, C_VERRE)
		# Pannes (le long de la station) : basse, milieu ; chéneau en rive.
		for t in [0.0, 0.5]:
			var x := lerpf(x_tole, 0.6, float(t))
			var y := y_mur + (ae - x) * PENTE
			b.caisson(sg * x - 0.06, sg * x + 0.06, y - 0.16, y - 0.02, OutilsAirLibre.C_FONTE_CLAIRE)
		b.caisson(sg * (ae + 0.05) - 0.12, sg * (ae + 0.05) + 0.12, y_mur - 0.3, y_mur - 0.1, OutilsAirLibre.C_FONTE)
	# Lanterneau de faîtage (opaque) : petit toit à deux pans au-dessus du faîtage.
	for s in [-1.0, 1.0]:
		var sg: float = s
		b.ruban(Vector2(sg * 0.9, y_faite - 0.6 * PENTE + 0.25), Vector2(0.0, y_faite + 0.45),
				Vector2(sg * 0.5, 1.0).normalized(), C_TOLE)
		b.ruban(Vector2(sg * 0.6, y_faite - 0.6 * PENTE), Vector2(sg * 0.6, y_faite - 0.6 * PENTE + 0.27 + (0.2 + 0.6 * PENTE) / 3.0),
				Vector2(sg, 0), OutilsAirLibre.C_FONTE_CLAIRE)
	_fermes(b, pk0, ae, y_mur, y_faite)
	_suspensions(b, z)
	_projecteurs(b, pk0, float(z["demi_quai"]), ae, y_mur)
	_pignons_vitres(b, verre, pk0, demi, ae, y_mur, y_faite)
	if verre.nombre_sommets() > 0:
		var mi := MeshInstance3D.new()
		mi.name = "Verriere"
		mi.mesh = verre.vers_mesh()
		mi.material_override = materiau_verre()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.ctx.racine.add_child(mi)
		b.ctx.racine.set_meta("verre", verre.nombre_sommets())


## Fermes à treillis : arbalétriers, entrait au-dessus du gabarit, poinçon et diagonales.
static func _fermes(b: Balayage, pk0: float, ae: float, y_mur: float, y_faite: float) -> void:
	for pk in SectionStation.multiples_centres(b, pk0, ESPACE_FERMES, 200.0):
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var c := OutilsAirLibre.C_FONTE_CLAIRE
		var faite := tf.origin + Vector3.UP * y_faite
		var y_e := Y_GABARIT + 0.2
		var milieu_e := tf.origin + Vector3.UP * y_e
		OutilsAirLibre.poutre(b.m, milieu_e - tf.basis.x * ae, milieu_e + tf.basis.x * ae, Vector2(0.05, 0.07), c, amb)
		OutilsAirLibre.poutre(b.m, milieu_e, faite, Vector2(0.04, 0.04), c, amb)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var rive := tf.origin + tf.basis.x * (sg * ae) + Vector3.UP * y_mur
			OutilsAirLibre.poutre(b.m, rive, faite, Vector2(0.06, 0.09), c, amb)
			for k in 3:
				var t0 := float(k) / 3.0
				var t1 := float(k + 1) / 3.0
				var bas := milieu_e + tf.basis.x * (sg * ae * (1.0 - t0))
				var haut := rive.lerp(faite, t1)
				OutilsAirLibre.poutre(b.m, bas, haut, Vector2(0.025, 0.025), c, amb)


## Suspensions émaillées bleu-gris au-dessus des quais (abat-jour conique, ampoule).
static func _suspensions(b: Balayage, z: Dictionary) -> void:
	var e := b.plan.ligne.entraxe * 0.5 + PlanLigne.DEGAGEMENT
	for pk in SectionStation.multiples_centres(b, float(z["pk"]), ESPACE_SUSPENSIONS, float(z["demi_quai"]) - 2.0):
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var haut := tf.origin + tf.basis.x * (sg * (e + 2.0)) + Vector3.UP * (Y_GABARIT + 0.2)
			var bas := haut - Vector3.UP * 0.75
			OutilsAirLibre.poutre(b.m, haut, bas, Vector2(0.01, 0.01), OutilsAirLibre.C_FONTE, amb)
			OutilsAirLibre.colonne(b.m, bas - Vector3.UP * 0.3, 0.3, 0.32, 0.08, 8, C_SUSPENSION, amb)
			b.m.disque(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), bas - Vector3.UP * 0.29), 0.2, 8, C_AMPOULE, amb, 1.6)


## Petits projecteurs bleus au pied des arbalétriers, tournés vers la verrière (nuit seulement).
static func _projecteurs(b: Balayage, pk0: float, demi: float, ae: float, y_mur: float) -> void:
	for pk in SectionStation.multiples_centres(b, pk0 + 2.5, ESPACE_PROJECTEURS, demi - 3.0):
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var centre := tf.origin + tf.basis.x * (sg * (ae - 0.35)) + Vector3.UP * (y_mur + 0.12)
			var vers := (Vector3.UP * 0.8 - tf.basis.x * sg * 0.6).normalized()
			b.m.boite(Transform3D(Basis(tf.basis.z, vers, tf.basis.z.cross(vers)).orthonormalized(), centre),
					Vector3(0.09, 0.05, 0.09), C_PROJECTEUR, amb, NUIT_PROJECTEUR)


## Pignons vitrés au-dessus du gabarit des rames, avec leur cadre.
static func _pignons_vitres(b: Balayage, verre: MaillageMonde, pk0: float, demi: float, ae: float, y_mur: float,
		y_faite: float) -> void:
	for bout in [pk0 - demi, pk0 + demi]:
		var pk: float = bout
		if pk < b.pk_a - 0.05 or pk > b.pk_b + 0.05:
			continue
		var tf := b.repere(pk)
		var amb := b.plan.ambiance(pk)
		var xg := ae - (Y_GABARIT - y_mur) / PENTE
		var g := tf.origin - tf.basis.x * xg + Vector3.UP * Y_GABARIT
		var d := tf.origin + tf.basis.x * xg + Vector3.UP * Y_GABARIT
		var f := tf.origin + Vector3.UP * y_faite
		var i0 := verre.sommet(g, tf.basis.z, C_VERRE, Vector2(-xg, Y_GABARIT), amb, 0.0)
		verre.sommet(d, tf.basis.z, C_VERRE, Vector2(xg, Y_GABARIT), amb, 0.0)
		verre.sommet(f, tf.basis.z, C_VERRE, Vector2(0.0, y_faite), amb, 0.0)
		verre.indices.append_array(PackedInt32Array([i0, i0 + 1, i0 + 2]))
		OutilsAirLibre.poutre(b.m, g, d, Vector2(0.06, 0.1), OutilsAirLibre.C_FONTE_CLAIRE, amb)
		OutilsAirLibre.poutre(b.m, g, f, Vector2(0.06, 0.06), OutilsAirLibre.C_FONTE_CLAIRE, amb)
		OutilsAirLibre.poutre(b.m, d, f, Vector2(0.06, 0.06), OutilsAirLibre.C_FONTE_CLAIRE, amb)


## Marquises de Bel-Air au-dessus des deux quais (longueur des quais).
static func marquises(b0: Balayage, z: Dictionary, e: float, a: float) -> void:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var b := _sous(b0, pk0 - demi, pk0 + demi)
	if b == null:
		return
	for s in [-1.0, 1.0]:
		var sg: float = s
		var arriere := Vector2(sg * a, 3.55)
		var avant := Vector2(sg * (e + 0.35), 3.25)
		var n_bas := Vector2(-sg * 0.1, -1.0).normalized()
		b.ruban(arriere - Vector2(0, 0.05), avant - Vector2(0, 0.05), n_bas, C_LAMBRIS)
		b.ruban(arriere + Vector2(0, 0.03), avant + Vector2(0, 0.03), -n_bas, C_TOLE)
		# Poutre treillis blanche de rive : membrures et diagonales.
		var xr := avant.x
		b.caisson(xr - 0.05, xr + 0.05, 3.15, 3.3, OutilsAirLibre.C_BLANC)
		b.caisson(xr - 0.05, xr + 0.05, 2.75, 2.85, OutilsAirLibre.C_BLANC)
		for pk in b.multiples(1.5):
			var tf := b.repere(pk)
			var p0 := tf.origin + tf.basis.x * xr + Vector3.UP * 2.85
			var p1 := b.repere(minf(pk + 1.5, b.pk_b)).origin + tf.basis.x * xr + Vector3.UP * 3.15
			OutilsAirLibre.poutre(b.m, p0, p1, Vector2(0.02, 0.02), OutilsAirLibre.C_BLANC, b.plan.ambiance(pk))
		# Réglette lumineuse sous la marquise.
		var xl := sg * (e + 1.6)
		b.ruban(Vector2(xl - 0.06, 3.38), Vector2(xl + 0.06, 3.38), Vector2(0, -1), C_AMPOULE, 1.0, 1.4)
		for pk in SectionStation.multiples_centres(b, pk0, 9.0, demi - 1.0):
			var tf := b.repere(pk)
			var pied := tf.origin + tf.basis.x * (sg * (e + 0.7)) + Vector3.UP * SectionStation.Y_QUAI
			var amb := b.plan.ambiance(pk)
			OutilsAirLibre.colonne(b.m, pied, 2.0, 0.14, 0.11, 8, OutilsAirLibre.C_BLANC, amb)
			OutilsAirLibre.colonne(b.m, pied + Vector3.UP * 2.0, 0.35, 0.11, 0.22, 8, OutilsAirLibre.C_BLANC, amb)
