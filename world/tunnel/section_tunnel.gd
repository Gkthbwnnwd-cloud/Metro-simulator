class_name SectionTunnel
extends RefCounted
## Tunnel maçonné à deux voies de la ligne 1 (ouvrage de 1900) : voûte surbaissée en
## maçonnerie grise sur piédroits verticaux, radier et banquettes en béton, deux voies
## sur pneus, chemins de câbles sur les deux piédroits. PAS de carrelage dans le tunnel.
## Équipements ponctuels (lampes, niches, PK, boîtiers…) : EquipementsTunnel.

const DEMI_LARGEUR := 3.55 # ouverture 7,10 m
const H_PIEDROIT := 2.2
const H_CLE := 5.2 # clé de voûte au-dessus du niveau des pistes
const Y_SOL := -0.30 # = SectionVoie.Y_SOL
const SEGMENTS := 16 # même nombre que la voûte de station (raccord des tympans)
const CENTRE := Vector2(0.0, 2.0)
const LARGEUR_BANQUETTE := 0.5
const Y_BANQUETTE := 0.05

const C_MUR := Color(0.6, 0.58, 0.55, 0.125) # MACONNERIE (gris, la suie vient du shader)
const C_RADIER := Color(0.42, 0.41, 0.4, 0.375) # BETON
const C_BANQUETTE := Color(0.55, 0.54, 0.52, 0.375) # BETON
const C_CHEMIN := Color(0.5, 0.5, 0.52, 0.5) # ACIER galvanisé
const C_CABLES := Color(0.07, 0.07, 0.08, 0.0) # UNI sombre
const C_CONSOLE := Color(0.3, 0.3, 0.32, 0.5) # ACIER
const C_COULURE := Color(0.3, 0.27, 0.22, 0.125) # MACONNERIE assombrie (humidité)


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


## Style de la ligne (StyleStation.tunnel) : ligne 6 = maçonnerie de 1909 plus chaude,
## coulures d'humidité ; même gabarit (le profil reste commun : raccords des tympans).
static func construire(b: Balayage) -> void:
	var style := StyleStation.tunnel(b.plan.ligne.id)
	b.profil(profil(), CENTRE, style.get("c_mur", C_MUR))
	b.ruban(Vector2(-DEMI_LARGEUR, Y_SOL), Vector2(DEMI_LARGEUR, Y_SOL), Vector2(0, 1), style.get("c_radier", C_RADIER))
	if bool(style.get("suintements", false)):
		_suintements(b)
	var xb := DEMI_LARGEUR - LARGEUR_BANQUETTE
	for s in [-1.0, 1.0]:
		var sg: float = s
		# Banquette : dessus et face côté voie.
		b.ruban(Vector2(sg * xb, Y_BANQUETTE), Vector2(sg * DEMI_LARGEUR, Y_BANQUETTE), Vector2(0, 1), C_BANQUETTE)
		b.ruban(Vector2(sg * xb, Y_SOL), Vector2(sg * xb, Y_BANQUETTE), Vector2(-sg, 0), C_BANQUETTE)
		_cables(b, sg)
	SectionVoie.voies(b)
	EquipementsTunnel.construire(b)


## Chemins de câbles (deux étages) chargés de câbles noirs, câbles nus plus bas,
## consoles tous les 5 m. sg = +1 : piédroit droit (x > 0), -1 : gauche.
static func _cables(b: Balayage, sg: float) -> void:
	var xm := DEMI_LARGEUR
	for y in [1.3, 1.7]:
		var yf: float = y
		_caisson_cote(b, sg, xm - 0.3, xm - 0.03, yf, yf + 0.035, C_CHEMIN)
		b.ruban(Vector2(sg * (xm - 0.27), yf + 0.075), Vector2(sg * (xm - 0.05), yf + 0.075), Vector2(0, 1), C_CABLES)
	for y in [0.62, 0.8, 0.9]:
		var yc: float = y
		b.ruban(Vector2(sg * (xm - 0.035), yc - 0.03), Vector2(sg * (xm - 0.035), yc + 0.03), Vector2(-sg, 0), C_CABLES)
	for pk in b.multiples(5.0, 2.5):
		var tf := b.repere(pk)
		var centre := tf.origin + tf.basis.x * (sg * (xm - 0.04)) + Vector3.UP * 1.5
		var vers_voie := -tf.basis.x * sg
		b.m.panneau(Transform3D(Basis(tf.basis.z, Vector3.UP, vers_voie), centre), Vector2(0.025, 0.28),
				C_CONSOLE, b.plan.ambiance(pk), 0.0)


## Caisson côté droit (sg = 1) ou gauche (sg = -1), entre les distances d0 < d1 de l'axe.
static func _caisson_cote(b: Balayage, sg: float, d0: float, d1: float, y0: float, y1: float, c: Color) -> void:
	if sg > 0.0:
		b.caisson(d0, d1, y0, y1, c)
	else:
		b.caisson(-d1, -d0, y0, y1, c)


## Coulures d'humidité sombres sur les piédroits (tous les 17 m, côtés alternés).
static func _suintements(b: Balayage) -> void:
	for pk in b.multiples(17.0, 6.0):
		var k := roundi((pk - 6.0) / 17.0)
		var sg := 1.0 if k % 2 == 0 else -1.0
		var tf := b.repere(pk)
		var vers_voie := -tf.basis.x * sg
		var mur := tf.origin + tf.basis.x * (sg * (DEMI_LARGEUR - 0.012))
		var largeur := 0.25 + 0.2 * float(absi(k) % 3)
		b.m.panneau(Transform3D(Basis(tf.basis.z * sg, Vector3.UP, vers_voie), mur + Vector3.UP * 1.25),
				Vector2(largeur, 1.05), C_COULURE, b.plan.ambiance(pk), 0.0)
