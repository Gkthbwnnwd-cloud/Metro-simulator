class_name EcranConduite
extends Control
## Écran de conduite « grande vue » (docs/contrats/interface_conduite.md) : la vue 3D est
## rendue derrière, plein écran ; cet écran ne dessine que ses petits panneaux
## (bandeau fin en haut, grande manette verticale à gauche, rangée fine en bas avec le
## petit tableau de bord MP89CC contre la manette).
## Le centre reste libre. Les boutons ne bougent jamais pendant la conduite ;
## la disposition (DispositionConduite) ne change qu'à la rotation ou avec les réglages.

signal pause_demandee
signal camera_demandee # bouton Caméra (branché par game/main.gd)
signal bien_recu_donne # bouton « Bien reçu » : réponse à la radio

var session: SessionConduite
var routeur := RouteurTactile.new()
var panneaux := Control.new() # tout ce que la « Vue dégagée » cache
var bandeau := BandeauHaut.new()
var sous_titres := LigneSousTitres.new()
var manip := ManipulateurTactile.new()
var b_pause := BoutonCompact.new("Pause", "pause", false, "")
var b_avancer := BoutonCompact.new("Avancer", "avancer", true)
var b_freiner := BoutonCompact.new("Freiner", "freiner", true)
var b_portes := BoutonCompact.new("Portes", "portes")
var b_urgence := BoutonCompact.new("Urgence", "urgence")
var b_aide := BoutonCompact.new("Aide", "aide")
var b_repeter := BoutonCompact.new("Répéter", "repeter")
var b_camera := BoutonCompact.new("Caméra", "camera")
var b_bien_recu := BoutonCompact.new("Radio", "radio") # « Bien reçu » quand le PCC attend une réponse
var tableau := TableauBord.new()
var b_menu := BoutonCompact.new("Menu", "menu")
var commandes := PanneauCommandes.new()
var loupe := Loupe.new()
var dialogue := DialogueErreur.new()
var disposition: Dictionary = {}
var phares_forts := false
var vue_degagee := false
var radio_attend := false # la radio attend « Bien reçu »


func _ready() -> void:
	position = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneaux.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_urgence.couleur_contour = StyleConduite.ROUGE
	b_urgence.couleur_fond = StyleConduite.ROUGE_FONCE
	# Portes : gros bouton vert à droite ; le même bouton ouvre puis ferme (son mot change).
	b_portes.couleur_contour = StyleConduite.VERT
	b_portes.couleur_fond = StyleConduite.VERT_FONCE
	b_portes.elargi = true
	add_child(panneaux)
	for n: Control in [bandeau, sous_titres, tableau, manip, b_avancer, b_freiner, b_pause]:
		panneaux.add_child(n)
	for b in rangee():
		panneaux.add_child(b)
	panneaux.add_child(commandes)
	commandes.bouton_menu = b_menu
	add_child(loupe)
	add_child(dialogue)
	# Ordre du routeur : le dernier widget de la liste passe au-dessus des autres.
	var liste: Array[Control] = [bandeau, b_pause, manip, b_avancer, b_freiner]
	for b in rangee():
		liste.append(b)
	for b in commandes.boutons():
		liste.append(b)
	liste.append(dialogue)
	liste.append(dialogue.bouton_ok)
	liste.append(dialogue.bouton_replacer)
	routeur.widgets.assign(liste)
	_brancher_boutons()
	get_viewport().size_changed.connect(_disposer)
	Reglages.change.connect(_sur_reglages)
	Voix.sous_titre.connect(_sur_sous_titre)
	_disposer()


## Rangée du bas, dans l'ordre de DispositionConduite.BOUTONS.
func rangee() -> Array[BoutonCompact]:
	return [b_portes, b_bien_recu, b_urgence, b_aide, b_repeter, b_camera, b_menu]


func brancher(s: SessionConduite) -> void:
	session = s
	s.erreur.connect(_sur_erreur)
	s.station_approche.connect(_sur_approche)
	if not s.erreur_en_cours.is_empty():
		dialogue.montrer(s.erreur_en_cours)


func _brancher_boutons() -> void:
	manip.cran_demande.connect(_sur_cran)
	manip.relache.connect(_sur_relache)
	b_avancer.maintenu.connect(_avancer_simple)
	b_freiner.maintenu.connect(_freiner_simple)
	b_portes.active.connect(portes)
	b_urgence.active.connect(urgence)
	b_aide.active.connect(aide)
	b_repeter.active.connect(Voix.repeter)
	b_camera.active.connect(demander_camera)
	b_bien_recu.active.connect(_sur_bien_recu)
	b_menu.active.connect(basculer_menu)
	b_pause.active.connect(demander_pause)
	var expliquants: Array[BoutonCompact] = rangee()
	expliquants.append(b_pause)
	expliquants.append_array(commandes.boutons())
	for bc in expliquants:
		bc.explique.connect(_expliquer)
	commandes.phares.connect(_basculer_phares)
	commandes.klaxon.connect(_klaxon)
	commandes.vue.connect(activer_vue_degagee)
	commandes.loupe.connect(montrer_loupe)
	bandeau.loupe_demandee.connect(montrer_loupe)
	routeur.reveil.connect(reveler)
	dialogue.compris.connect(compris_erreur)
	dialogue.replacer.connect(replacer_train)


# ---------- Actions ----------

func _sur_cran(i: int) -> void:
	if session != null:
		session.placer_cran(i)


func _sur_relache() -> void:
	if session != null:
		session.relacher_manipulateur()


func _avancer_simple(appuye: bool) -> void:
	_simple(appuye, Manipulateur.index_de("T3"))


func _freiner_simple(appuye: bool) -> void:
	_simple(appuye, Manipulateur.index_de("F2"))


func _simple(appuye: bool, cran: int) -> void:
	if session == null:
		return
	if appuye:
		session.placer_cran(cran)
	else:
		session.relacher_manipulateur()


func portes() -> void:
	if session != null:
		session.commande_portes()


func urgence() -> void:
	if session != null:
		session.urgence_manuelle()


func aide() -> void:
	if session != null:
		Voix.dire(Conseiller.conseil(session), 1, "conseil")


func _klaxon() -> void:
	if session != null:
		session.klaxon()


func demander_camera() -> void:
	camera_demandee.emit()


func demander_pause() -> void:
	routeur.tout_relacher()
	pause_demandee.emit()


func compris_erreur() -> void:
	dialogue.cacher()
	if session != null:
		session.acquitter_erreur()


func replacer_train() -> void:
	dialogue.cacher()
	if session != null:
		session.repositionner()


func _sur_erreur(e: Dictionary) -> void:
	routeur.tout_relacher()
	if vue_degagee:
		reveler(false)
	loupe.cacher()
	dialogue.montrer(e)


func _sur_approche(a: Dictionary) -> void:
	bandeau.approche_station(str(a.get("nom", "")))


func _basculer_phares() -> void:
	phares_forts = not phares_forts
	commandes.bouton_phares.allumer(phares_forts)
	Voix.dire("Phares forts" if phares_forts else "Phares normaux", 1, "phares")


func basculer_menu() -> void:
	commandes.basculer()


## La radio attend une réponse : le bouton Radio devient « Bien reçu », cerné de jaune, et
## le voyant Radio s'allume. Sinon, le bouton Radio appelle le PCC. Appelé par game/main.gd.
func montrer_bien_recu(actif: bool) -> void:
	radio_attend = actif
	b_bien_recu.mot = "Bien reçu" if actif else "Radio"
	b_bien_recu.libelle = "Bien reçu (répondre au PCC)" if actif else "Radio : appeler le PCC"
	b_bien_recu.icone = "ok" if actif else "radio"
	b_bien_recu.couleur_contour = StyleConduite.JAUNE if actif else StyleConduite.BLANC
	b_bien_recu.elargi = actif
	b_bien_recu.queue_redraw()


func _sur_bien_recu() -> void:
	montrer_bien_recu(false)
	bien_recu_donne.emit()


## Appui long sur un bouton : le mot s'affiche en grand (dans le bandeau) et est dit.
func _expliquer(libelle: String) -> void:
	bandeau.montrer_mot(libelle)
	Voix.dire(libelle, 1, "explique")


func montrer_loupe() -> void:
	if session == null:
		return
	var infos := BandeauHaut.infos(session)
	loupe.montrer(infos)
	Voix.dire(Loupe.phrase(infos), 1, "loupe")


## Vue dégagée : tous les panneaux disparaissent ; le manipulateur caché revient au neutre.
func activer_vue_degagee() -> void:
	commandes.fermer(false)
	routeur.tout_relacher()
	vue_degagee = true
	routeur.degage = true
	panneaux.visible = false
	loupe.cacher()
	Voix.dire("Vue dégagée activée. Touchez l'écran pour revoir les commandes.", 1, "vue")


## Un toucher n'importe où (ou une erreur) fait réapparaître les panneaux.
func reveler(annoncer: bool = true) -> void:
	vue_degagee = false
	routeur.degage = false
	panneaux.visible = true
	if annoncer:
		Voix.dire("Commandes affichées", 1, "vue")


func _sur_sous_titre(texte: String, priorite: int) -> void:
	sous_titres.montrer(texte, priorite)


func _sur_reglages(_v: Dictionary) -> void:
	_disposer()


# ---------- Entrées ----------

func _input(ev: InputEvent) -> void:
	if routeur.traiter(ev):
		get_viewport().set_input_as_handled()


## Clavier (ordinateur) : voir ClavierConduite.
func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if session != null and k != null and k.pressed and not k.echo:
		ClavierConduite.touche(self, k)


func _process(delta: float) -> void:
	routeur.avancer(delta)
	if session == null:
		return
	manip.afficher(session.manip.index, session.dyn.urgence)
	var infos := BandeauHaut.infos(session)
	bandeau.mettre_a_jour(infos)
	loupe.mettre_a_jour(infos)
	tableau.mettre_a_jour(TableauBord.infos(session, radio_attend))
	_maj_portes()


## Le bouton des portes dit ce qu'il va faire : « Ouvrir » portes fermées, « Fermer »
## portes ouvertes (le même bouton pour les deux).
func _maj_portes() -> void:
	var ouvertes := session.portes.ouvertes()
	var m := "Fermer" if ouvertes else "Ouvrir"
	if b_portes.mot != m:
		b_portes.mot = m
		b_portes.libelle = "Fermer les portes" if ouvertes else "Ouvrir les portes"
		b_portes.queue_redraw()


# ---------- Disposition ----------

func _disposer() -> void:
	var t := get_viewport_rect().size
	size = t
	panneaux.position = Vector2.ZERO
	panneaux.size = t
	disposition = DispositionConduite.calculer(t, {"echelle": Reglages.echelle_texte(),
		"main": str(Reglages.get_val("main")), "mode_commande": str(Reglages.get_val("mode_commande")), "manette_style": str(Reglages.get_val("manette_style")),
		"sous_titres": bool(Reglages.get_val("sous_titres"))})
	PoseConduite.appliquer(self, disposition, Reglages.opacite_panneaux())
