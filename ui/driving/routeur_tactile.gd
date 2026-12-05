class_name RouteurTactile
extends RefCounted
## Distribue les touchers (plusieurs doigts) aux widgets de l'écran de conduite.
## Chaque doigt « appartient » au widget touché en premier, jusqu'à ce qu'il se lève :
## un doigt qui glisse sur un autre bouton ne l'active jamais par erreur.
## Appui long : un doigt immobile sur son widget pendant 0,5 s appelle appui_long() ;
## si le widget le prend en charge, le lever du doigt n'active plus rien.
## Widgets à plusieurs doigts (zone de regard) : s'ils ont `doigt_debut(index, pos)`,
## `doigt_glisse(index, pos)` et `doigt_fin(index)`, chaque doigt leur est donné avec son index.
## Vue dégagée (degage = vrai) : le premier toucher, n'importe où, émet « reveil » et
## ne déclenche rien d'autre (ce doigt est ignoré jusqu'à ce qu'il se lève).

signal reveil

const DUREE_APPUI_LONG := 0.5

var widgets: Array[Control] = []
var degage := false
## index du doigt → {"w": widget ou null, "duree": float, "teste": bool, "long": bool, "pos": Vector2}
var _doigts: Dictionary = {}


func traiter(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			return _appui(t.index, t.position)
		if _doigts.has(t.index):
			var e: Dictionary = _doigts[t.index]
			_doigts.erase(t.index)
			var v: Variant = e["w"]
			if is_instance_valid(v):
				var w := v as Control
				var long_fait: bool = e["long"]
				var dedans := w.get_global_rect().has_point(t.position) and not long_fait
				if w.has_method("doigt_fin"):
					w.call("doigt_fin", t.index)
				else:
					w.call("toucher_fin", _local(w, t.position), dedans)
			return true
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if _doigts.has(d.index):
			var e2: Dictionary = _doigts[d.index]
			e2["pos"] = d.position
			var v2: Variant = e2["w"]
			if is_instance_valid(v2):
				var w2 := v2 as Control
				if w2.has_method("doigt_glisse"):
					w2.call("doigt_glisse", d.index, _local(w2, d.position))
				else:
					w2.call("toucher_glisse", _local(w2, d.position))
			return true
	return false


func _appui(index: int, pos: Vector2) -> bool:
	if degage:
		degage = false
		_doigts[index] = {"w": null, "duree": 0.0, "teste": true, "long": true, "pos": pos}
		reveil.emit()
		return true
	var w := _widget_sous(pos)
	if w == null:
		return false
	_doigts[index] = {"w": w, "duree": 0.0, "teste": false, "long": false, "pos": pos}
	if w.has_method("doigt_debut"):
		w.call("doigt_debut", index, _local(w, pos))
	else:
		w.call("toucher_debut", _local(w, pos))
	return true


## À appeler à chaque image : détecte les appuis longs.
func avancer(dt: float) -> void:
	for i in _doigts.keys():
		var e: Dictionary = _doigts[i]
		var teste: bool = e["teste"]
		if teste:
			continue
		var duree: float = e["duree"]
		duree += dt
		e["duree"] = duree
		if duree < DUREE_APPUI_LONG:
			continue
		e["teste"] = true
		var v: Variant = e["w"]
		if not is_instance_valid(v):
			continue
		var w := v as Control
		var pos: Vector2 = e["pos"]
		if w.has_method("appui_long") and w.get_global_rect().has_point(pos):
			var pris: bool = w.call("appui_long")
			e["long"] = pris


## Tous les doigts sont levés de force (pause, vue dégagée, erreur) : chacun reçoit « fin ».
func tout_relacher() -> void:
	for i in _doigts.keys():
		var e: Dictionary = _doigts[i]
		var v: Variant = e["w"]
		if is_instance_valid(v):
			var w := v as Control
			if w.has_method("doigt_fin"):
				w.call("doigt_fin", i)
			else:
				w.call("toucher_fin", Vector2(-1, -1), false)
	_doigts.clear()


func doigts_poses() -> int:
	return _doigts.size()


func _widget_sous(pos: Vector2) -> Control:
	for i in range(widgets.size() - 1, -1, -1):
		var w := widgets[i]
		var vu := w.is_visible_in_tree() if w.is_inside_tree() else w.visible # hors de l'arbre : tests
		if vu and w.get_global_rect().has_point(pos):
			return w
	return null


func _local(w: Control, pos: Vector2) -> Vector2:
	return pos - w.get_global_rect().position
