class_name Signaletique
extends RefCounted
## Panneaux et textes 3D (Label3D, police Atkinson Hyperlegible).
## Les Label3D ne sont pas éclairés par le shader : ils restent lisibles ; leur encre
## est légèrement atténuée dans le tunnel pour ne pas « briller » de façon irréaliste.

const POLICE := "res://assets/fonts/atkinson-hyperlegible-latin-700-normal.woff2"
const TAILLE_POLICE := 96

const C_PLAQUE := Color(0.07, 0.09, 0.13, 0.0) # UNI : cartouche sombre (bleu nuit)
const C_CADRE := Color(0.78, 0.76, 0.7, 0.0) # UNI : cadre clair
const C_REPERE := Color(0.96, 0.96, 0.93, 1.0) # EMISSIF faible : panneau blanc lumineux
const C_NOIR := Color(0.02, 0.02, 0.02, 0.0)
const C_JAUNE := Color(1.0, 0.82, 0.0, 1.0) # EMISSIF faible
const C_POTEAU := Color(0.2, 0.2, 0.21, 0.5) # ACIER peint

static var _police: Font = null
static var _police_cherchee := false


static func police() -> Font:
	if not _police_cherchee:
		_police_cherchee = true
		if ResourceLoader.exists(POLICE):
			_police = load(POLICE) as Font
	return _police


## Base d'un panneau dont la face lisible regarde `face` (axe +Z du Label3D).
static func base_face(face: Vector3) -> Basis:
	var z := face.normalized()
	var y := (Vector3.UP - z * z.dot(Vector3.UP)).normalized()
	var x := y.cross(z)
	return Basis(x, y, z)


## Largeur approximative d'un texte de hauteur de police h (m).
static func largeur_texte(txt: String, h: float) -> float:
	var plus_longue := 0
	for ligne in txt.split("\n"):
		plus_longue = maxi(plus_longue, ligne.length())
	return float(plus_longue) * h * 0.6


static func texte(parent: Node3D, tf: Transform3D, txt: String, h: float, encre: Color) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	var f := police()
	if f != null:
		l.font = f
	l.font_size = TAILLE_POLICE
	l.pixel_size = h / float(TAILLE_POLICE)
	l.modulate = encre
	l.outline_size = 0
	l.double_sided = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.transform = tf
	parent.add_child(l)
	return l


## Plaque plate (4 sommets) + texte. `taille` = Vector2.ZERO : taille calculée.
## Encre atténuée selon l'ambiance (amb = 0 : tunnel, le texte est lu dans les phares).
static func cartouche(parent: Node3D, m: MaillageMonde, centre: Vector3, face: Vector3, txt: String,
		h: float, fond: Color, encre: Color, amb: float, taille: Vector2 = Vector2.ZERO) -> Label3D:
	var base := base_face(face)
	var t := taille
	if t == Vector2.ZERO:
		t = Vector2(largeur_texte(txt, h) + h * 0.8, h * (0.5 + 1.1 * float(txt.split("\n").size())))
	m.panneau(Transform3D(base, centre), t * 0.5, fond, amb, 0.0)
	var attenue := encre * lerpf(0.7, 1.0, clampf(amb, 0.0, 1.0))
	attenue.a = 1.0
	return texte(parent, Transform3D(base, centre + base.z * 0.012), txt, h, attenue)


## Plaque du nom de station (style original du projet) : cartouche bleu nuit,
## cadre clair en relief, lettres blanches. `face` : vers l'intérieur de la station.
static func plaque_nom(parent: Node3D, m: MaillageMonde, centre: Vector3, face: Vector3, nom: String,
		h: float, amb: float) -> void:
	var base := base_face(face)
	var t := Vector2(largeur_texte(nom, h) + h * 1.4, h * 1.75)
	m.boite_vue(Transform3D(base, centre - base.z * 0.02), Vector3(t.x * 0.5 + 0.05, t.y * 0.5 + 0.05, 0.02),
			C_CADRE, amb, 0.0)
	cartouche(parent, m, centre + base.z * 0.002, face, nom, h, C_PLAQUE, Color(1, 1, 1), amb, t)


## Repère d'arrêt de visée : grand panneau blanc faiblement lumineux, bord noir, barre
## noire verticale et mot « ARRÊT », sur un poteau. Placé DEVANT le point d'arrêt
## (voir SectionStation.reperes) pour rester dans le champ de vision une fois arrêté.
static func repere_arret(parent: Node3D, m: MaillageMonde, pied: Vector3, face: Vector3, amb: float) -> void:
	var base := base_face(Vector3(face.x, 0.0, face.z))
	var centre := pied + Vector3.UP * 2.15
	m.boite_vue(Transform3D(base, pied + Vector3.UP * 0.9), Vector3(0.045, 0.9, 0.045), C_POTEAU, amb, 0.0)
	m.panneau(Transform3D(base, centre - base.z * 0.02), Vector2(0.42, 0.55), C_NOIR, amb, 0.0)
	m.panneau(Transform3D(base, centre), Vector2(0.36, 0.49), C_REPERE, 0.0, 0.75)
	m.panneau(Transform3D(base, centre + base.z * 0.005 + base.y * 0.1), Vector2(0.06, 0.32), C_NOIR, 0.0, 0.0)
	texte(parent, Transform3D(base, centre + base.z * 0.01 - base.y * 0.34), "ARRÊT", 0.13, Color(0, 0, 0))


## Marque au sol du point d'arrêt exact : bande jaune et noire en travers de la bande
## de bord de quai, et petite plaque jaune sur le nez du quai (visible à l'approche).
static func marque_arret(m: MaillageMonde, sur_bande: Vector3, nez: Vector3, vers_voie: Vector3,
		long: Vector3, amb: float) -> void:
	var sol := Basis(vers_voie, long, Vector3.UP)
	m.panneau(Transform3D(sol, sur_bande + Vector3.UP * 0.006), Vector2(0.3, 0.08), C_JAUNE, amb, 0.5)
	m.panneau(Transform3D(sol, sur_bande + Vector3.UP * 0.007 + long * 0.11), Vector2(0.3, 0.03), C_NOIR, amb, 0.0)
	m.panneau(Transform3D(Basis(long, Vector3.UP, vers_voie), nez + vers_voie * 0.01), Vector2(0.12, 0.05),
			C_JAUNE, amb, 0.7)


## Horloge ronde suspendue (dessin original) : couronne sombre, cadran blanc, aiguilles
## noires figées à 10 h 10. `face` : côté du cadran.
static func horloge(m: MaillageMonde, centre: Vector3, face: Vector3, rayon: float, amb: float) -> void:
	var base := base_face(face)
	m.disque(Transform3D(base, centre - base.z * 0.01), rayon * 1.12, 12, C_POTEAU, amb, 0.0)
	m.disque(Transform3D(base, centre), rayon, 12, Color(0.97, 0.97, 0.95, 0.0), amb, 0.0)
	for aiguille in [[deg_to_rad(-55.0), 0.55, 0.035], [deg_to_rad(60.0), 0.85, 0.025]]:
		var ag: Array = aiguille
		var b2 := base.rotated(base.z, float(ag[0]))
		var l: float = rayon * float(ag[1])
		m.panneau(Transform3D(b2, centre + base.z * 0.004 + b2.y * (l * 0.5)), Vector2(rayon * float(ag[2]), l * 0.5),
				C_NOIR, amb, 0.0)


## Panneau suspendu lisible des deux côtés (texte sur la face `face`, dos uni) avec sa
## tige jusqu'à `y_plafond` (repère du monde, y absolu du morceau).
static func suspendu(parent: Node3D, m: MaillageMonde, centre: Vector3, face: Vector3, txt: String, h: float,
		fond: Color, encre: Color, amb: float, y_plafond: float) -> void:
	cartouche(parent, m, centre, face, txt, h, fond, encre, amb)
	var base := base_face(face)
	var t := Vector2(largeur_texte(txt, h) + h * 0.8, h * (0.5 + 1.1 * float(txt.split("\n").size())))
	m.panneau(Transform3D(base_face(-face), centre - base.z * 0.01), t * 0.5, fond, amb, 0.0)
	var haut := centre + Vector3.UP * (t.y * 0.5)
	var long := maxf(y_plafond - haut.y, 0.05)
	m.panneau(Transform3D(base, haut + Vector3.UP * (long * 0.5) - base.z * 0.005), Vector2(0.012, long * 0.5),
			C_POTEAU, amb, 0.0)
