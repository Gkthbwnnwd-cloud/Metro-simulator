class_name EcranConduite
extends Control
## Écran de conduite « grande vue » (docs/contrats/interface_conduite.md) : la vue 3D est
## rendue derrière, plein écran ; cet écran ne dessine que ses petits panneaux
## (bandeau fin en haut, manipulateur compact sur le côté, rangée fine en bas).
## Le centre reste libre. Les boutons ne bougent jamais pendant la conduite ;
## la disposition (DispositionConduite) ne change qu'à la rotation ou avec les réglages.

signal pause_demandee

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
var b_vue := BoutonCompact.new("Vue dégagée", "vue")
var b_menu := BoutonCompact.new("Menu", "menu")
var commandes := PanneauCommandes.new()
var loupe := Loupe.new()
var dialogue := DialogueErreur.new()
var disposition: Dictionary = {}
var phares_forts := false
var vue_degagee := false


func _ready() -> void:
	position = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneaux.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_urgence.couleur_contour = StyleConduite.ROUGE
	add_child(panneaux)
	for n: Control in [bandeau, sous_titres, manip, b_avancer, b_freiner, b_pause]:
		panneaux.add_child(n)
	for b in rangee():
		panneaux.add_child(b)
	panneaux.add_child(commandes)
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
	return [b_portes, b_urgence, b_aide, b_repeter, b_vue, b_menu]


func brancher(s: SessionConduite) -> void:
	session = s
	s.erreur.connect(_sur_erreur)
	s.station_approche.connect(_sur_approche)
	if not s.erreur_en_cours.is_empty():
		dialogue.montrer(s.erreur_en_cours)


func _brancher_boutons() -> void:
	manip.cran_demande.connect(_sur_cran)
	manip.urgence_demandee.connect(urgence)
	manip.relache.connect(_sur_relache)
	b_avancer.maintenu.connect(_avancer_simple)
	b_freiner.maintenu.connect(_freiner_simple)
	b_portes.active.connect(portes)
	b_urgence.active.connect(urgence)
	b_aide.active.connect(aide)
	b_repeter.active.connect(Voix.repeter)
	b_vue.active.connect(activer_vue_degagee)
	b_menu.active.connect(basculer_menu)
	b_pause.active.connect(demander_pause)
	var expliquants: Array[BoutonCompact] = rangee()
	expliquants.append(b_pause)
	expliquants.append_array(commandes.boutons())
	for bc in expliquants:
		bc.explique.connect(_expliquer)
	commandes.phares.connect(_basculer_phares)
	commandes.klaxon.connect(_klaxon)
	commandes.ferme.connect(_menu_ferme)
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
	_simple(appuye, 1)


func _freiner_simple(appuye: bool) -> void:
	_simple(appuye, 5)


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
	if commandes.visible:
		commandes.fermer()
		return
	commandes.visible = true
	b_menu.allumer(true)
	Voix.dire("Menu : phares forts, klaxon, fermer.", 1, "menu")


func _menu_ferme() -> void:
	b_menu.allumer(false)
	Voix.dire("Menu fermé.", 1, "menu")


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


# ---------- Disposition ----------

func _disposer() -> void:
	var t := get_viewport_rect().size
	size = t
	panneaux.position = Vector2.ZERO
	panneaux.size = t
	disposition = DispositionConduite.calculer(t, {"echelle": Reglages.echelle_texte(),
		"main": str(Reglages.get_val("main")), "mode_commande": str(Reglages.get_val("mode_commande")),
		"sous_titres": bool(Reglages.get_val("sous_titres"))})
	PoseConduite.appliquer(self, disposition, Reglages.opacite_panneaux())
