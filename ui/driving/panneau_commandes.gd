class_name PanneauCommandes
extends Control
## Commandes secondaires (phares forts, klaxon, fermer), ouvertes par le bouton « Menu ».
## Panneau temporaire : une colonne de petits boutons au-dessus du bouton Menu, hors du
## centre de l'écran quand la place le permet. Aucun fond en dehors des boutons.

signal phares
signal klaxon
signal ferme

var bouton_phares := BoutonCompact.new("Phares forts", "phares")
var bouton_klaxon := BoutonCompact.new("Klaxon", "klaxon")
var bouton_fermer := BoutonCompact.new("Fermer", "retour")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	bouton_phares.active.connect(_sur_phares)
	bouton_klaxon.active.connect(_sur_klaxon)
	bouton_fermer.active.connect(fermer)
	for b in boutons():
		add_child(b)


func boutons() -> Array[BoutonCompact]:
	return [bouton_phares, bouton_klaxon, bouton_fermer]


func _sur_phares() -> void:
	phares.emit()


func _sur_klaxon() -> void:
	klaxon.emit()


func fermer() -> void:
	if visible:
		visible = false
		ferme.emit()


## rects : rectangles des 3 boutons (coordonnées de l'écran), du haut vers le bas.
func disposer(rects: Array, taille_mot: int, opacite: float) -> void:
	if rects.size() < 3:
		return
	var r0: Rect2 = rects[0]
	var tout := r0
	for r in rects:
		var rr: Rect2 = r
		tout = tout.merge(rr)
	position = tout.position
	size = tout.size
	var liste := boutons()
	for i in 3:
		var rb: Rect2 = rects[i]
		var b := liste[i]
		b.position = rb.position - tout.position
		b.size = rb.size
		b.taille_mot = taille_mot
		b.opacite = opacite
		b.queue_redraw()
