extends "res://tests/test_case.gd"
## Bilan de fin de trajet (demande 11) : les rappels à l'ordre du PCC sont dits en clair
## (portes fermées trop tôt, vitesse en courbe ou en station, signal fermé) et les
## incidents gérés pendant le trajet ont leur propre partie.

const Fab := preload("res://tests/fixtures/fabrique.gd")


func _textes(lignes: Array) -> String:
	var t := ""
	for l in lignes:
		t += str(l.get("titre", "")) + "\n"
		for e in l.get("elements", []):
			t += str(e) + "\n"
	return t


func test_rappels_nommes_au_bilan() -> void:
	var s := Fab.session()
	var radio := RadioPcc.new(s)
	s.radio = radio
	radio.rappels.append("portes")
	radio.rappels.append("vitesse")
	radio.rappels.append("depart_signal")
	var note := NoteExploitation.new()
	var t := _textes(note.lignes(s, radio))
	verifier(t.contains("portes fermées trop tôt"), "portes fermées trop tôt au bilan : " + t)
	verifier(t.contains("vitesse excessive (courbe, station ou limite)"), "survitesse au bilan")
	verifier(t.contains("traction au signal fermé"), "signal fermé au bilan")
	verifier(t.contains("3 rappels à l'ordre"), "nombre de rappels")


func test_sans_rappel_pas_de_ligne() -> void:
	var s := Fab.session()
	var radio := RadioPcc.new(s)
	var t := _textes(NoteExploitation.new().lignes(s, radio))
	verifier(not t.contains("Rappels à l'ordre du PCC"), "pas de ligne de rappels sans faute")


func test_incidents_au_bilan() -> void:
	var s := Fab.session()
	var radio := RadioPcc.new(s)
	s.radio = radio
	var p := Perturbations.new(s, radio)
	verifier(p.lignes_bilan().is_empty(), "aucun incident : rien au bilan")
	p.historique.append({"titre": "Malaise voyageur", "resultat": "train resté à quai", "ok": true})
	p.historique.append({"titre": "Signal en panne", "resultat": "signal franchi sans autorisation", "ok": false})
	var l := p.lignes_bilan()
	verifier_egal(l.size(), 1, "une partie Incidents")
	verifier_egal(str(l[0]["titre"]), "Incidents : 1 sur 2 bien gérés", "titre")
	var t := _textes(l)
	verifier(t.contains("Malaise voyageur : train resté à quai.") and t.contains("Signal en panne"), t)
