class_name Signaux
extends RefCounted
## Signaux lumineux de sortie de station (un par sens, près du bout du quai, à droite
## de la voie) : boîtier noir à trois feux (rouge, jaune, vert de haut en bas), feu vert
## allumé (EMISSIF + halo additif), feux éteints sombres, petites visières.
## Juste dessous, sur le poteau (réglage formes_signaux) : pictogramme de forme
## (rond = voie libre) et mot « VOIE LIBRE » discret. Étape 1 : tous les signaux sont à voie libre.

const CHEMIN_HALO := "res://world/signaux/halo.gdshader"
const X_SIGNAL := 1.65 # m entre l'axe de la voie et le poteau, côté droit du sens de marche
const Y_TETE := 2.0 # centre du boîtier au-dessus des pistes
const ECART_FEUX := 0.22

const C_BOITIER := Color(0.025, 0.025, 0.03, 0.0) # UNI noir
const C_POTEAU := Color(0.15, 0.15, 0.16, 0.5) # ACIER peint
const C_VERT := Color(0.15, 1.0, 0.45, 1.0) # EMISSIF
const C_ROUGE_ETEINT := Color(0.16, 0.03, 0.03, 0.0)
const C_JAUNE_ETEINT := Color(0.15, 0.11, 0.02, 0.0)
const C_VERT_ETEINT := Color(0.02, 0.1, 0.05, 0.0)
const C_PLAQUE := Color(0.9, 0.9, 0.88, 0.0)
const C_PICTO_FOND := Color(0.02, 0.02, 0.02, 0.0)
const C_PICTO := Color(0.85, 1.0, 0.9, 1.0) # EMISSIF faible (rond clair)

static var _materiau_halo: ShaderMaterial = null


static func materiau_halo() -> ShaderMaterial:
	if _materiau_halo == null:
		_materiau_halo = ShaderMaterial.new()
		_materiau_halo.shader = load(CHEMIN_HALO) as Shader
	return _materiau_halo


## Construit les signaux dont le PK tombe dans [a, b[.
static func construire(ctx: ContexteMorceau, plan: PlanLigne, a: float, b: float) -> void:
	for s in plan.signaux:
		var sig: Dictionary = s
		var pk: float = float(sig["pk"])
		if pk < a or pk >= b:
			continue
		_signal(ctx, plan, pk, float(int(sig["sens"])))
		ctx.signaux += 1


static func _signal(ctx: ContexteMorceau, plan: PlanLigne, pk: float, sens: float) -> void:
	var ligne := plan.ligne
	var tf := Balayage.repere_de(ligne, ctx.origine, pk)
	var x_voie := sens * (ligne.entraxe * 0.5 + plan.ecart(pk))
	var x := x_voie + sens * X_SIGNAL
	var en_station := not plan.zone_a(pk).is_empty()
	# Pied sur la banquette du tunnel ; sur le sol de voie en station et à l'air libre (ballast).
	var y_pied := SectionTunnel.Y_SOL if en_station or ligne.air_libre(pk) else SectionTunnel.Y_BANQUETTE
	var amb := plan.ambiance(pk)
	var face := tf.basis.z * sens # vers le train qui arrive
	var base := Signaletique.base_face(face)
	var pied := tf.origin + tf.basis.x * x + Vector3.UP * y_pied
	var tete := tf.origin + tf.basis.x * x + Vector3.UP * Y_TETE
	var m := ctx.m
	# Poteau, boîtier, plaque d'identification blanche sous le boîtier.
	var h_poteau := (Y_TETE - 0.36 - y_pied) * 0.5
	m.boite_vue(Transform3D(base, pied + Vector3.UP * h_poteau), Vector3(0.035, h_poteau, 0.035), C_POTEAU, amb, 0.0)
	m.boite_vue(Transform3D(base, tete), Vector3(0.13, 0.36, 0.08), C_BOITIER, amb, 0.0)
	m.panneau(Transform3D(base, tete - Vector3.UP * 0.47 + base.z * 0.04), Vector2(0.09, 0.06), C_PLAQUE, amb, 0.0)
	var couleurs: Array[Color] = [C_ROUGE_ETEINT, C_JAUNE_ETEINT, C_VERT_ETEINT]
	for i in 3:
		var centre_feu := tete + Vector3.UP * (ECART_FEUX * (1.0 - float(i))) + base.z * 0.082
		var allume := i == 2
		var c := C_VERT if allume else couleurs[i]
		m.disque(Transform3D(base, centre_feu), 0.075, 10, c, 0.0 if allume else amb, 2.6 if allume else 0.0)
		# Visière au-dessus du feu.
		m.boite_vue(Transform3D(base, centre_feu + Vector3.UP * 0.09 + base.z * 0.06), Vector3(0.09, 0.008, 0.06),
				C_BOITIER, amb, 0.0)
		if allume:
			ctx.halo(centre_feu + base.z * 0.02, Color(0.2, 1.0, 0.5), 0.32)
	_forme(ctx, tete - Vector3.UP * 0.7 + base.z * 0.05, base, amb)


## Pictogramme rond (voie libre) dans un carré noir, et le mot « VOIE LIBRE » dessous.
## Géométrie dans ctx.formes et texte sous ctx.noeud_formes : tout se masque d'un coup.
static func _forme(ctx: ContexteMorceau, centre: Vector3, base: Basis, amb: float) -> void:
	var f := ctx.formes
	f.panneau(Transform3D(base, centre), Vector2(0.12, 0.12), C_PICTO_FOND, amb, 0.0)
	f.disque(Transform3D(base, centre + base.z * 0.004), 0.085, 14, C_PICTO, 0.0, 0.9)
	f.disque(Transform3D(base, centre + base.z * 0.008), 0.055, 14, C_PICTO_FOND, amb, 0.0)
	Signaletique.texte(ctx.noeud_formes, Transform3D(base, centre - Vector3.UP * 0.2 + base.z * 0.01),
			"VOIE LIBRE", 0.055, Color(0.8, 0.85, 0.8))
