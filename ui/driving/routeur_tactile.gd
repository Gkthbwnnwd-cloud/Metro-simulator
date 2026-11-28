class_name RouteurTactile
extends RefCounted
## Distribue les touchers (plusieurs doigts) aux widgets de l'écran de conduite.
## Chaque doigt « appartient » au widget touché en premier, jusqu'à ce qu'il se lève :
## un doigt qui glisse sur un autre bouton ne l'active jamais par erreur.

var widgets: Array[Control] = []
var _doigts: Dictionary = {} # index du doigt → widget


func traiter(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			var w := _widget_sous(t.position)
			if w == null:
				return false
			_doigts[t.index] = w
			w.call("toucher_debut", _local(w, t.position))
			return true
		if _doigts.has(t.index):
			var w2: Control = _doigts[t.index]
			_doigts.erase(t.index)
			if is_instance_valid(w2):
				var dedans := w2.get_global_rect().has_point(t.position)
				w2.call("toucher_fin", _local(w2, t.position), dedans)
			return true
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if _doigts.has(d.index):
			var w3: Control = _doigts[d.index]
			if is_instance_valid(w3):
				w3.call("toucher_glisse", _local(w3, d.position))
			return true
	return false


## Tous les doigts sont levés de force (pause, perte de focus) : chacun reçoit « fin ».
func tout_relacher() -> void:
	for i in _doigts.keys():
		var w: Control = _doigts[i]
		if is_instance_valid(w):
			w.call("toucher_fin", Vector2(-1, -1), false)
	_doigts.clear()


func _widget_sous(pos: Vector2) -> Control:
	for i in range(widgets.size() - 1, -1, -1):
		var w := widgets[i]
		if w.is_visible_in_tree() and w.get_global_rect().has_point(pos):
			return w
	return null


func _local(w: Control, pos: Vector2) -> Vector2:
	return pos - w.get_global_rect().position
