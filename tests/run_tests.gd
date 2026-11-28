extends SceneTree
## Lanceur de tests sans dépendance.
## Usage : godot --headless -s tests/run_tests.gd
## Parcourt tests/unit et tests/integration, exécute chaque méthode « test_* »
## et quitte avec le code 1 si au moins un test échoue.

const DOSSIERS: Array[String] = ["res://tests/unit", "res://tests/integration"]


func _initialize() -> void:
	var total := 0
	var rates: Array[String] = []
	for dossier in DOSSIERS:
		for fichier in _lister_tests(dossier):
			var resultat := _executer_fichier(dossier + "/" + fichier)
			total += resultat[0]
			rates.append_array(resultat[1])
	print("")
	print("==== %d tests, %d échecs ====" % [total, rates.size()])
	for r in rates:
		printerr("ÉCHEC : " + r)
	quit(1 if rates.size() > 0 else 0)


func _lister_tests(dossier: String) -> Array[String]:
	var liste: Array[String] = []
	var dir := DirAccess.open(dossier)
	if dir == null:
		return liste
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			liste.append(f)
	liste.sort()
	return liste


func _executer_fichier(chemin: String) -> Array:
	var script: GDScript = load(chemin)
	var rates: Array[String] = []
	var compte := 0
	if script == null:
		rates.append("%s : impossible de charger le script" % chemin)
		return [1, rates]
	for m in script.get_script_method_list():
		var nom: String = m["name"]
		if not nom.begins_with("test_"):
			continue
		compte += 1
		var cas: Object = script.new()
		cas.call(nom)
		for e in cas.echecs:
			rates.append("%s::%s : %s" % [chemin.get_file(), nom, e])
		print(("  ok   " if cas.echecs.is_empty() else "  RATÉ ") + chemin.get_file() + "::" + nom)
	return [compte, rates]
