class_name LevierAiguille
extends Node3D
## Boîtier de manœuvre à main d'une aiguille (agent AIGUILLES), recréé par le code (aucune
## image copiée) : poteau, boîtier gris à bande jaune et noire, levier jaune qui bascule
## d'une position à l'autre, voyant d'état, numéro de l'aiguille en grand (« A6 »).
## Posé au bord de la voie, à côté du moteur d'aiguille (world/voie/aiguillages.gd), du
## côté extérieur, sur la piste de service : on l'atteint à pied, courant coupé.
## Matériaux sans éclairage (couleurs vives et contrastées, visibles dans le tunnel noir).
## Voyant : blanc = contrôlée (commande au PCC), orange = commande locale verrouillée,
## rouge = déverrouillée, rouge clignotant (1 Hz, < 3 Hz) = lames en mouvement.

const ECART_VOIE := 1.25 # m entre l'axe de la voie et le boîtier (moteur à 1,55 m)
const RECUL := 2.5 # m après la pointe, vers le cœur (le moteur reste à la pointe)
const ANGLE := 0.7 # rad : levier en position normale (-) ou déviée (+)
const HAUTEUR := 0.85 # m : centre du boîtier au-dessus du sol de voie

var id_aiguille := ""
var pk := 0.0
var x := 0.0 # repère de ligne (GeometriePieton)
var levier := Node3D.new()
var voyant: MeshInstance3D = null # créé par _construire()
var _mat_voyant := StandardMaterial3D.new()
var _etat := ""


static func materiau(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


static func _boite(parent: Node3D, taille: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = taille
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Position (repère de ligne) du boîtier pour un point d'aiguille {voie, pk, pk_coeur, cote}.
static func place(entraxe: float, point: Dictionary) -> Vector2:
	var cote := 1.0 if int(point["voie"]) == 1 else -1.0
	var dir := signf(float(point["pk_coeur"]) - float(point["pk"]))
	return Vector2(float(point["pk"]) + dir * RECUL, cote * (entraxe * 0.5 + ECART_VOIE))


static func creer(ligne: LineData, point: Dictionary, id: String) -> LevierAiguille:
	var n := LevierAiguille.new()
	n.id_aiguille = id
	var p := place(ligne.entraxe, point)
	n.pk = p.x
	n.x = p.y
	n.name = "Levier_%s_%d" % [id, int(point["voie"])]
	var cote := signf(p.y)
	var face := -ligne.droite(p.x) * cote # le boîtier regarde la voie
	var base := Basis(face.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, face.normalized())
	n.transform = Transform3D(base, ligne.position_axe(p.x) + ligne.droite(p.x) * p.y + Vector3.UP * SectionVoie.Y_SOL)
	n._construire()
	return n


func _construire() -> void:
	var gris := materiau(Color(0.42, 0.45, 0.44))
	var jaune := materiau(Color(1.0, 0.82, 0.0))
	var noir := materiau(Color(0.05, 0.05, 0.05))
	_boite(self, Vector3(0.12, HAUTEUR - 0.25, 0.12), Vector3(0, (HAUTEUR - 0.25) * 0.5, -0.05), gris) # poteau
	_boite(self, Vector3(0.5, 0.5, 0.3), Vector3(0, HAUTEUR, -0.05), gris) # boîtier
	# Bande de repérage jaune et noire sur la face (côté voie).
	for i in 5:
		_boite(self, Vector3(0.1, 0.1, 0.02), Vector3(-0.2 + i * 0.1, HAUTEUR - 0.18, 0.105), jaune if i % 2 == 0 else noir)
	# Plaque du numéro : fond noir, chiffres blancs, très gros.
	_boite(self, Vector3(0.44, 0.2, 0.02), Vector3(0, HAUTEUR + 0.1, 0.105), noir)
	var l := Label3D.new()
	l.text = id_aiguille
	l.font_size = 96
	l.pixel_size = 0.0018
	l.outline_size = 12
	l.modulate = Color.WHITE
	l.outline_modulate = Color.BLACK
	l.shaded = false
	l.position = Vector3(0, HAUTEUR + 0.1, 0.12)
	add_child(l)
	# Voyant d'état au sommet.
	_mat_voyant.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	voyant = _boite(self, Vector3(0.12, 0.08, 0.12), Vector3(0, HAUTEUR + 0.3, -0.05), _mat_voyant)
	# Levier : pivot sur le côté du boîtier, bras jaune à poignée noire.
	levier.position = Vector3(0.3, HAUTEUR - 0.05, 0.0)
	add_child(levier)
	_boite(levier, Vector3(0.06, 0.7, 0.06), Vector3(0, 0.35, 0), jaune)
	_boite(levier, Vector3(0.09, 0.14, 0.09), Vector3(0, 0.72, 0), noir)
	regler(0.0, "controlee", 0.0)


## deviation 0 (normale) .. 1 (déviée) ; etat : controlee, locale, deverrouillee, mouvement.
func regler(deviation: float, etat: String, t: float) -> void:
	levier.rotation.x = lerpf(-ANGLE, ANGLE, clampf(deviation, 0.0, 1.0))
	var c := couleur_voyant(etat, t)
	if _mat_voyant.albedo_color != c:
		_mat_voyant.albedo_color = c
	_etat = etat


static func couleur_voyant(etat: String, t: float) -> Color:
	match etat:
		"locale":
			return Color(1.0, 0.55, 0.0)
		"deverrouillee":
			return Color(1.0, 0.1, 0.1)
		"mouvement":
			return Color(1.0, 0.1, 0.1) if fmod(t, 1.0) < 0.5 else Color(0.25, 0.02, 0.02)
	return Color(1.0, 1.0, 1.0)


## État du voyant d'après l'aiguille (Aiguilles).
static func etat_de(a: Dictionary) -> String:
	if Aiguilles.en_mouvement(a):
		return "mouvement"
	if not bool(a.get("verrouillee", true)):
		return "deverrouillee"
	if str(a.get("commande", "pcc")) == "locale":
		return "locale"
	return "controlee"
