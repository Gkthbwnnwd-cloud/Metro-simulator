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
var personnage := PersonnagePieton.new()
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
## Transition fluide cabine ↔ quai : la caméra glisse en continu de la place du conducteur,
## par la porte de cabine, jusque derrière le personnage (et l'inverse au retour), sans
## coupure ni saut. Le personnage descend la marche / remonte. Marche bloquée pendant ce temps.
const DUREE_SORTIE := 0.85
const DUREE_ENTREE := 0.7
var transition := 0.0 # s restantes de la descente animée (sortie)
var retour := 0.0 # s restantes du glissement vers la cabine (entrée)
var _tf_cabine := Transform3D()
var _tf_depart_retour := Transform3D()
var _porte_vue := Vector3.ZERO # point de passage de la caméra, devant la porte de cabine
var _pieds_porte := Vector3.ZERO
var _pieds_retour := Vector3.ZERO
var _retour_arriere := false
var _voile := ColorRect.new() # réservé (aucun fondu au noir : demande du joueur)
var _sortie_apres_coupure := false # sortie demandée en ligne : descendre à la coupure
static var _consigne_dite := false # l'explication du joystick n'est dite qu'une fois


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
	monde.add_child(personnage)
	personnage.visible = false
	monde.add_child(rame)
	rame.visible = false
	_voile.color = Color(0, 0, 0, 0)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_calque.layer = 2
	_calque.add_child(ecran)
	_calque.add_child(_voile)
	add_child(_calque)
	ecran.visible = false
	ecran.vue_demandee.connect(basculer_vue)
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
	voyageurs.pos_pieton = func() -> Vector2: return Vector2(pieton.pk, pieton.x) if dehors else Vector2(NAN, NAN)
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
		# En ligne, sans quai : une seule action quand même — la coupure du courant est
		# demandée au PCC et l'on descend dès qu'elle est confirmée (750 V : vraie règle).
		if not courant.en_attente():
			bouton_courant()
		_sortie_apres_coupure = true
		Voix.dire("Pas de quai ici : coupure du courant demandée au PCC. Vous descendrez sur la voie dès qu'elle sera confirmée.", 1, "pieton")
		return false
	_sortie_apres_coupure = false
	point_sauvegarde = session.vers_dict()
	var cab := monde.camera_cabine()
	_tf_cabine = cab.global_transform if cab != null and cab.is_inside_tree() else Transform3D()
	pieton.placer(float(p["pk"]), float(p["x"]), false, session.trajet.sens < 0)
	personnage.placer_cap(pieton.cap)
	var porte := geo.rame.porte_cabine(true, 1 if geo.rame.ecart_rame(pieton.pk, pieton.x) >= 0.0 else -1)
	_pieds_porte = geo.position_monde(porte.x, porte.y, GeometriePieton.Y_PLANCHER)
	_porte_vue = _pieds_porte + Vector3.UP * 1.55
	_placer_joystick()
	_regler_dehors(true)
	transition = DUREE_SORTIE if cab != null and cab.is_inside_tree() else 0.0
	if transition > 0.0:
		camera.global_transform = _tf_cabine # première image : exactement la vue de cabine
		_retour_arriere = false
		_vue_cabine_pendant(true)
	# La cabine est verrouillée derrière le conducteur : pas de traction sans lui.
	_cabine_active_avant = session.cabine_active
	session.cabine_active = false
	session.manip.placer(Manipulateur.NEUTRE)
	session.dyn.frein_maintien = true # serré d'office : la rame reste immobile
	sons.jouer_bruit("porte_cabine")
	get_tree().create_timer(0.7).timeout.connect(sons.jouer_bruit.bind("verrou"))
	# La descente s'entend : marchepied en tôle, puis le pied sur le quai (ou la voie).
	get_tree().create_timer(0.3).timeout.connect(sons.jouer_pas.bind("marchepied"))
	get_tree().create_timer(0.62).timeout.connect(func() -> void: _sur_pas(pieton.lieu))
	activites.debut_sortie()
	var debut := "Vous descendez sur la voie. " if bool(p["voie"]) else ReglesPieton.phrase_lieu(pieton).replace("Vous êtes sur", "Vous descendez sur") + " "
	var texte := debut + ReglesPieton.phrase_cabine(pieton)
	if not _consigne_dite:
		_consigne_dite = true
		texte += " Joystick à gauche pour marcher, au bord pour courir ; glissez le doigt ailleurs pour tourner la vue."
	Voix.dire(texte, 1, "pieton")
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
	sons.jouer_pas(sol, pieton.vitesse)


## Retour au poste de conduite (avant = vrai) ou dans la cabine arrière.
func entrer(avant: bool = true) -> void:
	if not dehors:
		return
	sons.jouer_bruit("porte_cabine")
	get_tree().create_timer(DUREE_ENTREE).timeout.connect(sons.jouer_bruit.bind("verrou"))
	get_tree().create_timer(DUREE_ENTREE * 0.45).timeout.connect(sons.jouer_pas.bind("marchepied"))
	# Glissement de la vue jusqu'à la place du conducteur, par la porte la plus proche.
	var pp := ReglesPieton.porte_proche(pieton)
	_pieds_retour = pieton.pieds()
	if not pp.is_empty():
		_pieds_porte = geo.position_monde(float(pp["pk"]), float(pp["x"]), GeometriePieton.Y_PLANCHER)
		_porte_vue = _pieds_porte + Vector3.UP * 1.55
	_tf_depart_retour = camera.global_transform if camera.is_inside_tree() else Transform3D()
	_retour_arriere = not avant
	retour = DUREE_ENTREE if camera.is_inside_tree() and camera.current and transition <= 0.0 else 0.0
	transition = 0.0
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
	personnage.visible = oui and not CameraPieton.premiere_personne
	EclairageMonde.regler_appoint(EclairageMonde.APPOINT_PIETON if oui else 0.0)
	if not oui:
		voyageurs.vue.oeil = Vector3(NAN, NAN, NAN)
	# Flâneurs immobiles du décor (world/station/voyageurs.gd, sans collision) : cachés à pied,
	# la foule animée (qui s'écarte) les remplace ; ils ne bouchent plus la vue.
	Voyageurs.montrer_flaneurs(monde, not oui)
	var cab := monde.camera_cabine() as CameraCabine
	if cab != null:
		cab.cabine.visible = not oui
	if oui:
		camera.recaler()
		camera.secousses = bool(Reglages.get_val("secousses_camera"))
		camera.make_current()
		_porte_annoncee = false
	elif cab != null and retour <= 0.0:
		cab.make_current()
	elif cab != null:
		# Retour animé : la vue à pied glisse jusqu'à la cabine (_glisser_retour).
		rame.visible = true
		personnage.visible = not CameraPieton.premiere_personne
		cab.cabine.visible = false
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
	if coupe and _sortie_apres_coupure and not dehors:
		_sortie_apres_coupure = false
		sortir.call_deferred()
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
	if transition > 0.0:
		v = Vector2.ZERO # descente de la cabine en cours
	var fait := pieton.marcher(v.y, v.x, delta)
	if auto_restant > 0.0:
		auto_restant = auto_restant - fait if fait > 0.0001 else 0.0
	camera.rames = LiaisonsPieton.rames(principal)
	_suivre_camera(fait, delta)
	dangers.surveiller(pieton, delta, LiaisonsPieton.rames(principal))
	_proximite_cabine()


## Caméra et personnage ; pendant la sortie, glissement depuis la place du conducteur.
func _suivre_camera(fait: float, delta: float) -> void:
	camera.suivre(pieton, fait, delta)
	var pieds := pieton.pieds()
	if transition > 0.0:
		transition = maxf(transition - delta, 0.0)
		var k := smoothstep(0.0, 1.0, 1.0 - transition / DUREE_SORTIE)
		if camera.is_inside_tree():
			camera.global_transform = glissement(_tf_cabine, _porte_vue, camera.global_transform, k)
		_vue_cabine_pendant(k < 0.45)
		var kp := clampf(k * 1.6, 0.0, 1.0)
		pieds = _pieds_porte.lerp(pieds, kp)
		pieds.y = lerpf(_pieds_porte.y, pieton.pieds().y, smoothstep(0.3, 1.0, kp)) # la marche, puis le quai
	personnage.poser(pieds, pieton.cap_marche if pieton.vitesse > 0.05 else personnage.cap_corps, fait, pieton.vitesse, delta)
	personnage.visible = not CameraPieton.premiere_personne and camera.distance_actuelle > CameraPieton.DISTANCE_TETE * 0.8
	if camera.is_inside_tree():
		voyageurs.vue.oeil = camera.global_position
		voyageurs.vue.vise = pieton.pieds() + Vector3.UP * 1.0


## Bouton Vue : 3e personne (personnage vu de dos, par défaut) ou 1re personne (yeux).
func basculer_vue() -> void:
	CameraPieton.premiere_personne = not CameraPieton.premiere_personne
	camera.recaler()
	ecran.regler_vue(CameraPieton.premiere_personne)
	Voix.dire("Vue à la première personne : vous voyez par vos yeux." if CameraPieton.premiere_personne
			else "Vue à la troisième personne : vous voyez votre personnage de dos.", 1, "vue")


## Position de la caméra le long du glissement cabine → porte → vue à pied (k : 0 → 1) :
## courbe qui passe par la porte à mi-chemin (Bézier quadratique), rotation interpolée.
static func glissement(depart: Transform3D, porte: Vector3, arrivee: Transform3D, k: float) -> Transform3D:
	var c := porte * 2.0 - (depart.origin + arrivee.origin) * 0.5
	var a := depart.origin.lerp(c, k)
	var b := c.lerp(arrivee.origin, k)
	var q := depart.basis.get_rotation_quaternion().slerp(arrivee.basis.get_rotation_quaternion(), k)
	return Transform3D(Basis(q), a.lerp(b, k))


## Tant que la caméra est encore dans la cabine : maquette de cabine visible, caisse de tête
## de la rame vue à pied cachée (on voit par le pare-brise, pas un mur).
func _vue_cabine_pendant(dans_cabine: bool) -> void:
	var cab := monde.camera_cabine() as CameraCabine
	if cab != null:
		cab.cabine.visible = dans_cabine
	rame.cacher_tete(dans_cabine, _retour_arriere and retour > 0.0)


## Retour en cabine : la vue à pied glisse jusqu'à la place du conducteur (même chemin, à
## l'envers), le personnage remonte par la porte ; puis la caméra de cabine prend le relais.
func _glisser_retour(delta: float) -> void:
	var cab := monde.camera_cabine() as CameraCabine
	retour = maxf(retour - delta, 0.0)
	if cab == null or not camera.is_inside_tree():
		retour = 0.0
	if retour <= 0.0:
		rame.visible = false
		rame.cacher_tete(false)
		personnage.visible = false
		if cab != null:
			cab.cabine.visible = true
			cab.make_current()
		return
	var k := smoothstep(0.0, 1.0, 1.0 - retour / DUREE_ENTREE)
	camera.global_transform = glissement(_tf_depart_retour, _porte_vue, cab.global_transform, k)
	_vue_cabine_pendant(k > 0.55)
	var pieds := _pieds_retour.lerp(_pieds_porte, clampf(k * 1.8, 0.0, 1.0))
	personnage.poser(pieds, personnage.cap_corps, 0.0, 0.0, delta)
	personnage.visible = not CameraPieton.premiere_personne and k < 0.6


func _process(delta: float) -> void:
	if retour > 0.0 and not dehors:
		_glisser_retour(delta)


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
		"voyageurs_quai": voyageurs.vq.agents.size(), "niche": dangers.dans_niche,
		"pieton_pos": [snappedf(pieton.pk, 0.01), snappedf(pieton.x, 0.01)],
		"pieton_cap": snappedf(pieton.cap, 0.01), "camera_distance": snappedf(camera.distance_actuelle, 0.01),
		"personnage_vu": personnage.is_visible_in_tree(),
		"personnage_ecart": snappedf(personnage.global_position.distance_to(pieton.pieds()), 0.01) if personnage.is_inside_tree() else -1.0,
		"camera_ecart": snappedf(camera.global_position.distance_to(pieton.pieds()), 0.01) if camera.is_inside_tree() else -1.0})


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
