class_name EcranConduite
extends Control
## Écran de conduite : vue de la cabine en haut, gros boutons en bas,
## manipulateur à droite (à gauche pour les gauchers). Les boutons ne bougent jamais
## pendant la conduite ; la disposition ne change qu'à la rotation de l'écran.

signal pause_demandee
signal zone_vue_changee(rect: Rect2)

var session: SessionConduite
var routeur := RouteurTactile.new()
var manip := ManipulateurTactile.new()
var b_avancer := GrosBouton.new("Avancer", "avancer", true)
var b_freiner := GrosBouton.new("Freiner", "freiner", true)
var b_portes := GrosBouton.new("Portes", "portes")
var b_urgence := GrosBouton.new("Urgence", "urgence")
var b_aide := GrosBouton.new("Aide", "aide")
var b_repeter := GrosBouton.new("Répéter", "repeter")
var b_commandes := GrosBouton.new("Commandes", "commandes")
var b_pause := GrosBouton.new("Pause", "pause")
var infos := PanneauInfos.new()
var bandeaux := Bandeaux.new()
var commandes := PanneauCommandes.new()
var dialogue := DialogueErreur.new()
var zone_vue := Rect2()
var phares_forts := false


func _ready() -> void:
	position = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_urgence.couleur_contour = StyleConduite.ROUGE
	for n in [infos, bandeaux, manip, b_avancer, b_freiner, b_portes, b_urgence, b_aide, b_repeter, b_commandes, b_pause, commandes, dialogue]:
		add_child(n)
	routeur.widgets.assign([manip, b_avancer, b_freiner, b_portes, b_urgence, b_aide, b_repeter, b_commandes, b_pause,
		commandes, commandes.bouton_phares, commandes.bouton_klaxon, commandes.bouton_fermer,
		dialogue, dialogue.bouton_ok, dialogue.bouton_replacer])
	_brancher_boutons()
	get_viewport().size_changed.connect(_disposer)
	Reglages.change.connect(func(_v: Dictionary) -> void: _disposer())
	Voix.sous_titre.connect(bandeaux.sous_titre)
	_disposer()


func brancher(s: SessionConduite) -> void:
	session = s
	s.erreur.connect(func(e: Dictionary) -> void:
		routeur.tout_relacher()
		dialogue.montrer(e))
	s.station_approche.connect(func(a: Dictionary) -> void:
		bandeaux.montrer_station(a["nom"], a["cote"], a["station"].get("correspondances", [])))
	if not s.erreur_en_cours.is_empty():
		dialogue.montrer(s.erreur_en_cours)


func _brancher_boutons() -> void:
	manip.cran_demande.connect(_sur_cran)
	manip.relache.connect(_sur_relache)
	b_avancer.maintenu.connect(func(on: bool) -> void: _simple(on, 1))
	b_freiner.maintenu.connect(func(on: bool) -> void: _simple(on, 5))
	b_portes.active.connect(_portes)
	b_urgence.active.connect(_urgence)
	b_aide.active.connect(_aide)
	b_repeter.active.connect(Voix.repeter)
	b_commandes.active.connect(func() -> void: commandes.visible = not commandes.visible)
	b_pause.active.connect(_pause)
	commandes.phares.connect(_basculer_phares)
	commandes.klaxon.connect(_klaxon)
	dialogue.compris.connect(_compris)
	dialogue.replacer.connect(_replacer)


func _sur_cran(i: int) -> void:
	if session != null:
		session.placer_cran(i)


func _sur_relache() -> void:
	if session != null:
		session.relacher_manipulateur()


func _portes() -> void:
	if session != null:
		session.commande_portes()


func _urgence() -> void:
	if session != null:
		session.urgence_manuelle()


func _aide() -> void:
	if session != null:
		Voix.dire(Conseiller.conseil(session), 1, "conseil")


func _klaxon() -> void:
	if session != null:
		session.klaxon()


func _pause() -> void:
	routeur.tout_relacher()
	pause_demandee.emit()


func _compris() -> void:
	dialogue.cacher()
	if session != null:
		session.acquitter_erreur()


func _replacer() -> void:
	dialogue.cacher()
	if session != null:
		session.repositionner()


func _simple(appuye: bool, cran: int) -> void:
	if session == null:
		return
	if appuye:
		session.placer_cran(cran)
	else:
		session.relacher_manipulateur()


func _basculer_phares() -> void:
	phares_forts = not phares_forts
	commandes.bouton_phares.allume = phares_forts
	commandes.bouton_phares.queue_redraw()
	Voix.dire("Phares forts" if phares_forts else "Phares normaux", 1, "phares")


func _input(ev: InputEvent) -> void:
	if routeur.traiter(ev):
		get_viewport().set_input_as_handled()


## Clavier (ordinateur) : flèches = manipulateur, Espace = portes, A = aide, R = répéter.
func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if session == null or k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_UP:
			session.placer_cran(session.manip.index - 1)
		KEY_DOWN:
			session.placer_cran(session.manip.index + 1)
		KEY_N:
			session.relacher_manipulateur()
		KEY_SPACE:
			_portes()
		KEY_A:
			_aide()
		KEY_R:
			Voix.repeter()
		KEY_U:
			_urgence()
		KEY_ENTER:
			if dialogue.visible:
				if dialogue.bouton_replacer.visible:
					_replacer()
				else:
					_compris()
		KEY_ESCAPE:
			_pause()


func _process(_delta: float) -> void:
	if session == null:
		return
	manip.afficher(session.manip.index)
	infos.mettre_a_jour(_etat_infos())


func _etat_infos() -> Dictionary:
	var s := session
	var a: Dictionary = s.arrets.arret_vise()
	var etat := ""
	if s.dyn.urgence:
		etat = "URGENCE"
	elif s.portes.ouvertes():
		etat = "Fin du trajet" if a.get("dernier", false) else ("Départ dans %d s" % int(ceil(s.arrets.temps_arret_restant)) if s.arrets.temps_arret_restant > 0.5 else "Fermez les portes")
	elif s.portes.en_mouvement():
		etat = "Portes " + Portes.NOMS[s.portes.etat]
	var d := s.arrets.distance_repere()
	return {"vitesse": int(round(s.vitesse_kmh())), "limite": int(s.limite_kmh()),
		"survitesse": s.controle.niveau != ControleVitesse.Niveau.OK,
		"station": a.get("nom", ""), "distance": int(maxf(d, 0.0)) if d < 5000.0 else -1,
		"cote": a.get("cote", "droite"), "etat": etat}


## Disposition : paysage = manipulateur en colonne pleine hauteur, boutons en bas ;
## portrait = vue en haut, boutons sur deux colonnes, manipulateur à côté.
func _disposer() -> void:
	var S := StyleConduite
	var t := get_viewport_rect().size
	size = t
	var m := S.MARGE
	var e := S.ESPACE
	var gauche := Reglages.gaucher()
	var simple := Reglages.mode_simple()
	var bas := [b_portes, b_urgence, b_aide, b_repeter, b_commandes]
	var col := Rect2()
	var zone_boutons := Rect2()
	if t.x >= t.y:
		var cx := m if gauche else t.x - m - S.LARGEUR_MANIP
		col = Rect2(cx, m, S.LARGEUR_MANIP, t.y - 2 * m)
		var x0 := m + S.LARGEUR_MANIP + e if gauche else m
		var l := t.x - 2 * m - S.LARGEUR_MANIP - e
		zone_boutons = Rect2(x0, t.y - m - S.BOUTON_MIN, l, S.BOUTON_MIN)
		zone_vue = Rect2(x0, m, l, zone_boutons.position.y - e - m)
		_rangee(bas, zone_boutons)
	else:
		zone_vue = Rect2(m, m, t.x - 2 * m, t.y * 0.42)
		var y0 := zone_vue.end.y + e
		var h := t.y - y0 - m
		var cx2 := m if gauche else t.x - m - S.LARGEUR_MANIP
		col = Rect2(cx2, y0, S.LARGEUR_MANIP, h)
		var x1 := m + S.LARGEUR_MANIP + e if gauche else m
		var lb := (t.x - 2 * m - S.LARGEUR_MANIP - 2 * e) * 0.5
		var hb := minf((h - 2 * e) / 3.0, 120.0)
		for i in bas.size():
			var b: GrosBouton = bas[i]
			b.position = Vector2(x1 + (i % 2) * (lb + e), y0 + int(i / 2) * (hb + e))
			b.size = Vector2(lb, hb)
	manip.visible = not simple
	b_avancer.visible = simple
	b_freiner.visible = simple
	manip.position = col.position
	manip.size = col.size
	var hm := (col.size.y - e) * 0.5
	b_avancer.position = col.position
	b_avancer.size = Vector2(col.size.x, hm)
	b_freiner.position = col.position + Vector2(0, hm + e)
	b_freiner.size = Vector2(col.size.x, hm)
	b_pause.size = Vector2(S.BOUTON_MIN + 8, S.BOUTON_MIN)
	b_pause.position = Vector2(zone_vue.position.x if gauche else zone_vue.end.x - b_pause.size.x, zone_vue.position.y)
	infos.position = zone_vue.position + (Vector2(b_pause.size.x + e, 0) if gauche else Vector2.ZERO)
	infos.size = Vector2(zone_vue.size.x - b_pause.size.x - e, 220)
	bandeaux.position = zone_vue.position
	bandeaux.size = zone_vue.size
	commandes.position = zone_vue.position
	commandes.size = zone_vue.size
	dialogue.position = Vector2.ZERO
	dialogue.size = t
	for c in get_children():
		if c is Control:
			(c as Control).queue_redraw()
	zone_vue_changee.emit(zone_vue)


func _rangee(boutons: Array, zone: Rect2) -> void:
	var n := boutons.size()
	var e := StyleConduite.ESPACE
	var l := (zone.size.x - e * (n - 1)) / n
	for i in n:
		var b: GrosBouton = boutons[i]
		b.position = Vector2(zone.position.x + i * (l + e), zone.position.y)
		b.size = Vector2(l, zone.size.y)
