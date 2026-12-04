class_name StyleConduite
extends RefCounted
## Couleurs, tailles et police de l'écran de conduite (voir ACCESSIBILITE.md).
## Les dimensions des panneaux viennent de DispositionConduite.

const NOIR := Color(0, 0, 0)
const BLANC := Color(1, 1, 1)
const JAUNE := Color(1.0, 0.824, 0.0) # #FFD200
const ROUGE := Color(0.95, 0.12, 0.1)
const ROUGE_FONCE := Color(0.45, 0.0, 0.0)
const VERT := Color(0.2, 0.95, 0.35)
const VERT_FONCE := Color(0.0, 0.36, 0.12) # fond du bouton des portes
const GRIS := Color(0.2, 0.2, 0.2)
const ROUGE_CLAIR := Color(1.0, 0.3, 0.25) # contour des gros boutons rouges (visible sur le rouge foncé)
const BLEU := Color(0.35, 0.7, 1.0) # contour du bouton Radio
const BLEU_FONCE := Color(0.0, 0.17, 0.5) # fond du bouton Radio
## Couleurs des gros boutons (DispositionConduite.GROS) : [fond, contour, texte].
const COULEURS_GROS := {
	"bleu": [BLEU_FONCE, BLEU, BLANC],
	"vert": [VERT_FONCE, VERT, BLANC],
	"jaune": [JAUNE, NOIR, NOIR],
	"rouge": [ROUGE_FONCE, ROUGE_CLAIR, BLANC],
}

const CONTOUR := 4.0 # gros boutons des fenêtres d'erreur
const CONTOUR_FIN := 2.0 # petits boutons de conduite
const CONTOUR_GROS := 3.0 # gros boutons de couleur
const CONTOUR_TEXTE := 3 # liseré noir autour du texte posé sur un fond transparent
const TEXTE_MIN := 12
const VITESSE_MIN := 20
const TEXTE_BOUTON := 22 # gros boutons des fenêtres d'erreur

const POLICES := [
	"res://assets/fonts/atkinson-hyperlegible-latin-700-normal.woff2",
	"res://assets/fonts/AtkinsonHyperlegible-Bold.woff2",
]

static var _police: Font = null


static func police() -> Font:
	if _police != null:
		return _police
	for chemin in POLICES:
		if ResourceLoader.exists(chemin):
			_police = load(chemin)
			return _police
	_police = ThemeDB.fallback_font
	return _police


static func taille(base: int) -> int:
	var r := _reglages()
	return base if r == null else int(round(base * float(r.call("echelle_texte"))))


static func _reglages() -> Node:
	var arbre := Engine.get_main_loop() as SceneTree
	if arbre != null and arbre.root.has_node("Reglages"):
		return arbre.root.get_node("Reglages")
	return null


## Fond noir semi-transparent des panneaux (réglage « Transparence des panneaux »).
static func fond(opacite: float) -> Color:
	return Color(0, 0, 0, clampf(opacite, 0.0, 1.0))


## Étiquette exposée à l'accessibilité si la version de Godot le permet
## (propriété accessibility_name des Control, Godot 4.5 et plus). Sans effet sinon.
static func nommer(c: Control, nom: String) -> void:
	if "accessibility_name" in c:
		c.set("accessibility_name", nom)


## Contraste WCAG entre deux couleurs (1 à 21).
static func contraste(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _canal(x: float) -> float:
	if x <= 0.03928:
		return x / 12.92
	return pow((x + 0.055) / 1.055, 2.4)


static func _luminance(c: Color) -> float:
	return 0.2126 * _canal(c.r) + 0.7152 * _canal(c.g) + 0.0722 * _canal(c.b)


static func largeur(texte: String, taille_px: int) -> float:
	return police().get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_px).x


## Raccourcit un texte (avec « … ») pour qu'il tienne dans une largeur, au plus petit corps.
static func ajuster(texte: String, largeur_max: float, taille_px: int) -> String:
	if largeur(texte, taille_px) <= largeur_max:
		return texte
	var t := texte
	while t.length() > 1 and largeur(t + "…", taille_px) > largeur_max:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"


## Écrit un texte centré dans un rectangle, en réduisant la taille s'il est trop large
## (jamais sous 12 pt). contour > 0 : liseré noir, pour rester lisible sur la vue 3D.
static func texte_centre(ci: CanvasItem, rect: Rect2, texte: String, taille_px: int, couleur: Color, contour: int = 0) -> void:
	var p := police()
	var t := taille_px
	while t > TEXTE_MIN and p.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > rect.size.x - 6.0:
		t -= 1
	var dim := p.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t)
	var x := rect.position.x + (rect.size.x - dim.x) * 0.5
	var y := rect.position.y + (rect.size.y + p.get_ascent(t) - p.get_descent(t)) * 0.5
	if contour > 0:
		ci.draw_string_outline(p, Vector2(x, y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t, contour, NOIR)
	ci.draw_string(p, Vector2(x, y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t, couleur)
