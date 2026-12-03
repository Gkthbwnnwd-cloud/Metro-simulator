class_name EcranPieton
extends Control
## Écran à pied (docs/contrats/pieton.md) : vue à hauteur d'homme derrière, plein écran.
## Joystick (grand, contrasté) en bas du côté de la manette (à gauche par défaut), le doigt
## ailleurs fait tourner la vue (glisser), colonne de petits boutons au bord opposé :
## Cabine (« Entrer en cabine » / « Retour cabine »), Courant (« Couper le courant » /
## « Rétablir le courant »), Aide, Répéter, Pause. Bandeau d'aide fin en haut.
## Le centre reste libre (rien n'y est dessiné). Toutes les zones de toucher ≥ 44 pt.
## Clavier (ordinateur) : flèches / ZQSD pour marcher, A / E ou Q / D en tournant.

signal cabine_demandee
signal courant_demande
signal aide_demandee
signal pause_demandee

const SENSIBILITE := 0.006 # rad par pt glissé
const MARGE := 8.0
const ESPACE := 8.0

var routeur := RouteurTactile.new()
var joystick := Joystick.new()
var regard := ZoneRegard.new()
var bandeau := BandeauAide.new()
var panneau := PanneauPieton.new()
var b_cabine := BoutonCompact.new("Retour cabine", "retour")
var b_courant := BoutonCompact.new("Couper le courant", "urgence", false, "Courant")
var b_aide := BoutonCompact.new("Aide", "aide")
var b_repeter := BoutonCompact.new("Répéter", "repeter")
var b_pause := BoutonCompact.new("Pause", "pause")
var _regard_cumule := Vector2.ZERO


## Zone invisible : un doigt qui glisse fait tourner la vue.
class ZoneRegard extends Control:
	var cumul := Vector2.ZERO
	var _dernier := Vector2.ZERO

	func toucher_debut(p: Vector2) -> void:
		_dernier = p

	func toucher_glisse(p: Vector2) -> void:
		cumul += p - _dernier
		_dernier = p

	func toucher_fin(_p: Vector2, _d: bool) -> void:
		pass


## Bandeau d'aide : une ligne en haut, blanc sur noir.
class BandeauAide extends Control:
	var texte := ""
	var opacite := 0.8

	func montrer(t: String) -> void:
		if t != texte:
			texte = t
			queue_redraw()

	func _draw() -> void:
		if texte == "":
			return
		draw_rect(Rect2(Vector2.ZERO, size), StyleConduite.fond(opacite))
		StyleConduite.texte_centre(self, Rect2(Vector2.ZERO, size), texte, StyleConduite.taille(16), StyleConduite.BLANC)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in [regard, bandeau, joystick, b_cabine, b_courant, b_aide, b_repeter, b_pause, panneau]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	b_courant.couleur_contour = StyleConduite.ROUGE
	var liste: Array[Control] = [regard, joystick, b_cabine, b_courant, b_aide, b_repeter, b_pause]
	liste.append_array(panneau.boutons())
	routeur.widgets.assign(liste)
	b_cabine.active.connect(func() -> void: cabine_demandee.emit())
	b_courant.active.connect(func() -> void: courant_demande.emit())
	b_aide.active.connect(func() -> void: aide_demandee.emit())
	b_repeter.active.connect(Voix.repeter)
	b_pause.active.connect(_pause)
	for b: BoutonCompact in [b_cabine, b_courant, b_aide, b_repeter, b_pause]:
		b.explique.connect(_expliquer)
	joystick.explique.connect(_expliquer)
	get_viewport().size_changed.connect(_disposer)
	_disposer()


func boutons() -> Array[BoutonCompact]:
	return [b_cabine, b_courant, b_aide, b_repeter, b_pause]


## Bouton Cabine : mot et état (proche = « Entrer en cabine », fond jaune).
func regler_cabine(mot: String, proche: bool) -> void:
	if b_cabine.libelle != mot:
		b_cabine.libelle = mot
		b_cabine.mot = mot
		StyleConduite.nommer(b_cabine, mot)
		b_cabine.queue_redraw()
	b_cabine.allumer(proche)


## Bouton Courant : "" = caché.
func regler_courant(mot: String) -> void:
	b_courant.visible = mot != ""
	if mot != "" and b_courant.libelle != mot:
		b_courant.libelle = mot
		b_courant.mot = mot
		StyleConduite.nommer(b_courant, mot)
		b_courant.queue_redraw()


## Marche voulue (joystick ou clavier) : x = pas de côté, y = avant.
func marche_voulue() -> Vector2:
	var v := joystick.valeur
	if v == Vector2.ZERO and not panneau.visible:
		v.y = _touche([KEY_UP, KEY_Z, KEY_W]) - _touche([KEY_DOWN, KEY_S])
		v.x = _touche([KEY_D]) - _touche([KEY_Q, KEY_A])
	return Vector2.ZERO if panneau.visible else v


## Rotation de la vue depuis le dernier appel : x = cap (rad, > 0 vers la gauche), y = tangage.
func prendre_regard(dt: float) -> Vector2:
	var d := regard.cumul * SENSIBILITE
	regard.cumul = Vector2.ZERO
	var clavier := _touche([KEY_LEFT]) - _touche([KEY_RIGHT])
	return Vector2(-d.x + clavier * 1.6 * dt, -d.y)


func _touche(touches: Array) -> float:
	for k in touches:
		if Input.is_physical_key_pressed(k):
			return 1.0
	return 0.0


func _pause() -> void:
	routeur.tout_relacher()
	pause_demandee.emit()


func _expliquer(libelle: String) -> void:
	bandeau.montrer(libelle)
	Voix.dire(libelle, 1, "explique")


func _input(ev: InputEvent) -> void:
	if visible and routeur.traiter(ev):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	routeur.avancer(delta)


func _disposer() -> void:
	var t := get_viewport_rect().size
	size = t
	position = Vector2.ZERO
	var k := Reglages.echelle_texte()
	var gauche := not Reglages.gaucher() # joystick du côté de la manette
	var h_bandeau := clampf(t.y * 0.09, 28.0, 40.0)
	bandeau.position = Vector2.ZERO
	bandeau.size = Vector2(t.x, h_bandeau)
	var cote := clampf(minf(t.x, t.y) * 0.42, 120.0, 190.0)
	var xj := MARGE if gauche else t.x - MARGE - cote
	joystick.position = Vector2(xj, t.y - MARGE - cote)
	joystick.size = Vector2(cote, cote)
	var bw := maxf(64.0, roundf(64.0 * k))
	var bh := maxf(48.0, roundf(48.0 * k))
	var xb := t.x - MARGE - bw if gauche else MARGE
	var liste := boutons()
	var y := h_bandeau + ESPACE
	var pas_y := minf(bh + ESPACE, (t.y - y - MARGE) / float(liste.size()))
	for b in liste:
		b.position = Vector2(xb, y)
		b.size = Vector2(bw, maxf(44.0, pas_y - ESPACE))
		b.taille_mot = maxi(12, roundi(6.0 + 6.0 * k))
		b.opacite = Reglages.opacite_panneaux()
		y += pas_y
	bandeau.opacite = Reglages.opacite_panneaux()
	joystick.opacite = Reglages.opacite_panneaux()
	regard.position = Vector2(0.0, h_bandeau)
	regard.size = Vector2(t.x, t.y - h_bandeau)
	panneau.position = Vector2.ZERO
	panneau.size = t
