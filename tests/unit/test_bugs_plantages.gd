extends "res://tests/test_case.gd"
## Bugs trouvés par l'agent BUGS (décembre 2026) : un test par cause.

var ligne: LineData
var trajets: Dictionary
var spec: TrainSpec


func _init() -> void:
	ligne = LineData.charger("res://data/lines/M6.json")
	trajets = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	spec = TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json")


func _session(id: String) -> SessionConduite:
	var t := Trajet.creer(id, trajets[id], ligne, spec.longueur_m)
	var s := SessionConduite.new(t, spec)
	s.demarrer()
	return s


## Interruption (terminus partiel) : le trajet est tronqué, mais les horaires de l'exploitation
## gardent l'ancienne longueur. À la fermeture des portes au terminus partiel, l'indice d'arrêt
## dépassait la liste : « Out of bounds get index » à CHAQUE pas pendant tout le demi-tour.
func test_exploitation_trajet_tronque_sans_erreur() -> void:
	var s := _session("nation_denfert_rochereau")
	var radio := RadioPcc.new(s)
	s.radio = radio
	var e := Exploitation.new(s, radio)
	e.avancer(0.1) # horaires calculés pour 14 arrêts
	verifier_egal(e.horaires.size(), 14, "horaires du trajet entier")
	s.trajet.arrets.resize(11) # terminus partiel à Corvisart (Perturbations.interrompre_a)
	s.arrets.indice = 11 # portes fermées au terminus partiel : arrêt suivant inexistant
	s.ecart_horaire_s = 0.0
	var j: Object = load("res://tests/journal_erreurs.gd").installer()
	e._mettre_a_jour_ecart() # ne doit plus lire trajet.arrets[11]
	e._sur_ouverture(11)
	j.call("retirer")
	verifier((j.get("erreurs") as Array).is_empty(), "aucune lecture hors du trajet tronqué : %s" % str(j.get("erreurs")))


## Une seule voix : un message suivant (même sans interrompre) coupe toujours la synthèse de
## la page qui pourrait encore parler ; le chien de garde attend le délai de secours de la page.
func test_chien_de_garde_attend_la_fin_de_la_synthese() -> void:
	var f := FileVoix.new()
	var dits: Array = []
	f.parler.connect(func(_id, t, _i): dits.append(t))
	var long := "Train 6 12, ici le PCC. Information pour Saint-Jacques : une personne malvoyante attend sur le quai."
	f.demander(long, 2, "radio")
	f.demander("Prochaine station : Picpus.", 3, "annonce")
	# L'ancien chien de garde (0,6 s + 13 caractères/s + 2 s ≈ 10 s) laissait partir le message
	# suivant alors que la synthèse de l'iPhone (plus lente) parlait encore : deux voix.
	f.avancer(10.5)
	verifier_egal(dits.size(), 1, "la synthèse n'est pas coupée avant son délai de secours")
	f.avancer(5.0)
	verifier_egal(dits.size(), 2, "puis le message suivant passe")


func test_chien_de_garde_clip_duree_reelle() -> void:
	var m := {"texte": "Bercy", "clips": ["st_bercy"], "duree": 1.2}
	verifier_proche(FileVoix.duree_maximale(m), 2.2, 0.01, "clip : durée réelle + 1 s")
	var lent := FileVoix.duree_maximale({"texte": "x".repeat(100)}, 0.5)
	verifier(lent > FileVoix.duree_maximale({"texte": "x".repeat(100)}, 1.0), "débit lent : plus long")


## Aucun texte dit deux fois : même texte en cours, en attente ou dit il y a moins de 8 s.
func test_aucun_texte_dit_deux_fois() -> void:
	var f := FileVoix.new()
	var dits: Array = []
	f.parler.connect(func(_id, t, _i): dits.append(t))
	f.demander("Fermeture des portes.", 1, "portes")
	f.demander("Fermeture des portes.", 1, "terminus")
	f.demander("Autre chose.", 1, "x")
	f.demander("Autre chose.", 1, "y")
	f.fin(f.en_cours["id"])
	f.fin(f.en_cours["id"])
	verifier_egal(dits, ["Fermeture des portes.", "Autre chose."], "chaque texte une seule fois")
	f.avancer(3.0)
	f.demander("Fermeture des portes.", 1, "portes")
	verifier_egal(dits.size(), 2, "redit 3 s après : ignoré")
	f.avancer(6.0)
	f.demander("Fermeture des portes.", 1, "portes")
	verifier_egal(dits.size(), 3, "redit plus tard : dit")
	f.fin(f.en_cours["id"])
	f.repeter()
	verifier_egal(dits.size(), 4, "« Répéter » redit toujours")
	f.fin(f.en_cours["id"])
	f.demander("Traction 1", 1, "cran")
	f.fin(f.en_cours["id"])
	f.demander("Traction 1", 1, "cran")
	verifier_egal(dits.size(), 6, "les crans sont toujours dits")


## Plantage pendant la conduite (iPhone : page rechargée = retour au menu) : chaque clip de
## voix joué en mode « échantillon » restait décodé en PCM dans le navigateur (Godot 4.7,
## godotengine/godot#106098). La voix joue en flux, et 6 clips au plus restent chargés.
func test_voix_en_flux_et_clips_limites() -> void:
	var v: Node = (load("res://accessibility/guide_vocal.gd") as GDScript).new()
	v.call("_preparer_lecteur")
	var lecteur: AudioStreamPlayer = v.get("_lecteur")
	verifier_egal(lecteur.playback_type, AudioServer.PLAYBACK_TYPE_STREAM, "voix lue en flux")
	var cat := CatalogueVoix.new()
	var n := 0
	for id in cat.messages.keys():
		if v.call("_flux_de", id) != null:
			n += 1
		if n >= 40:
			break
	verifier(n >= 20, "des clips existent (%d)" % n)
	verifier(int(v.call("clips_en_memoire")) <= 6, "au plus 6 clips en mémoire (%d)" % int(v.call("clips_en_memoire")))
	v.free()


## Une seule voix : le message suivant coupe toujours le clip (même s'il n'interrompt pas), et
## un clip qui suit une phrase de synthèse coupe la synthèse.
func test_une_seule_voix_clip_et_synthese() -> void:
	var v: Node = (load("res://accessibility/guide_vocal.gd") as GDScript).new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	v.set("_sans_son", false)
	var file: FileVoix = v.get("file")
	if v.get("_lecteur") == null: # _ready pas encore appelé (lanceur de tests)
		v.call("_preparer_lecteur")
	if not file.parler.is_connected(Callable(v, "_parler")):
		file.parler.connect(Callable(v, "_parler"))
		file.couper.connect(Callable(v, "_couper"))
	var cat: CatalogueVoix = v.get("catalogue")
	var ids: Array = []
	for id in cat.messages.keys():
		if ResourceLoader.exists(cat.chemin_clip(id)):
			ids.append(id)
		if ids.size() >= 2:
			break
	verifier_egal(ids.size(), 2, "des clips existent")
	var id_clip: String = ids[0]
	v.call("dire_id", id_clip, 3)
	verifier(int(v.get("_id_clip")) >= 0, "le clip joue")
	file.demander("Phrase sans clip numéro un, assez longue.", 3, "x")
	file.avancer(FileVoix.duree_maximale(file.en_cours) + 0.1) # chien de garde : message suivant
	verifier_egal(int(v.get("_id_clip")), -1, "le clip est coupé avant la synthèse")
	verifier(not bool(v.call("clip_en_cours")), "plus de clip")
	verifier(int(v.get("_id_synthese")) >= 0, "la synthèse parle")
	v.call("dire_id", ids[1], 0) # sécurité : interrompt
	verifier_egal(int(v.get("_id_synthese")), -1, "la synthèse est coupée avant le clip")
	v.free()


## Rampe de 39 ‰ (Bercy → Quai de la Gare, vers le viaduc) : au cran T1, la rame ne peut pas
## démarrer et restait immobile sans un mot (« blocage » vu de nuit à l'essai fumée). Le jeu dit
## maintenant de prendre un cran plus fort, une seule fois ; au cran T4, elle repart.
func test_rampe_cran_trop_faible_annonce() -> void:
	var s := _session("nation_denfert_rochereau")
	s.portes.etat = Portes.Etat.FERMEES
	s.dyn.position = 2980.16
	s.dyn.vitesse = 0.0
	var dits: Array[String] = []
	s.message.connect(func(t, _p, cle): if cle == "rampe": dits.append(t))
	s.placer_cran(CommandesExternes.index_pour(1))
	var r0 := s.dyn.position
	for i in 6 * 60:
		s.avancer(1.0 / 60.0)
	verifier_proche(s.dyn.position, r0, 0.01, "T1 ne fait pas partir la rame dans la rampe")
	verifier_egal(dits.size(), 1, "conseil de cran plus fort dit une fois")
	s.placer_cran(CommandesExternes.index_pour(4))
	for i in 5 * 60:
		s.avancer(1.0 / 60.0)
	verifier(s.dyn.position - r0 > 5.0, "au cran T4 la rame repart")
	verifier_egal(dits.size(), 1, "plus rien une fois partie")
