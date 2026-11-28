class_name StyleConduite
extends RefCounted
## Couleurs, tailles et police de l'écran de conduite (voir ACCESSIBILITE.md).

const NOIR := Color(0, 0, 0)
const BLANC := Color(1, 1, 1)
const JAUNE := Color(1.0, 0.824, 0.0) # #FFD200
const ROUGE := Color(0.95, 0.12, 0.1)
const ROUGE_FONCE := Color(0.45, 0.0, 0.0)
const VERT := Color(0.2, 0.95, 0.35)
const GRIS := Color(0.2, 0.2, 0.2)

const BOUTON_MIN := 88.0
const ESPACE := 16.0
const MARGE := 12.0
const CONTOUR := 4.0
const LARGEUR_MANIP := 150.0

const TEXTE_MIN := 22
const TEXTE_BOUTON := 22
const TEXTE_VITESSE := 56
const TEXTE_STATION := 56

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


## Contraste WCAG entre deux couleurs (1 à 21).
static func contraste(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var f := func(x: float) -> float:
		return x / 12.92 if x <= 0.03928 else pow((x + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


## Écrit un texte centré dans un rectangle, en réduisant la taille s'il est trop large.
static func texte_centre(ci: CanvasItem, rect: Rect2, texte: String, taille_px: int, couleur: Color) -> void:
	var p := police()
	var t := taille_px
	while t > 12 and p.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > rect.size.x - 8.0:
		t -= 2
	var dim := p.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t)
	var x := rect.position.x + (rect.size.x - dim.x) * 0.5
	var y := rect.position.y + (rect.size.y + p.get_ascent(t) - p.get_descent(t)) * 0.5
	ci.draw_string(p, Vector2(x, y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, t, couleur)
