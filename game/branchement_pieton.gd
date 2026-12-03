class_name BranchementPieton
extends Node
## Sortir de la cabine et marcher (docs/contrats/pieton.md). Crée le piéton (contrôleur,
## caméra à 1,65 m, rame vue à pied, sons de pas), les dangers et le courant de traction,
## l'écran à pied, et deux boutons sur l'écran de conduite (Sortir, Courant).
## Utilisation (game/main.gd, fin de _creer_session) :
##   pieton = BranchementPieton.new()
##   add_child(pieton)
##   pieton.brancher(self)

signal courant_change(coupe: bool)
signal dehors_change(dehors: bool)

const ALERTE_FAUTE := 20.0 # s entre deux rappels radio de la même faute

var principal: Node
var session: SessionConduite
var monde: Monde
var geo: GeometriePieton
var pieton: ControleurPieton
var courant := CourantTraction.new()
var dangers := DangersPieton.new(courant)
var camera := CameraPieton.new()
var rame := RamePieton.new()
var sons := SonsPieton.new()
var ecran := EcranPieton.new()
var boutons: BoutonsCabine
var dehors := false
var point_sauvegarde: Dictionary = {} # session au moment de la sortie (reprise après accident)
var _calque := CanvasLayer.new()
var _porte_annoncee := false
var _fautes: Dictionary = {}
var _auto_restant := 0.0 # m à parcourir (commande « marcher » de la couche VoiceOver)
var _auto_sens := 1.0
var _question := "" # confirmation en cours : "retour" ou "descente"


func _init() -> void:
	name = "BranchementPieton"
	process_physics_priority = 11 # après la session (main.gd) et le trafic


func brancher(p_principal: Node) -> void:
	principal = p_principal
	session = principal.get("session")
	monde = principal.get("monde")
	geo = GeometriePieton.new(monde.plan)
	pieton = ControleurPieton.new(geo)
	pieton.juge_descente = dangers.juger_descente
	pieton.pas.connect(sons.jouer_pas)
	pieton.lieu_change.connect(_sur_lieu)
	add_child(sons)
	monde.add_child(camera)
	monde.add_child(rame)
	rame.visible = false
	_calque.layer = 2
	_calque.add_child(ecran)
	add_child(_calque)
	ecran.visible = false
	ecran.cabine_demandee.connect(bouton_cabine)
	ecran.courant_demande.connect(bouton_courant)
	ecran.aide_demandee.connect(aide)
	ecran.pause_demandee.connect(_pause)
	ecran.panneau.reponse.connect(_sur_reponse)
	ecran.panneau.reprendre.connect(reprendre)
	courant.message.connect(_dire_radio)
	courant.change.connect(_sur_courant)
	dangers.message.connect(func(t: String, p: int, c: String) -> void: Voix.dire(t, p, c))
	dangers.son.connect(func(n: String) -> void: LiaisonsPieton.jouer(principal, n))
	dangers.confirmation.connect(_sur_confirmation)
	dangers.accident.connect(_sur_accident)
	dangers.faute.connect(_faute)
	boutons = BoutonsCabine.new(principal.get("ecran"))
	boutons.sortir.active.connect(sortir)
	boutons.courant.active.connect(bouton_courant)
	get_viewport().size_changed.connect(boutons.disposer)
	Reglages.change.connect(func(_v: Dictionary) -> void: boutons.disposer())


func _exit_tree() -> void:
	if boutons != null:
		boutons.liberer()


# ---------- Sortir / entrer ----------

## Bouton « Sortir de la cabine » (ou commande externe). Vrai si le conducteur est sorti.
func sortir() -> bool:
	if dehors:
		return false
	var raison := ReglesPieton.raison_refus(session)
	if raison != "":
		Voix.dire(raison, 1, "pieton")
		return false
	_maj_rame()
	var p := ReglesPieton.point_sortie(geo, courant.coupe)
	if p.is_empty():
		Voix.dire("Il n'y a pas de quai à côté de la cabine. Sortir sur la voie est interdit sans coupure du courant : touchez Courant pour la demander au PCC.", 1, "pieton")
		return false
	point_sauvegarde = session.vers_dict()
	pieton.placer(float(p["pk"]), float(p["x"]), false, session.trajet.sens < 0)
	_regler_dehors(true)
	var debut := "Vous êtes sur la voie. " if bool(p["voie"]) else ReglesPieton.phrase_lieu(pieton) + " "
	Voix.dire(debut + ReglesPieton.phrase_cabine(pieton)
			+ " Pour marcher, poussez le joystick en bas de l'écran. Pour regarder autour de vous, faites glisser le doigt ailleurs.", 1, "pieton")
	return true


## Retour au poste de conduite (avant = vrai) ou dans la cabine arrière.
func entrer(avant: bool = true) -> void:
	if not dehors:
		return
	if not avant and LiaisonsPieton.changer_de_cabine(session, principal):
		_regler_dehors(false)
		return
	_regler_dehors(false)
	var texte := "Vous êtes de retour au poste de conduite."
	if not avant:
		texte = "Cabine arrière : le changement de sens se fait au terminus. Vous revenez au poste de conduite avant."
	if courant.coupe:
		texte += " Le courant est toujours coupé : touchez Courant pour le rétablir avant de repartir."
	Voix.dire(texte, 1, "pieton")


func _regler_dehors(oui: bool) -> void:
	dehors = oui
	var e: Control = principal.get("ecran")
	if e != null:
		if e.get("routeur") is RouteurTactile:
			(e.get("routeur") as RouteurTactile).tout_relacher()
		e.visible = not oui
		e.set_process_input(not oui)
		e.set_process_unhandled_key_input(not oui)
	ecran.routeur.tout_relacher()
	ecran.visible = oui
	rame.visible = oui
	var cab := monde.camera_cabine() as CameraCabine
	if cab != null:
		cab.cabine.visible = not oui
	if oui:
		camera.recaler()
		camera.secousses = bool(Reglages.get_val("secousses_camera"))
		camera.make_current()
		_porte_annoncee = false
	elif cab != null:
		cab.make_current()
	_auto_restant = 0.0
	dehors_change.emit(oui)


## Bouton Cabine : entrer si la porte est proche, sinon proposer le retour direct.
func bouton_cabine() -> void:
	var p := ReglesPieton.porte_proche(pieton)
	if not p.is_empty() and float(p["distance"]) <= ReglesPieton.DISTANCE_PORTE:
		entrer(bool(p["avant"]))
		return
	ecran.routeur.tout_relacher()
	_question = "retour"
	ecran.panneau.confirmer("Retour en cabine", ReglesPieton.phrase_cabine(pieton) + " Revenir directement au poste de conduite ?", "Oui, revenir", "Non, rester")
	Voix.dire("Revenir directement au poste de conduite ? Oui à droite, Non à gauche.", 1, "pieton")


# ---------- Courant de traction ----------

func bouton_courant() -> void:
	if courant.coupe or courant.en_attente():
		courant.retablir(dehors and pieton.lieu == "voie")
	else:
		var z := monde.plan.zone_a(pieton.pk if dehors else geo.rame.pk_tete)
		courant.lieu = str((z.get("station", {}) as Dictionary).get("nom", "")) if not z.is_empty() else ""
		courant.demander()


func _sur_courant(coupe: bool) -> void:
	session.set_meta("courant_coupe", coupe)
	LiaisonsPieton.regler_trafic(principal, coupe)
	courant_change.emit(coupe)


func _dire_radio(texte: String, prio: int, cle: String) -> void:
	if prio >= CourantTraction.PRIO_PCC:
		LiaisonsPieton.jouer(principal, "radio_bip")
	Voix.dire(texte, prio, cle)


# ---------- Boucle ----------

func _physics_process(delta: float) -> void:
	if session == null or session.termine:
		return
	courant.avancer(delta)
	dangers.mode = str(Reglages.get_val("danger_voie"))
	if courant.coupe:
		session.dyn.effort_traction = 0.0 # pas de traction sans courant
	_maj_rame()
	if not dehors:
		var arret := session.dyn.est_arrete() and not session.bloquee()
		var mot := "Rétablir le courant" if courant.coupe or courant.en_attente() else ""
		if arret and mot == "" and ReglesPieton.point_sortie(geo, false).is_empty():
			mot = "Couper le courant"
		boutons.regler(arret, mot)
		session.set_meta("pieton_etat", {"pieton": false, "courant_coupe": courant.coupe})
		return
	if session.en_pause or ecran.panneau.visible:
		return
	var v := ecran.marche_voulue()
	if _auto_restant > 0.0:
		v = Vector2(0.0, _auto_sens)
	var r := ecran.prendre_regard(delta)
	pieton.tourner(r.x, r.y)
	var fait := pieton.marcher(v.y, v.x, delta)
	if _auto_restant > 0.0:
		_auto_restant = _auto_restant - fait if fait > 0.0001 else 0.0
	camera.suivre(pieton, fait, delta)
	dangers.surveiller(pieton, delta, LiaisonsPieton.rames(principal))
	_proximite_cabine()


func _maj_rame() -> void:
	var t := session.trajet
	geo.rame.regler(t.pk_de_r(session.dyn.position), t.sens, t.longueur_train, ReglesPieton.cote_ouvert(session))
	if dehors:
		rame.placer(geo.rame)


func _proximite_cabine() -> void:
	var p := ReglesPieton.porte_proche(pieton)
	var d := float(p.get("distance", INF))
	var proche := d <= ReglesPieton.DISTANCE_PORTE
	ecran.regler_cabine("Entrer en cabine" if proche else "Retour cabine", proche)
	if d <= ReglesPieton.DISTANCE_PROPOSITION and not _porte_annoncee:
		_porte_annoncee = true
		var quelle := "de la cabine" if bool(p["avant"]) else "de la cabine arrière"
		Voix.dire("Porte %s, à %d mètres. Touchez Entrer en cabine." % [quelle, maxi(1, roundi(d))], 1, "porte_cabine")
	elif d > ReglesPieton.DISTANCE_PROPOSITION + 2.0:
		_porte_annoncee = false
	var pres_voie := pieton.lieu == "voie" or geo.distance_bord(pieton.pk, pieton.x) < 3.0
	var mot := "Rétablir le courant" if courant.coupe or courant.en_attente() else ("Couper le courant" if pres_voie else "")
	ecran.regler_courant(mot)
	ecran.bandeau.montrer(ReglesPieton.phrase_lieu(pieton).trim_suffix(".") + " · " + ReglesPieton.phrase_cabine(pieton).trim_suffix("."))
	session.set_meta("pieton_etat", {"pieton": true, "pieton_lieu": pieton.lieu, "courant_coupe": courant.coupe,
		"cabine_distance": roundi(d), "cabine_direction": ReglesPieton.phrase_cabine(pieton)})


func _sur_lieu(lieu: String) -> void:
	if dehors:
		Voix.dire(ReglesPieton.phrase_lieu(pieton), 1, "lieu")
	if lieu == "escalier":
		Voix.dire("Escalier : les marches montent.", 1, "escalier")


# ---------- Aide, dangers, accident ----------

func aide() -> void:
	Voix.dire(ReglesPieton.phrase_aide(pieton, courant.coupe), 1, "conseil")


func _sur_confirmation(question: String) -> void:
	ecran.routeur.tout_relacher()
	_auto_restant = 0.0
	_question = "descente"
	ecran.panneau.confirmer("Danger : voie sous tension", question, "Oui, descendre", "Non, rester sur le quai")
	Voix.dire(question + " Non à gauche, Oui à droite.", 0, "confirmation")


func _sur_reponse(oui: bool) -> void:
	if _question == "retour":
		if oui:
			entrer(true)
		return
	if oui:
		dangers.confirme = true
		Voix.dire("Vous insistez. Avancez vers la voie pour descendre.", 0, "confirmation")
	else:
		Voix.dire("Vous restez sur le quai. Bonne décision.", 1, "confirmation")


func _sur_accident(cause: String, titre: String, texte: String) -> void:
	ecran.routeur.tout_relacher()
	session.en_pause = true
	LiaisonsPieton.jouer(principal, "urgence")
	_faute("accident_" + cause, "Ici le PCC ! Accident de personne en station ! Tout le trafic est arrêté !")
	ecran.panneau.accident(titre, texte + "\n\nVous reprendrez au poste de conduite, au moment où vous en êtes sorti.")
	Voix.dire(titre + ". " + texte, 0, "accident")


## Reprise après un accident : retour au dernier point de sauvegarde (la sortie de cabine).
func reprendre() -> void:
	if not point_sauvegarde.is_empty():
		session.depuis_dict(point_sauvegarde)
	session.en_pause = false
	dangers.reinitialiser()
	entrer(true)


func _faute(code: String, texte: String) -> void:
	var maintenant := Time.get_ticks_msec() * 0.001
	if maintenant - float(_fautes.get(code, -INF)) < ALERTE_FAUTE:
		return
	_fautes[code] = maintenant
	if LiaisonsPieton.appeler_souple(LiaisonsPieton.radio(principal, session), "faute_grave", [code, texte]):
		return
	_dire_radio("Radio du PCC : " + texte, CourantTraction.PRIO_PCC, "radio_faute")


func _pause() -> void:
	if principal.has_method("_sur_pause_demandee"):
		principal.call("_sur_pause_demandee")


# ---------- Couche VoiceOver (commandes externes) ----------

## Marche automatique de `metres` m vers l'avant (sens > 0) ou l'arrière.
func marcher_auto(sens: float, metres: float) -> void:
	if dehors:
		_auto_sens = signf(sens) if sens != 0.0 else 1.0
		_auto_restant = clampf(metres, 0.1, 20.0)


func tourner_degres(degres: float) -> void:
	if dehors:
		pieton.tourner(-deg_to_rad(degres), 0.0)
		Voix.dire(ReglesPieton.phrase_cabine(pieton), 1, "pieton")
