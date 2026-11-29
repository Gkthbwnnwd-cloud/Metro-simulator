extends "res://tests/test_case.gd"
## Cantons et signaux : découpage, canton occupé = signal rouge, annonces, franchissement.

const Fab := preload("res://tests/fixtures/fabrique.gd")

var messages: Array[String] = []


func _occupant(pk_tete: float, sens: int = 1) -> Dictionary:
	return {"id": "bloque", "sens": sens, "pk_tete": pk_tete, "longueur": 75.0}


func test_decoupage_ligne_de_test() -> void:
	var sig := Signalisation.creer(Fab.ligne())
	# Sorties de station (bout du quai + 14 m) : 559, 1259, 1959 sur la voie 1.
	for pk in [559.0, 1259.0, 1959.0]:
		verifier(sig.signaux.any(func(s): return int(s["sens"]) == 1 and absf(float(s["pk"]) - pk) < 0.01),
			"signal de sortie de station à %d" % int(pk))
	for c in sig.cantons:
		var ext: bool = float(c["entree"]) in [0.0, 3000.0] or float(c["sortie"]) in [0.0, 3000.0]
		if not ext:
			verifier_entre(float(c["longueur"]), 150.0, 300.0, "longueur du canton %s" % c["id"])


func test_decoupage_ligne_6() -> void:
	var l := LineData.charger("res://data/lines/M6.json")
	var sig := Signalisation.creer(l)
	var n_interieurs := 0
	for c in sig.cantons:
		var e := float(c["entree"])
		var s := float(c["sortie"])
		if e <= 0.5 or s <= 0.5 or e >= l.longueur() - 0.5 or s >= l.longueur() - 0.5:
			continue
		n_interieurs += 1
		verifier_entre(float(c["longueur"]), 150.0, 300.0, "canton %s de la ligne 6" % c["id"])
	verifier(n_interieurs >= 36, "2 ou 3 cantons par interstation, deux voies (obtenu %d)" % n_interieurs)


func test_canton_occupe_signal_rouge() -> void:
	var sig := Signalisation.creer(Fab.ligne())
	var changes: Array = []
	sig.aspect_change.connect(func(id, etat): changes.append([id, etat]))
	sig.occuper([_occupant(900.0)]) # occupe le canton 792–1026 de la voie 1
	var p := sig.prochain_signal(1, 600.0)
	verifier_proche(float(p["pk"]), 792.33, 0.5, "signal d'entrée du canton occupé")
	verifier_egal(int(p["etat"]), Signalisation.Etat.ARRET, "canton occupé = rouge")
	verifier_egal(int(sig.prochain_signal(1, 500.0)["etat"]), Signalisation.Etat.AVERTISSEMENT, "signal d'avant = jaune")
	verifier_egal(int(sig.prochain_signal(1, 800.0)["etat"]), Signalisation.Etat.VOIE_LIBRE, "après la rame = vert")
	verifier_egal(int(sig.prochain_signal(-1, 1000.0)["etat"]), Signalisation.Etat.VOIE_LIBRE, "l'autre voie reste libre")
	verifier(changes.size() == 2, "deux feux ont changé (obtenu %d)" % changes.size())
	sig.occuper([])
	verifier_egal(int(sig.prochain_signal(1, 600.0)["etat"]), Signalisation.Etat.VOIE_LIBRE, "canton libéré = vert")


func test_aspects_charte() -> void:
	var sig := Signalisation.creer(Fab.ligne())
	sig.fermer_canton(sig.canton_a(1, 900.0))
	var vus := {}
	for s in sig.liste_affichage():
		for cle in ["id", "pk", "sens", "voie", "etat", "couleur", "forme", "mot"]:
			verifier(s.has(cle), "champ %s pour l'affichage" % cle)
		vus[s["etat"]] = [s["couleur"], s["forme"], s["mot"]]
	verifier_egal(vus.get("arret", []), ["rouge", "carre", "ARRÊT"], "rouge = carré + mot")
	verifier_egal(vus.get("avertissement", []), ["jaune", "triangle", "AVERTISSEMENT"], "jaune = triangle + mot")
	verifier_egal(vus.get("voie_libre", []), ["vert", "rond", "VOIE LIBRE"], "vert = rond + mot")
	verifier(Signalisation.CLIGNOTEMENT_MAX_HZ <= 3.0, "aucun clignotement au-delà de 3 Hz")


## Le joueur fonce vers un signal fermé : freinage d'urgence automatique, il s'arrête
## avant le signal, l'erreur est expliquée et la voix a prévenu.
func test_joueur_ne_peut_pas_franchir() -> void:
	var s := Fab.session()
	s.message.connect(func(t, _p, _c): messages.append(t))
	var sig := Signalisation.creer(s.trajet.ligne)
	var ctrl := ControleSignaux.new(s, sig)
	var bloque := _occupant(1000.0)
	Fab.avancer(s, s.trajet.temps_arret_s + 0.5)
	s.commande_portes()
	Fab.avancer(s, 6.0)
	s.placer_cran(Manipulateur.index_de("T2"))
	var pk_signal := 792.33
	var pk_max := 0.0
	for i in 60 * 90:
		s.avancer(1.0 / 60.0)
		ctrl.verifier()
		sig.occuper([bloque, {"id": "joueur", "sens": 1, "pk_tete": ctrl.pk_tete(), "longueur": 90.0}])
		ctrl.annoncer()
		pk_max = maxf(pk_max, ctrl.pk_tete())
		if s.dyn.urgence and s.dyn.est_arrete():
			break
	verifier(s.dyn.urgence or not s.erreur_en_cours.is_empty(), "freinage d'urgence automatique")
	verifier(pk_max < pk_signal, "arrêt avant le signal fermé (tête au pk %.1f)" % pk_max)
	verifier(messages.any(func(m): return m.begins_with("Signal fermé à")), "annonce « Signal fermé à … mètres »")
	s.avancer(1.0 / 60.0)
	verifier_egal(s.erreur_en_cours.get("code", ""), "signal_ferme", "erreur expliquée à l'arrêt")


func test_annonce_voie_libre_apres_fermeture() -> void:
	var s := Fab.session()
	s.message.connect(func(t, _p, _c): messages.append(t))
	var sig := Signalisation.creer(s.trajet.ligne)
	var ctrl := ControleSignaux.new(s, sig)
	sig.occuper([_occupant(600.0)]) # canton de sortie d'Alpha (559–792) occupé
	ctrl.avancer(0.0)
	verifier(messages.any(func(m): return m.begins_with("Signal fermé à")), "signal de sortie fermé annoncé")
	verifier(s.arret_impose_r < INF, "point d'arrêt donné au limiteur du mode simple")
	sig.occuper([])
	ctrl.avancer(0.0)
	verifier(messages.any(func(m): return m.begins_with("Signal voie libre")), "« Signal voie libre » quand il s'ouvre")
	verifier(s.arret_impose_r == INF, "plus de point d'arrêt")
