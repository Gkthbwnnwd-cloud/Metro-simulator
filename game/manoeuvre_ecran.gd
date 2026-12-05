class_name ManoeuvreEcran
extends Control
## Gros bouton jaune « Manœuvrer l'aiguille » de l'écran à pied (agent AIGUILLES), montré
## seulement quand le conducteur est devant le levier d'une aiguille (game/branchement_terminus.gd).
## Posé en bas, au milieu, entre le joystick (à gauche) et les colonnes de boutons de
## l'écran à pied (à droite) : rien ne se chevauche. Couleur jaune + forme rectangle + icône
## aiguille + mot de l'étape (« Retirer le verrou »…) + son « bouton » ; l'appui long dit
## l'étiquette complète. Calque au-dessus de l'écran à pied : le toucher lui revient d'abord.

signal appuye

const MARGE := 8.0

var routeur := RouteurTactile.new()
var bouton := BoutonCompact.new("Manœuvrer l'aiguille", "aiguille", false, "Manœuvrer l'aiguille")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c: Array = StyleConduite.COULEURS_GROS["jaune"]
	bouton.forme = "rect"
	bouton.couleur_fond = c[0]
	bouton.couleur_contour = c[1]
	bouton.couleur_texte = c[2]
	add_child(bouton)
	routeur.widgets.assign([bouton] as Array[Control])
	bouton.active.connect(func() -> void: appuye.emit())
	bouton.explique.connect(func(l: String) -> void: Voix.dire(l, 1, "explique"))
	get_viewport().size_changed.connect(disposer)
	visible = false
	disposer()


## Rectangle du bouton pour un écran de taille t (testé : hors du joystick et des colonnes).
static func rect_bouton(t: Vector2, k: float) -> Rect2:
	var w := clampf(roundf(200.0 * k), 160.0, t.x * 0.34)
	var h := maxf(64.0, roundf(60.0 * k))
	return Rect2(t.x * 0.5 - w * 0.5, t.y - MARGE - h, w, h)


func disposer() -> void:
	if not is_inside_tree():
		return
	var t := get_viewport_rect().size
	size = t
	position = Vector2.ZERO
	var k := Reglages.echelle_texte()
	var r := rect_bouton(t, k)
	bouton.position = r.position
	bouton.size = r.size
	bouton.taille_mot = maxi(14, roundi(8.0 + 6.0 * k))


func montrer(oui: bool, mot: String = "", libelle: String = "") -> void:
	if oui and (mot != bouton.mot or libelle != bouton.libelle):
		bouton.mot = mot
		bouton.libelle = libelle
		StyleConduite.nommer(bouton, libelle)
		bouton.queue_redraw()
	if visible != oui:
		visible = oui
		if not oui:
			routeur.tout_relacher()


func _input(ev: InputEvent) -> void:
	if visible and routeur.traiter(ev):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	routeur.avancer(delta)
