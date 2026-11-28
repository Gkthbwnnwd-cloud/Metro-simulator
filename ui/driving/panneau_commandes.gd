class_name PanneauCommandes
extends Control
## Commandes secondaires (phares, klaxon), ouvertes par le bouton « Commandes ».
## S'affiche par-dessus la vue ; la rangée de boutons du bas reste toujours visible.

signal phares
signal klaxon

var bouton_phares: GrosBouton
var bouton_klaxon: GrosBouton
var bouton_fermer: GrosBouton


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	bouton_phares = GrosBouton.new("Phares forts", "phares")
	bouton_klaxon = GrosBouton.new("Klaxon", "klaxon")
	bouton_fermer = GrosBouton.new("Fermer", "retour")
	bouton_phares.active.connect(func(): phares.emit())
	bouton_klaxon.active.connect(func(): klaxon.emit())
	bouton_fermer.active.connect(func(): visible = false)
	for b in [bouton_phares, bouton_klaxon, bouton_fermer]:
		add_child(b)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		var n := 3
		var esp := StyleConduite.ESPACE
		var l := (size.x - esp * (n + 1)) / n
		var h := minf(size.y - 2 * esp, 140.0)
		var i := 0
		for b in [bouton_phares, bouton_klaxon, bouton_fermer]:
			b.position = Vector2(esp + i * (l + esp), (size.y - h) * 0.5)
			b.size = Vector2(l, h)
			i += 1


func toucher_debut(_p: Vector2) -> void:
	pass


func toucher_glisse(_p: Vector2) -> void:
	pass


func toucher_fin(_p: Vector2, _d: bool) -> void:
	pass


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.92))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2), StyleConduite.BLANC, false, 4)
