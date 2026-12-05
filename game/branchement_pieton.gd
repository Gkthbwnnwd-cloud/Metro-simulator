class_name BranchementPieton
extends Node
## Sortir de la cabine et marcher (docs/contrats/pieton.md). Crée le piéton (contrôleur,
## caméra à 1,65 m, rame vue à pied, sons de pas), les dangers et le courant de traction,
## l'écran à pied, et deux boutons sur l'écran de conduite (Sortir, Courant).
## Sortie : porte de cabine (bruit), descente sur le quai, cabine verrouillée (traction
## coupée : la rame ne part pas sans le conducteur ; le retard est compté, RetardPieton).
## Le joystick prend la place du manipulateur. Activités à pied : ActivitesPieton.
## Voyageurs animés de la station : passengers/branchement_voyageurs.gd (créé ici).
## Bouton « carré rouge » de l'agent Commandes : si l'écran de conduite a un signal
## `sortie_demandee` (game/main.gd le relie à sortir()), le petit bouton Sortir est caché.
## Utilisation (game/main.gd, fin de _creer_session) :
##   pieton = BranchementPieton.new()
##   add_child(pieton)
##   pieton.brancher(self)

signal courant_change(coupe: bool)
signal dehors_change(dehors: bool)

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
## Marche automatique (commande « marcher » de la couche VoiceOver, CommandesExternes) :
## mètres restant à parcourir et sens (+1 avant, -1 arrière).
var auto_restant := 0.0
var auto_sens := 1.0
var incidents: IncidentsPieton # confirmations, accident, fautes (radio)
var activites: ActivitesPieton
var voyageurs := BranchementVoyageurs.new()
var _cabine_active_avant := true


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
	pieton.pas.connect(_sur_pas)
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
	incidents = IncidentsPieton.new(self)
	ecran.panneau.reponse.connect(incidents.sur_reponse)
	ecran.panneau.reprendre.connect(incidents.reprendre)
	courant.message.connect(dire_radio)
	courant.change.connect(_sur_courant)
	dangers.message.connect(func(t: String, p: int, c: String) -> void: Voix.dire(t, p, c))
	dangers.son.connect(func(n: String) -> void: LiaisonsPieton.jouer(principal, n))
	dangers.confirmation.connect(incidents.sur_confirmation)
	dangers.accident.connect(incidents.sur_accident)
	dangers.faute.connect(incidents.faute)
	boutons = BoutonsCabine.new(principal.get("ecran"))
	boutons.sortir.active.connect(sortir)
	var ec: Node = principal.get("ecran")
	if ec != null and ec.has_signal("sortie_demandee"): # carré rouge (agent Commandes)
		boutons.sortir_externe = true
	activites = ActivitesPieton.new(self)
	add_child(voyageurs)
	voyageurs.brancher(principal, geo)
	voyageurs.pk_pieton = func() -> float: return pieton.pk if dehors else NAN
	boutons.courant.active.connect(bouton_courant)
	get_viewport().size_changed.connect(boutons.disposer)
	Reglages.change.connect(_sur_reglages)


func _sur_reglages(_v: Dictionary) -> void:
	boutons.disposer()


func _exit_tree() -> void:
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
	_placer_joystick()
	_regler_dehors(true)
	# La cabine est verrouillée derrière le conducteur : pas de traction sans lui.
	_cabine_active_avant = session.cabine_active
	session.cabine_active = false
	session.manip.placer(Manipulateur.NEUTRE)
	sons.jouer_bruit("porte_cabine")
	get_tree().create_timer(0.9).timeout.connect(sons.jouer_bruit.bind("verrou"))
	activites.debut_sortie()
	var debut := "Vous êtes sur la voie. " if bool(p["voie"]) else ReglesPieton.phrase_lieu(pieton) + " "
	Voix.dire("Vous ouvrez la porte de cabine, descendez et verrouillez la cabine derrière vous. Gilet orange, badge et lampe sur vous. "
			+ debut + ReglesPieton.phrase_cabine(pieton)
			+ " Pour marcher, poussez le joystick à gauche, à la place du manipulateur. Pour regarder autour de vous, faites glisser le doigt ailleurs.", 1, "pieton")
	return true


## Le joystick prend la place du manipulateur de l'écran de conduite.
func _placer_joystick() -> void:
	var ec: Variant = principal.get("ecran")
	var m: Variant = (ec as Object).get("manip") if ec is Object and "manip" in (ec as Object) else null
	if m is Control and (m as Control).is_inside_tree() and (m as Control).is_visible_in_tree():
		ecran.place_joystick = (m as Control).get_global_rect()
	ecran.disposer()


func _sur_pas(sol: String) -> void:
	if sol == "quai" and geo.ligne.air_libre(pieton.pk):
		sol = "quai_exterieur"
	sons.jouer_pas(sol)


## Retour au poste de conduite (avant = vrai) ou dans la cabine arrière.
func entrer(avant: bool = true) -> void:
	if not dehors:
		return
	sons.jouer_bruit("verrou")
	get_tree().create_timer(0.5).timeout.connect(sons.jouer_bruit.bind("porte_cabine"))
	activites.fin_sortie()
	session.cabine_active = _cabine_active_avant if not LiaisonsPieton.terminus_attend_marche(principal) else session.cabine_active
	if activites.retard.retard_sortie > 1.0:
		session.set_meta("retard_pieton_s", activites.retard.retard_s)
	if not avant and LiaisonsPieton.changer_de_cabine(session, principal):
		_regler_dehors(false)
		return
	_regler_dehors(false)
	var t := LiaisonsPieton.terminus(principal)
	if LiaisonsPieton.terminus_attend_marche(principal):
		t.set("marche_automatique", true)
		t.set("attente", Terminus.DUREE_MARCHE)
		Voix.dire("Retour au poste avant : la marche jusqu'à l'autre cabine se fait automatiquement.", 1, "terminus")
		return
	var texte := "Vous êtes de retour au poste de conduite."
	if not avant:
		texte = "Cabine arrière : le changement de sens se fait au terminus. Vous revenez au poste de conduite avant."
	if courant.coupe:
		texte += " Le courant est toujours coupé : touchez Courant pour le rétablir avant de repartir."
	Voix.dire(texte, 1, "pieton")


func _regler_dehors(oui: bool) -> void:
	dehors = oui
	LiaisonsPieton.ecran_conduite_actif(principal.get("ecran"), not oui)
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
	auto_restant = 0.0
	dehors_change.emit(oui)


## Bouton Cabine : entrer si la porte est proche, sinon proposer le retour direct.
func bouton_cabine() -> void:
	var p := ReglesPieton.porte_proche(pieton)
	if not p.is_empty() and float(p["distance"]) <= ReglesPieton.DISTANCE_PORTE:
		entrer(bool(p["avant"]))
		return
	ecran.routeur.tout_relacher()
	incidents.question = "retour"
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


## Message du PCC (retard, pause) : par la radio PCC si elle existe, sinon voix + bip.
func dire_radio_pcc(texte: String) -> void:
	var r := LiaisonsPieton.radio(principal, session)
	if r != null and r.has_method("dire"):
		r.call("dire", [], texte, CourantTraction.PRIO_PCC, false)
		return
	dire_radio(texte, CourantTraction.PRIO_PCC, "radio_pieton")


func dire_radio(texte: String, prio: int, cle: String) -> void:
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
	_terminus()
	activites.avancer(delta)
	if not dehors:
		boutons.mettre_a_jour(session, geo, courant)
		session.set_meta("pieton_etat", {"pieton": false, "courant_coupe": courant.coupe})
		return
	if session.en_pause or ecran.panneau.visible:
		return
	var v := ecran.marche_voulue()
	if auto_restant > 0.0:
		v = Vector2(0.0, auto_sens)
	var r := ecran.prendre_regard(delta)
	pieton.tourner(r.x, r.y)
	var fait := pieton.marcher(v.y, v.x, delta)
	if auto_restant > 0.0:
		auto_restant = auto_restant - fait if fait > 0.0001 else 0.0
	camera.suivre(pieton, fait, delta)
	dangers.surveiller(pieton, delta, LiaisonsPieton.rames(principal))
	_proximite_cabine()


func _maj_rame() -> void:
	if monde.plan != geo.plan: # trajet inverse (terminus) : nouveau plan
		geo = GeometriePieton.new(monde.plan)
		pieton.geo = geo
		voyageurs.regler_geo(geo)
	var t := session.trajet
	geo.rame.regler(t.pk_de_r(session.dyn.position), t.sens, t.longueur_train, ReglesPieton.cote_ouvert(session))
	geo.rame.itineraire = t.itineraire # contre-voie, voie déviée (agent AIGUILLES)
	if dehors:
		rame.placer(geo.rame)


## Terminus (core/terminus.gd) : le joueur marche lui-même jusqu'à l'autre cabine. Si la
## sortie est impossible, ou s'il revient au poste avant, la marche automatique reprend.
func _terminus() -> void:
	var t := LiaisonsPieton.terminus(principal)
	if t == null or not ("marche_automatique" in t):
		return
	t.set("marche_automatique", false)
	if dehors or not LiaisonsPieton.terminus_attend_marche(principal):
		return
	if sortir():
		Voix.dire("Marchez le long de la rame jusqu'à la cabine arrière, à %d mètres, puis touchez Entrer en cabine." % int(session.trajet.longueur_train), 1, "terminus")
	else:
		t.set("marche_automatique", true)
		t.set("attente", Terminus.DUREE_MARCHE)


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
	var ligne_bandeau := ReglesPieton.phrase_lieu(pieton).trim_suffix(".") + " · " + ReglesPieton.phrase_cabine(pieton).trim_suffix(".")
	if activites.pause.actif:
		ligne_bandeau = activites.pause.bandeau() + " · " + ligne_bandeau
	ecran.bandeau.montrer(ligne_bandeau)
	session.set_meta("pieton_etat", {"pieton": true, "pieton_lieu": pieton.lieu, "courant_coupe": courant.coupe,
		"cabine_distance": roundi(d), "cabine_direction": ReglesPieton.phrase_cabine(pieton),
		"pieton_assis": pieton.assis, "lampe": activites.lampe, "retard_pieton_s": roundi(activites.retard.retard_s),
		"pause_restant_s": roundi(activites.pause.restant) if activites.pause.actif else -1,
		"voyageurs_quai": voyageurs.vq.agents.size(), "niche": dangers.dans_niche})


func _sur_lieu(lieu: String) -> void:
	if dehors:
		Voix.dire(ReglesPieton.phrase_lieu(pieton), 1, "lieu")
	if lieu == "escalier":
		Voix.dire("Escalier : les marches montent.", 1, "escalier")


# ---------- Aide, dangers, accident ----------

func aide() -> void:
	Voix.dire(ReglesPieton.phrase_aide(pieton, courant.coupe), 1, "conseil")


func _pause() -> void:
	if principal.has_method("_sur_pause_demandee"):
		principal.call("_sur_pause_demandee")
