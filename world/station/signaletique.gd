class_name Signaletique
extends RefCounted
## Panneaux et textes 3D (Label3D, police Atkinson Hyperlegible si présente).
## Les Label3D ne sont pas éclairés : ils restent toujours lisibles.

const POLICE := "res://assets/fonts/atkinson-hyperlegible-latin-700-normal.woff2"
const TAILLE_POLICE := 96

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


## Cartouche (boîte de fond) + texte. `taille` = Vector2.ZERO : taille calculée.
## `souligne` : filet jaune lumineux sous le texte (signature graphique du projet).
static func cartouche(m: MaillageMonde, parent: Node3D, centre: Vector3, face: Vector3, txt: String,
		h: float, fond: Color, encre: Color, amb: float, emi: float,
		souligne: bool = false, taille: Vector2 = Vector2.ZERO) -> void:
	var base := base_face(face)
	var lignes := txt.split("\n").size()
	var t := taille
	if t == Vector2.ZERO:
		t = Vector2(largeur_texte(txt, h) + h * 0.8, h * (0.5 + 1.1 * float(lignes)))
	m.boite(Transform3D(base, centre), Vector3(t.x * 0.5, t.y * 0.5, 0.03), fond, amb, emi)
	if souligne:
		var bas := centre - base.y * (t.y * 0.5 - h * 0.12) + base.z * 0.01
		m.boite(Transform3D(base, bas), Vector3(t.x * 0.5 - h * 0.15, h * 0.04, 0.03),
				Color(1.0, 0.82, 0.0, 0.0), 0.0, 1.1)
	texte(parent, Transform3D(base, centre + base.z * 0.045), txt, h, encre)


## Repère d'arrêt : grand carré jaune lumineux « STOP » sur un poteau, face au train qui arrive.
static func repere_arret(m: MaillageMonde, parent: Node3D, pied: Vector3, face: Vector3, amb: float) -> void:
	var base := base_face(Vector3(face.x, 0.0, face.z))
	var hauteur_centre := 1.45
	m.boite(Transform3D(base, pied + Vector3.UP * 0.5), Vector3(0.05, 0.5, 0.05), Color(0.1, 0.1, 0.1, 0.0), amb, 0.0)
	var centre := pied + Vector3.UP * hauteur_centre
	# Contour noir puis carré jaune émissif (reste sous le seuil du halo : texte net).
	m.boite(Transform3D(base, centre - base.z * 0.02), Vector3(0.56, 0.56, 0.02), Color(0.02, 0.02, 0.02, 0.0), amb, 0.0)
	m.boite(Transform3D(base, centre), Vector3(0.5, 0.5, 0.03), Color(1.0, 0.82, 0.0, 0.0), 0.0, 0.9)
	texte(parent, Transform3D(base, centre + base.z * 0.045), "STOP", 0.36, Color(0, 0, 0))
