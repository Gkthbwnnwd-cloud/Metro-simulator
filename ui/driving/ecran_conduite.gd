class_name EcranConduite
extends Control
## Écran de conduite « grande vue » (docs/contrats/interface_conduite.md) : la vue 3D est
## rendue derrière, plein écran ; cet écran ne dessine que ses panneaux. Disposition
## définitive (DispositionConduite) : manette à gauche, Radio bleue à côté en bas, Urgence
## ronde rouge au-dessus de la manette ; à droite, de bas en haut : Portes (vert), Aiguille
## (jaune), Sortir (carré rouge) ; bandeau fin en haut, rangée fine en bas (tableau de bord,
## Aide, Répéter, Caméra, Menu). Le centre reste libre. Les boutons ne bougent jamais
## pendant la conduite ; la disposition ne change qu'à la rotation ou avec les réglages.
## Chaque bouton : couleur + forme + mot + son (« bouton », « radio_bip »).

signal pause_demandee
signal camera_demandee # bouton Caméra (branché par game/main.gd)
signal bien_recu_donne # bouton Radio : appel du PCC ou « Bien reçu »
signal aiguille_demandee # bouton jaune, appui court (game/branchement_terminus.gd)
signal aiguille_confirmee # bouton jaune, appui long (confirmer l'aiguille en position)
signal sortie_demandee # carré rouge, conditions remplies (game/main.gd → sortie à pied)

var session: SessionConduite
var routeur := RouteurTactile.new()
var panneaux := Control.new() # tout ce que la « Vue dégagée » cache
var bandeau := BandeauHaut.new()
var sous_titres := LigneSousTitres.new()
var manip := ManipulateurTactile.new()
var b_pause := BoutonCompact.new("Pause", "pause", false, "")
var b_avancer := BoutonCompact.new("Avancer", "avancer", true)
var b_freiner := BoutonCompact.new("Freiner", "freiner", true)
# Gros boutons de couleur (DispositionConduite.GROS).
var b_radio := BoutonCompact.new("Radio : appeler le PCC", "radio", false, "Radio")
var b_portes := BoutonCompact.new("Ouvrir les portes", "portes", false, "Ouvrir")
var b_aiguille := BoutonCompact.new("Aiguille", "aiguille", false, "Aiguille")
var b_sortir := BoutonCompact.new("Sortir de la cabine", "sortir", false, "Sortir")
var b_urgence := BoutonCompact.new("Freinage d'urgence", "urgence", false, "Urgence")
var b_bien_recu := b_radio # ancien nom (« Bien reçu » quand le PCC attend une réponse)
# Petits boutons de la rangée du bas (DispositionConduite.BOUTONS).
var b_aide := BoutonCompact.new("Aide", "aide")
var b_repeter := BoutonCompact.new("Répéter", "repeter")
var b_camera := BoutonCompact.new("Caméra", "camera")
var b_menu := BoutonCompact.new("Menu", "menu")
var tableau := TableauBord.new()
var commandes := PanneauCommandes.new()
var loupe := Loupe.new()
var dialogue := DialogueErreur.new()
var disposition: Dictionary = {}
var phares_forts := false
var vue_degagee := false
var radio_attend := false # la radio attend « Bien reçu »
var etat_aiguille := "aucune" # voir ReglesCommandes.ETATS_AIGUILLE


func _ready() -> void:
	position = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneaux.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gros := gros_boutons()
	for id in gros.keys():
		var def: Dictionary = DispositionConduite.GROS[id]
		var b: BoutonCompact = gros[id]
		var c: Array = StyleConduite.COULEURS_GROS[def["couleur"]]
		b.forme = str(def["forme"])
		b.couleur_fond = c[0]
		b.couleur_contour = c[1]
		b.couleur_texte = c[2]
	b_aiguille.appui_long_action = true
	add_child(panneaux)
	for n: Control in [bandeau, sous_titres, tableau, manip, b_avancer, b_freiner, b_pause]:
		panneaux.add_child(n)
	for b in rangee():
		panneaux.add_child(b)
	for b: BoutonCompact in gros.values():
		panneaux.add_child(b)
	panneaux.add_child(commandes)
	commandes.bouton_menu = b_menu
	add_child(loupe)
	add_child(dialogue)
	# Ordre du routeur : le dernier widget de la liste passe au-dessus des autres.
	var liste: Array[Control] = [bandeau, b_pause, manip, b_avancer, b_freiner]
	for b in rangee():
		liste.append(b)
	for b: BoutonCompact in gros.values():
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
	regler_aiguille("aucune")
	_disposer()


## Petits boutons de la rangée du bas, dans l'ordre de DispositionConduite.BOUTONS.
func rangee() -> Array[BoutonCompact]:
	return [b_aide, b_repeter, b_camera, b_menu]


## Gros boutons de couleur, par id de DispositionConduite.GROS.
func gros_boutons() -> Dictionary:
	return {"radio": b_radio, "portes": b_portes, "aiguille": b_aiguille, "sortir": b_sortir, "urgence": b_urgence}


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
	b_repeter.active.connect(repeter)
	b_camera.active.connect(demander_camera)
	b_radio.active.connect(_sur_bien_recu)
	b_aiguille.active.connect(aiguille)
	b_aiguille.long.connect(confirmer_aiguille)
	b_sortir.active.connect(sortir)
	b_menu.active.connect(basculer_menu)
	b_pause.active.connect(demander_pause)
	var expliquants: Array[BoutonCompact] = rangee()
	for b: BoutonCompact in gros_boutons().values():
		expliquants.append(b)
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

## Son de bouton (couche « repères » : jamais atténué). Le son passe par la session.
func _son(nom: String = "bouton") -> void:
	if session != null:
		session.son.emit(nom)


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
		_son()
		session.commande_portes()


func urgence() -> void:
	if session != null:
		session.urgence_manuelle() # son « urgence » et voix de sécurité par la session


func aide() -> void:
	if session != null:
		_son()
		Voix.dire(Conseiller.conseil(session), 1, "conseil")


func repeter() -> void:
	_son()
	Voix.repeter()


func _klaxon() -> void:
	if session != null:
		session.klaxon()


func demander_camera() -> void:
	_son()
	camera_demandee.emit()


func demander_pause() -> void:
	routeur.tout_relacher()
	pause_demandee.emit()


## Bouton jaune, appui court : demander / commander l'aiguille au PCC (branchement du
## terminus). Sans branchement (tests, ligne sans aiguille) : rien devant.
func aiguille() -> void:
	_son()
	if aiguille_demandee.get_connections().is_empty():
		Voix.dire("Aucune aiguille devant vous.", 1, "aiguille")
		return
	aiguille_demandee.emit()


## Bouton jaune, appui long : confirmer l'aiguille en position.
func confirmer_aiguille() -> void:
	_son()
	if aiguille_confirmee.get_connections().is_empty():
		Voix.dire("Aucune aiguille à confirmer.", 1, "aiguille")
		return
	aiguille_confirmee.emit()


## Carré rouge : sortir de la cabine dès que la rame est arrêtée (ReglesCommandes.raison_sortie) ;
## en marche, la voix dit seulement « Arrêtez la rame pour descendre » (aucun écran).
func sortir() -> void:
	_son()
	var raison := ReglesCommandes.raison_sortie(session)
	if raison != "":
		Voix.dire(raison, 1, "sortir")
		return
	if sortie_demandee.get_connections().is_empty():
		Voix.dire("La sortie de la cabine n'est pas encore disponible.", 1, "sortir")
		return
	routeur.tout_relacher()
	sortie_demandee.emit()


## État du bouton jaune (posé par game/branchement_terminus.gd) : mot, étiquette, actif ou non.
func regler_aiguille(etat: String) -> void:
	etat_aiguille = etat if ReglesCommandes.ETATS_AIGUILLE.has(etat) else "aucune"
	var e := ReglesCommandes.etat_aiguille(etat_aiguille)
	b_aiguille.mot = str(e["mot"])
	b_aiguille.libelle = str(e["libelle"])
	b_aiguille.inactif = bool(e["inactif"])
	b_aiguille.allumer(etat_aiguille == "confirmer")
	StyleConduite.nommer(b_aiguille, b_aiguille.libelle)
	b_aiguille.queue_redraw()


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
	_son()
	commandes.basculer()


## La radio attend une réponse : le bouton bleu devient « Bien reçu », cerné de jaune, et
## le voyant Radio s'allume. Sinon, le bouton Radio appelle le PCC. Appelé par game/main.gd.
func montrer_bien_recu(actif: bool) -> void:
	radio_attend = actif
	b_radio.mot = "Bien reçu" if actif else "Radio"
	b_radio.libelle = "Bien reçu (répondre au PCC)" if actif else "Radio : appeler le PCC"
	b_radio.icone = "ok" if actif else "radio"
	b_radio.couleur_contour = StyleConduite.JAUNE if actif else StyleConduite.BLEU
	StyleConduite.nommer(b_radio, b_radio.libelle)
	b_radio.queue_redraw()


func _sur_bien_recu() -> void:
	_son("radio_bip")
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
	tableau.mettre_a_jour(TableauBord.infos(session, radio_attend, etat_aiguille == "confirmee"))
	_maj_portes()
	_maj_sortir()


## Le bouton vert dit ce qu'il va faire : « Ouvrir » portes fermées, « Fermer » portes
## ouvertes (le même bouton pour les deux).
func _maj_portes() -> void:
	var ouvertes := session.portes.ouvertes()
	var m := "Fermer" if ouvertes else "Ouvrir"
	if b_portes.mot != m:
		b_portes.mot = m
		b_portes.libelle = "Fermer les portes" if ouvertes else "Ouvrir les portes"
		StyleConduite.nommer(b_portes, b_portes.libelle)
		b_portes.queue_redraw()


## Le carré rouge est plein quand la sortie est possible, sombre sinon (le toucher dit pourquoi).
func _maj_sortir() -> void:
	var possible := ReglesCommandes.raison_sortie(session) == ""
	if b_sortir.inactif == possible:
		b_sortir.inactif = not possible
		b_sortir.queue_redraw()


# ---------- Disposition ----------

func _disposer() -> void:
	var t := get_viewport_rect().size
	size = t
	panneaux.position = Vector2.ZERO
	panneaux.size = t
	disposition = DispositionConduite.calculer(t, {"echelle": Reglages.echelle_texte(),
		"mode_commande": str(Reglages.get_val("mode_commande")), "manette_style": str(Reglages.get_val("manette_style")),
		"sous_titres": bool(Reglages.get_val("sous_titres"))})
	PoseConduite.appliquer(self, disposition, Reglages.opacite_panneaux())
