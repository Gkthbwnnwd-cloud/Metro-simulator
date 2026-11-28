class_name PanneauCommandes
extends Control
## Commandes secondaires (phares forts, klaxon, vue dégagée, loupe, fermer), ouvertes par
## le bouton « Menu ». Panneau temporaire : une colonne de petits boutons au-dessus du
## bouton Menu. Aucun fond en dehors des boutons.

signal phares
signal klaxon
signal vue
signal loupe
signal ferme

var bouton_menu: BoutonCompact = null # bouton « Menu » de la rangée (allumé quand ouvert)

var bouton_phares := BoutonCompact.new("Phares forts", "phares")
var bouton_klaxon := BoutonCompact.new("Klaxon", "klaxon")
var bouton_vue := BoutonCompact.new("Vue dégagée", "vue")
var bouton_loupe := BoutonCompact.new("Loupe", "loupe")
var bouton_fermer := BoutonCompact.new("Fermer", "retour")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	bouton_phares.active.connect(func() -> void: phares.emit())
	bouton_klaxon.active.connect(func() -> void: klaxon.emit())
	bouton_vue.active.connect(_sur_vue)
	bouton_loupe.active.connect(_sur_loupe)
	bouton_fermer.active.connect(fermer)
	for b in boutons():
		add_child(b)


func boutons() -> Array[BoutonCompact]:
	return [bouton_phares, bouton_klaxon, bouton_vue, bouton_loupe, bouton_fermer]


## Ouvre ou ferme le panneau (bouton Menu), en l'annonçant.
func basculer() -> void:
	if visible:
		fermer()
		return
	visible = true
	if bouton_menu != null:
		bouton_menu.allumer(true)
	Voix.dire("Menu : phares forts, klaxon, vue dégagée, loupe, fermer.", 1, "menu")


## Ferme le panneau. annoncer = faux : en silence (l'action choisie parle elle-même).
func fermer(annoncer: bool = true) -> void:
	if not visible:
		return
	visible = false
	if bouton_menu != null:
		bouton_menu.allumer(false)
	if annoncer:
		Voix.dire("Menu fermé.", 1, "menu")
		ferme.emit()


func _sur_vue() -> void:
	fermer(false)
	vue.emit()


func _sur_loupe() -> void:
	fermer(false)
	loupe.emit()


## rects : rectangles des boutons (coordonnées de l'écran), du haut vers le bas.
func disposer(rects: Array, taille_mot: int, opacite: float) -> void:
	var liste := boutons()
	if rects.size() < liste.size():
		return
	var r0: Rect2 = rects[0]
	var tout := r0
	for r in rects:
		var rr: Rect2 = r
		tout = tout.merge(rr)
	position = tout.position
	size = tout.size
	for i in liste.size():
		var rb: Rect2 = rects[i]
		var b := liste[i]
		b.position = rb.position - tout.position
		b.size = rb.size
		b.taille_mot = taille_mot
		b.opacite = opacite
		b.queue_redraw()
