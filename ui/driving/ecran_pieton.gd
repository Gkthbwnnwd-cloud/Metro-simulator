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
signal asseoir_demande
signal lampe_demandee
signal infos_demandees
signal local_demande
signal vue_demandee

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
## Deuxième colonne, boutons selon le lieu : s'asseoir (près d'un siège), lampe, écrans du
## quai (heure, prochains passages), local du personnel (terminus).
var b_asseoir := BoutonCompact.new("S'asseoir", "ok")
var b_lampe := BoutonCompact.new("Lampe", "phares")
var b_infos := BoutonCompact.new("Écrans du quai", "loupe", false, "Infos")
var b_local := BoutonCompact.new("Local du personnel", "menu", false, "Local")
## Vue à la 3e personne (défaut) ou à la 1re personne (CameraPieton.premiere_personne).
var b_vue := BoutonCompact.new("Vue : 1re ou 3e personne", "camera", false, "Vue")
## Place du joystick : celle du manipulateur de l'écran de conduite (repère de l'écran) ;
## vide : en bas du côté de la manette.
var place_joystick := Rect2()
var _regard_cumule := Vector2.ZERO


## Zone invisible : un doigt qui glisse fait tourner la vue. Chaque doigt est suivi par son
## index (RouteurTactile) : un deuxième doigt posé ne fait pas sauter la vue, et le joystick
## (autre widget) marche en même temps.
class ZoneRegard extends Control:
	var cumul := Vector2.ZERO
	var _derniers: Dictionary = {} # index → dernière position

	func doigt_debut(i: int, p: Vector2) -> void:
		_derniers[i] = p

	func doigt_glisse(i: int, p: Vector2) -> void:
		if _derniers.has(i):
			cumul += p - (_derniers[i] as Vector2)
		_derniers[i] = p

	func doigt_fin(i: int) -> void:
		_derniers.erase(i)

	# Compatibilité (un seul doigt, sans index).
	func toucher_debut(p: Vector2) -> void:
		doigt_debut(-1, p)

	func toucher_glisse(p: Vector2) -> void:
		doigt_glisse(-1, p)

	func toucher_fin(_p: Vector2, _d: bool) -> void:
		doigt_fin(-1)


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
	for c: Control in [regard, bandeau, joystick, b_cabine, b_courant, b_aide, b_repeter, b_pause, b_asseoir, b_lampe, b_infos, b_local, b_vue, panneau]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	b_courant.couleur_contour = StyleConduite.ROUGE
	var liste: Array[Control] = [regard, joystick, b_cabine, b_courant, b_aide, b_repeter, b_pause, b_asseoir, b_lampe, b_infos, b_local, b_vue]
	liste.append_array(panneau.boutons())
	routeur.widgets.assign(liste)
	b_cabine.active.connect(func() -> void: cabine_demandee.emit())
	b_courant.active.connect(func() -> void: courant_demande.emit())
	b_aide.active.connect(func() -> void: aide_demandee.emit())
	b_repeter.active.connect(Voix.repeter)
	b_pause.active.connect(_pause)
	b_asseoir.active.connect(func() -> void: asseoir_demande.emit())
	b_lampe.active.connect(func() -> void: lampe_demandee.emit())
	b_infos.active.connect(func() -> void: infos_demandees.emit())
	b_local.active.connect(func() -> void: local_demande.emit())
	b_vue.active.connect(func() -> void: vue_demandee.emit())
	b_asseoir.visible = false
	b_local.visible = false
	for b: BoutonCompact in [b_cabine, b_courant, b_aide, b_repeter, b_pause, b_asseoir, b_lampe, b_infos, b_local, b_vue]:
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


## Boutons de la deuxième colonne : asseoir ("" = caché, sinon « S'asseoir » / « Se lever »),
## lampe allumée, local du personnel visible.
func regler_contexte(mot_asseoir: String, lampe: bool, local: bool) -> void:
	var change := b_asseoir.visible != (mot_asseoir != "") or b_local.visible != local
	b_asseoir.visible = mot_asseoir != ""
	if mot_asseoir != "" and b_asseoir.libelle != mot_asseoir:
		b_asseoir.libelle = mot_asseoir
		b_asseoir.mot = mot_asseoir
		StyleConduite.nommer(b_asseoir, mot_asseoir)
		b_asseoir.queue_redraw()
	b_lampe.allumer(lampe)
	b_local.visible = local
	if change:
		_disposer()


## Bouton Vue : allumé en vue à la 1re personne.
func regler_vue(premiere: bool) -> void:
	b_vue.allumer(premiere)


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
		if v != Vector2.ZERO and _touche([KEY_SHIFT]) > 0.0:
			v = v.normalized() * ControleurPieton.POUSSEE_COURSE # Maj : courir
	return Vector2.ZERO if panneau.visible else v


## Rotation de la vue depuis le dernier appel : x = cap (rad, > 0 vers la gauche), y = tangage.
## Doigt vers la droite = vue vers la droite, vers le haut = regarder en haut ; appliquée
## tout de suite (aucune inertie), multipliée par le réglage sensibilite_vue.
func prendre_regard(dt: float) -> Vector2:
	var d := regard.cumul * SENSIBILITE * sensibilite()
	regard.cumul = Vector2.ZERO
	var clavier := _touche([KEY_LEFT]) - _touche([KEY_RIGHT])
	return Vector2(-d.x + clavier * 1.6 * dt, -d.y)


static func sensibilite() -> float:
	return clampf(float(Reglages.get_val("sensibilite_vue")), 0.5, 2.0)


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


func disposer() -> void:
	if is_inside_tree():
		_disposer()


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
	if place_joystick.has_area():
		# Même endroit que le manipulateur : centré sur lui, sans sortir de l'écran.
		var c := place_joystick.get_center()
		var p := (c - Vector2(cote, cote) * 0.5).clamp(Vector2(MARGE, h_bandeau + MARGE), t - Vector2(cote, cote) - Vector2(MARGE, MARGE))
		joystick.position = p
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
	# Deuxième colonne (boutons visibles seulement), à côté de la première.
	var xb2 := xb - bw - ESPACE if gauche else xb + bw + ESPACE
	var y2 := h_bandeau + ESPACE
	for b: BoutonCompact in [b_vue, b_asseoir, b_lampe, b_infos, b_local]:
		b.taille_mot = maxi(12, roundi(6.0 + 6.0 * k))
		b.opacite = Reglages.opacite_panneaux()
		b.position = Vector2(xb2, y2)
		b.size = Vector2(bw, maxf(44.0, pas_y - ESPACE))
		if b.visible:
			y2 += pas_y
	bandeau.opacite = Reglages.opacite_panneaux()
	joystick.opacite = Reglages.opacite_panneaux()
	regard.position = Vector2(0.0, h_bandeau)
	regard.size = Vector2(t.x, t.y - h_bandeau)
	panneau.position = Vector2.ZERO
	panneau.size = t
