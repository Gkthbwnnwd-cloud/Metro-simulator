extends "res://tests/test_case.gd"
## Tests de la file des messages parlés : une voix à la fois, priorités, remplacement.

var dits: Array[String] = []
var coupures := 0


func _file() -> FileVoix:
	var f := FileVoix.new()
	f.parler.connect(func(_id, t, _i): dits.append(t))
	f.couper.connect(func(): coupures += 1)
	return f


func test_une_seule_voix() -> void:
	var f := _file()
	f.demander("Un", 3, "a")
	f.demander("Deux", 3, "b")
	verifier_egal(dits, ["Un"], "le deuxième attend")
	f.fin(f.en_cours["id"])
	verifier_egal(dits, ["Un", "Deux"], "puis il est dit")


func test_securite_coupe_le_reste() -> void:
	var f := _file()
	f.demander("Annonce", 3, "a")
	f.demander("Freinez", 0, "survitesse")
	verifier_egal(dits.back(), "Freinez", "la sécurité passe tout de suite")


func test_crans_remplaces() -> void:
	var f := _file()
	f.demander("Long message", 1, "x")
	f.demander("Traction 1", 1, "cran")
	f.demander("Traction 2", 1, "cran")
	f.demander("Traction 3", 1, "cran")
	f.fin(f.en_cours["id"])
	verifier_egal(dits, ["Long message", "Traction 3"], "seul le dernier cran est dit")


func test_messages_perimes_abandonnes() -> void:
	var f := _file()
	f.demander("Long message", 1, "x")
	f.demander("50 mètres", 1, "distance")
	f.avancer(5.0)
	verifier_egal(dits, ["Long message"], "« 50 mètres » trop vieux n'est pas dit")


func test_repeter() -> void:
	var f := _file()
	f.demander("Fermez les portes", 1, "conseil")
	f.fin(f.en_cours["id"])
	f.repeter()
	verifier_egal(dits.back(), "Fermez les portes", "Répéter redit le dernier message")
