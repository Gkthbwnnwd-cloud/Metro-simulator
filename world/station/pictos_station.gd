class_name PictosStation
extends RefCounted
## Panneaux de direction à pictogrammes (dessins ORIGINAUX, aucun logo officiel) :
## plaque crème bordée d'un filet bleu nuit, flèche dessinée, pastilles rondes de couleur
## avec le numéro de la ligne (police libre Atkinson Hyperlegible), « M » cerclé pour le
## métro, anneau rouge et lettre pour le RER. Lisible des deux côtés.
## Codes de pictos : "M", "1".."14", "RER A", "RER B", "Sortie".
## Flèches : "bas", "haut", "gauche", "droite", "bas_gauche", "bas_droite", "" (aucune).

const C_FOND := Color(0.9, 0.89, 0.82, 0.0) # UNI crème
const C_FILET := Color(0.08, 0.12, 0.32, 0.0) # UNI bleu nuit
const C_BOITIER := Color(0.22, 0.22, 0.23, 0.5) # ACIER gris (caisson du panneau)
const C_ENCRE := Color(0.06, 0.08, 0.2)
## Teintes approchées des lignes (pastilles redessinées, pas de copie de logo).
const COULEURS := {
	"1": Color(0.95, 0.77, 0.1, 0.0), "2": Color(0.15, 0.4, 0.75, 0.0), "4": Color(0.7, 0.3, 0.6, 0.0),
	"5": Color(0.95, 0.55, 0.3, 0.0), "6": Color(0.45, 0.75, 0.55, 0.0), "7": Color(0.95, 0.65, 0.7, 0.0),
	"8": Color(0.78, 0.65, 0.85, 0.0), "9": Color(0.7, 0.75, 0.2, 0.0), "14": Color(0.4, 0.15, 0.55, 0.0),
}
const C_RER := Color(0.85, 0.1, 0.15, 0.0)
const C_SORTIE := Color(0.05, 0.22, 0.26, 0.0)


## Largeur (m) d'un panneau de pictos de hauteur h (rayon des pastilles = h × 0,3).
static func largeur(pictos: Array, fleche: String, h: float) -> float:
	var l := h * 0.35
	if fleche != "":
		l += h * 0.7
	for p in pictos:
		l += h * (1.6 if str(p).begins_with("RER") or str(p) == "Sortie" else 0.72)
	return l


## Panneau suspendu (deux faces) centré sur `centre`, face principale vers `face`, tige
## sombre jusqu'à `y_plafond` (y absolu). Renvoie la taille (largeur, hauteur).
static func panneau(parent: Node3D, m: MaillageMonde, centre: Vector3, face: Vector3, pictos: Array, fleche: String,
		h: float, amb: float, y_plafond: float) -> Vector2:
	var t := Vector2(largeur(pictos, fleche, h), h)
	for f in [1.0, -1.0]:
		var fc: Vector3 = face * float(f)
		var base := Signaletique.base_face(fc)
		_face(parent, m, centre + base.z * 0.03, base, pictos, fleche, h, t, amb)
	var base0 := Signaletique.base_face(face)
	m.boite(Transform3D(base0, centre), Vector3(t.x * 0.5 + 0.02, t.y * 0.5 + 0.02, 0.028), C_BOITIER, amb, 0.0)
	var haut := centre + Vector3.UP * (t.y * 0.5 + 0.02)
	var long := maxf(y_plafond - haut.y, 0.05)
	for dx in [-0.3, 0.3]:
		var p := haut + base0.x * (t.x * float(dx)) + Vector3.UP * (long * 0.5)
		m.boite_vue(Transform3D(base0, p), Vector3(0.012, long * 0.5, 0.012), Signaletique.C_POTEAU, amb, 0.0)
	return t


static func _face(parent: Node3D, m: MaillageMonde, c: Vector3, base: Basis, pictos: Array, fleche: String, h: float,
		t: Vector2, amb: float) -> void:
	m.panneau(Transform3D(base, c), t * 0.5, C_FOND, amb, 0.05)
	m.panneau(Transform3D(base, c + base.y * (t.y * 0.5 - h * 0.05) + base.z * 0.002), Vector2(t.x * 0.5, h * 0.05),
			C_FILET, amb, 0.0)
	var x := -t.x * 0.5 + h * 0.2
	var z := base.z * 0.004
	if fleche != "":
		fleche_dessinee(m, c + base.x * (x + h * 0.3) + z, base, fleche, h * 0.55, amb)
		x += h * 0.7
	for p in pictos:
		var code := str(p)
		var large := code.begins_with("RER") or code == "Sortie"
		var w := h * (1.6 if large else 0.72)
		var pc := c + base.x * (x + w * 0.5) - base.y * (h * 0.04) + z
		_picto(parent, m, pc, base, code, h * 0.3, amb)
		x += w


## Une pastille : disque coloré et numéro ; "M" : cercle sombre et lettre ; RER : anneau
## rouge, « RER » et la lettre ; "Sortie" : cartouche vert sombre et mot.
static func _picto(parent: Node3D, m: MaillageMonde, c: Vector3, base: Basis, code: String, r: float, amb: float) -> void:
	var z := base.z * 0.003
	if code == "M":
		m.disque(Transform3D(base, c), r, 16, C_ENCRE * Color(1, 1, 1, 0), amb, 0.0)
		m.disque(Transform3D(base, c + z), r * 0.84, 16, C_FOND, amb, 0.05)
		Signaletique.texte(parent, Transform3D(base, c + z * 2.0), "M", r * 1.1, C_ENCRE)
	elif code.begins_with("RER"):
		var lettre := code.substr(4) if code.length() > 4 else "A"
		Signaletique.texte(parent, Transform3D(base, c - base.x * (r * 1.05) + z), "RER", r * 0.7, C_ENCRE)
		var cr := c + base.x * (r * 1.15)
		m.disque(Transform3D(base, cr), r, 16, C_RER, amb, 0.05)
		m.disque(Transform3D(base, cr + z), r * 0.78, 16, C_FOND, amb, 0.05)
		Signaletique.texte(parent, Transform3D(base, cr + z * 2.0), lettre, r * 1.1, Color(0.75, 0.08, 0.12))
	elif code == "Sortie":
		m.panneau(Transform3D(base, c), Vector2(r * 2.4, r * 0.9), C_SORTIE, amb, 0.05)
		Signaletique.texte(parent, Transform3D(base, c + z), "Sortie", r * 0.9, Color(1, 1, 1))
	else:
		var cl: Color = COULEURS.get(code, Color(0.6, 0.6, 0.6, 0.0))
		m.disque(Transform3D(base, c), r, 16, cl, amb, 0.05)
		var encre := Color(0.05, 0.05, 0.05) if cl.get_luminance() > 0.45 else Color(1, 1, 1)
		Signaletique.texte(parent, Transform3D(base, c + z), code, r * 1.1, encre)


## Flèche dessinée (deux traits et une pointe triangulaire), longueur l, sens donné.
static func fleche_dessinee(m: MaillageMonde, c: Vector3, base: Basis, sens: String, l: float, amb: float) -> void:
	var d := Vector2(0, -1)
	match sens:
		"haut": d = Vector2(0, 1)
		"gauche": d = Vector2(-1, 0)
		"droite": d = Vector2(1, 0)
		"bas_gauche": d = Vector2(-1, -1).normalized()
		"bas_droite": d = Vector2(1, -1).normalized()
	var dir := (base.x * d.x + base.y * d.y).normalized()
	var perp := base.z.cross(dir).normalized()
	var queue := c - dir * (l * 0.5)
	var col := Color(C_ENCRE.r, C_ENCRE.g, C_ENCRE.b, 0.0)
	var corps := Basis(perp, dir, base.z)
	m.panneau(Transform3D(corps, queue + dir * (l * 0.3)), Vector2(l * 0.08, l * 0.3), col, amb, 0.0)
	var pointe := c + dir * (l * 0.5)
	var i0 := m.sommet(pointe, base.z, col, Vector2.ZERO, amb, 0.0)
	m.sommet(pointe - dir * (l * 0.42) + perp * (l * 0.3), base.z, col, Vector2.ZERO, amb, 0.0)
	m.sommet(pointe - dir * (l * 0.42) - perp * (l * 0.3), base.z, col, Vector2.ZERO, amb, 0.0)
	m.indices.append(i0)
	m.indices.append(i0 + 1)
	m.indices.append(i0 + 2)
