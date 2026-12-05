class_name OutilsAirLibre
extends RefCounted
## Petits outils de géométrie des ouvrages à l'air libre (viaducs, pont, tranchées,
## stations aériennes). Même encodage que MaillageMonde (docs/contrats/rendu.md) ; en plein
## air, UV2.x vaut PlanLigne.AMB_AIR (> 1 : éclairé par le soleil et le ciel, shader commun).
## Lampes « de nuit » : matériau EMISSIF avec UV2.y < 0 (allumées seulement la nuit).

const C_FONTE := Color(0.43, 0.48, 0.46, 0.5) # ACIER peint gris-vert (viaduc Vincent-Auriol)
const C_FONTE_CLAIRE := Color(0.66, 0.69, 0.68, 0.5) # ACIER gris clair (fermes des verrières)
const C_PIERRE := Color(0.9, 0.86, 0.78, 0.125) # MACONNERIE : pierre de taille claire
const C_PIERRE_SOMBRE := Color(0.74, 0.7, 0.63, 0.125)
const C_BALLAST := Color(0.34, 0.35, 0.37, 0.375) # BETON teinté : ballast de granit gris foncé (vidéos du joueur)
const C_BRIQUE := Color(0.74, 0.44, 0.32, 0.125) # MACONNERIE à petite échelle : brique
const C_BRIQUE_JAUNE := Color(0.86, 0.74, 0.52, 0.125) # voûtains du tablier
const C_ASPHALTE := Color(0.36, 0.36, 0.37, 0.375) # BETON sombre
const C_TROTTOIR := Color(0.7, 0.68, 0.64, 0.75) # DALLES
const C_BLANC := Color(0.9, 0.9, 0.88, 0.0) # UNI : garde-corps et colonnes peints en blanc
const C_HERBE := Color(0.3, 0.42, 0.2, 0.0) # UNI
const C_LAMPE := Color(1.0, 0.8, 0.52, 1.0) # EMISSIF chaud (lanternes, réverbères)
const LAMPE_NUIT := -2.2 # UV2.y < 0 : allumée la nuit seulement
const ECHELLE_BRIQUE := 3.5 # la texture de maçonnerie (1,8 m) réduite à l'échelle de la brique


## Hauteur du sol au-dessus du rail pour chaque tranche du balayage.
static func hauteurs_sol(b: Balayage) -> PackedFloat32Array:
	var h := PackedFloat32Array()
	var ligne := b.plan.ligne
	for i in b.pks.size():
		var pk: float = b.pks[i]
		h.append(ligne.sol(pk) - ligne.position_axe(pk).y)
	return h


## Comme hauteurs_sol, mais le relief est lissé sur ±`rayon` m (moyenne glissante, jamais
## plus de 0,15 m sous le sol réel) : haut des murs de tranchée et garde-corps sans vagues
## dues au bruit des altitudes IGN.
static func hauteurs_sol_lisses(b: Balayage, rayon: float = 10.0) -> PackedFloat32Array:
	var h := PackedFloat32Array()
	var ligne := b.plan.ligne
	for i in b.pks.size():
		var pk: float = b.pks[i]
		var somme := 0.0
		var n := 0
		var d := -rayon
		while d <= rayon + 0.001:
			somme += ligne.sol(pk + d)
			n += 1
			d += 2.5
		var y := maxf(somme / float(n), ligne.sol(pk) - 0.15)
		h.append(y - ligne.position_axe(pk).y)
	return h


## Bande entre deux points de profil qui changent à chaque tranche (pa[i] → pb[i]).
## `uv_k` : échelle des coordonnées de texture (ECHELLE_BRIQUE pour la brique).
static func ruban_var(b: Balayage, pa: PackedVector2Array, pb: PackedVector2Array, n2: Vector2, c: Color,
		uv_k: float = 1.0, emi: float = 0.0) -> void:
	var m := b.m
	var base := m.sommets.size()
	for i in b.pks.size():
		var nv := (b.dr[i] * n2.x + Vector3.UP * n2.y).normalized()
		var u := float(b.pks[i] - b.base_u) * uv_k
		m.sommet(b.point(i, pa[i].x, pa[i].y), nv, c, Vector2(u, pa[i].y * uv_k), b.amb[i], emi)
		m.sommet(b.point(i, pb[i].x, pb[i].y), nv, c, Vector2(u, pb[i].y * uv_k), b.amb[i], emi)
	for i in b.pks.size() - 1:
		var j := base + i * 2
		m.quad_idx(j, j + 1, j + 3, j + 2)


## Mur vertical à l'abscisse x, du bas y0[i] au haut y1[i], face tournée vers `sens_n` (±1 en x).
static func mur(b: Balayage, x: float, y0: PackedFloat32Array, y1: PackedFloat32Array, sens_n: float,
		c: Color, uv_k: float = 1.0) -> void:
	var pa := PackedVector2Array()
	var pb := PackedVector2Array()
	for i in b.pks.size():
		pa.append(Vector2(x, y0[i]))
		pb.append(Vector2(x, y1[i]))
	ruban_var(b, pa, pb, Vector2(sens_n, 0.0), c, uv_k)


## Colonne prismatique (`cotes` faces), du point `bas` sur `hauteur` m, rayon r_bas → r_haut.
static func colonne(m: MaillageMonde, bas: Vector3, hauteur: float, r_bas: float, r_haut: float, cotes: int,
		c: Color, amb: float) -> void:
	var base := m.sommets.size()
	for k in cotes + 1:
		var ang := TAU * float(k) / float(cotes)
		var d := Vector3(cos(ang), 0.0, sin(ang))
		var u := float(k) / float(cotes) * TAU * r_bas
		m.sommet(bas + d * r_bas, d, c, Vector2(u, 0.0), amb, 0.0)
		m.sommet(bas + d * r_haut + Vector3.UP * hauteur, d, c, Vector2(u, hauteur), amb, 0.0)
	for k in cotes:
		var j := base + k * 2
		m.quad_idx(j, j + 1, j + 3, j + 2)


## Poutre (boîte) d'un point à un autre ; `demi` = demi-largeur (horizontale) et demi-hauteur.
static func poutre(m: MaillageMonde, p0: Vector3, p1: Vector3, demi: Vector2, c: Color, amb: float) -> void:
	var axe := p1 - p0
	var lg := axe.length()
	if lg < 0.01:
		return
	var z := axe / lg
	var x := Vector3.UP.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	m.boite(Transform3D(Basis(x, y, z), (p0 + p1) * 0.5), Vector3(demi.x, demi.y, lg * 0.5), c, amb, 0.0)


## Lanterne suspendue à une potence : `mur_pt` point d'attache, `dehors` direction horizontale.
static func lanterne(m: MaillageMonde, mur_pt: Vector3, dehors: Vector3, amb: float) -> void:
	var bout := mur_pt + dehors * 0.8
	poutre(m, mur_pt, bout, Vector2(0.03, 0.03), C_FONTE, amb)
	poutre(m, bout, bout - Vector3.UP * 0.35, Vector2(0.02, 0.02), C_FONTE, amb)
	var centre := bout - Vector3.UP * 0.62
	var base := Basis(Vector3.UP.cross(dehors).normalized(), Vector3.UP, dehors)
	m.boite(Transform3D(base, centre + Vector3.UP * 0.27), Vector3(0.2, 0.04, 0.2), C_FONTE, amb, 0.0)
	m.boite(Transform3D(base, centre), Vector3(0.14, 0.22, 0.14), C_LAMPE, amb, LAMPE_NUIT)


## Réverbère sur mât (rues, parapets du pont) : pied au point `pied`, crosse vers `vers`.
static func reverbere(m: MaillageMonde, pied: Vector3, vers: Vector3, hauteur: float, amb: float) -> void:
	colonne(m, pied, hauteur, 0.09, 0.05, 6, C_FONTE, amb)
	var haut := pied + Vector3.UP * hauteur
	poutre(m, haut, haut + vers * 1.05, Vector2(0.03, 0.03), C_FONTE, amb)
	var base := Basis(Vector3.UP.cross(vers).normalized(), Vector3.UP, vers)
	m.boite(Transform3D(base, haut + vers * 1.0 - Vector3.UP * 0.1), Vector3(0.16, 0.12, 0.25), C_LAMPE, amb, LAMPE_NUIT)


## Garde-corps à barreaux le long de la voie (x fixe, du côté `sg`) entre les hauteurs y0 et y1 :
## main courante, lisse basse, poteaux tous les 2 m et barreaux tous les `pas` m.
static func garde_corps(b: Balayage, x: float, y0: float, y1: float, sg: float, c: Color, pas: float = 0.25) -> void:
	b.caisson(x - 0.03, x + 0.03, y1 - 0.06, y1, c)
	b.ruban(Vector2(x, y0), Vector2(x, y0 + 0.08), Vector2(-sg, 0.0), c)
	var demi_h := (y1 - y0) * 0.5
	for pk in b.multiples(pas):
		var tf := b.repere(pk)
		var centre := tf.origin + tf.basis.x * x + Vector3.UP * (y0 + demi_h)
		var epais := Vector2(0.06, demi_h) if fmod(pk, 2.0) < pas * 0.5 else Vector2(0.012, demi_h)
		b.m.panneau(Transform3D(Basis(tf.basis.z, Vector3.UP, -tf.basis.x * sg), centre), epais, c,
				b.plan.ambiance(pk), 0.0)


## Lit de ballast entre -demi et +demi, posé au niveau du sol de voie.
static func ballast(b: Balayage, demi: float) -> void:
	b.ruban(Vector2(-demi, SectionVoie.Y_SOL), Vector2(demi, SectionVoie.Y_SOL), Vector2(0, 1), C_BALLAST)
