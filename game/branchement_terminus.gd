class_name BranchementTerminus
extends Node
## Branche le terminus (core/terminus.gd), les aiguilles commandées (signaling/aiguilles.gd),
## leurs lames animées (world/voie/aiguillages.gd) et les boutons contextuels
## (ui/driving/boutons_contextuels.gd) sur la session en cours. Mis à jour à chaque pas
## physique, après la session et le trafic. Contrat : docs/contrats/trafic.md, § Terminus.
##
## Utilisation (game/main.gd, à la fin de _creer_session, après le trafic) :
##   terminus = BranchementTerminus.new()
##   add_child(terminus)
##   terminus.brancher(session, audio, monde, ecran, trajets, trafic, self)

const DISTANCE_LAMES := 400.0 # m : lames animées seulement près du train
const DISTANCE_DEPART := 120.0 # m : aiguille de sortie à demander au terminus

var session: SessionConduite
var terminus: Terminus
var aiguilles: Aiguilles
var boutons: BoutonsContextuels
var audio: AudioDirector
var monde: Monde
var hote: Node # game/main.gd (trajet_id, options_depart mis à jour au changement de sens)
var trafic_branchement: Node
var _lames: Array = [] # [{aiguille: id, noeud: LamesAiguille, pk}]
var _pk_prec := NAN
var _affiche := ""
var _aiguilles_dites: Dictionary = {}
var ecran_conduite: EcranConduite = null
var _demandees: Dictionary = {} # id d'aiguille → vrai : demandée au PCC par le joueur
var _confirmees: Dictionary = {} # id d'aiguille → vrai : confirmée (appui long sur le bouton jaune)
var etat_bouton := "aucune" # état du bouton jaune (ReglesCommandes.ETATS_AIGUILLE)


func _init() -> void:
	name = "BranchementTerminus"
	process_physics_priority = 11 # après BranchementTrafic (10)


func brancher(p_session: SessionConduite, p_audio: AudioDirector = null, p_monde: Monde = null,
		ecran: EcranConduite = null, trajets: Dictionary = {}, p_trafic: Node = null, p_hote: Node = null) -> void:
	session = p_session
	audio = p_audio
	monde = p_monde
	hote = p_hote
	trafic_branchement = p_trafic
	var ligne := session.trajet.ligne
	terminus = Terminus.new(session, trajets)
	terminus.boucle.configurer(_lire_json(ligne).get("boucle_nation", {}))
	terminus.marche_demandee.connect(_sur_marche)
	terminus.trajet_inverse_pret.connect(_sur_trajet_inverse)
	terminus.pupitre.connect(_sur_pupitre)
	var sig: Signalisation = p_trafic.get("signalisation") if p_trafic != null else null
	aiguilles = Aiguilles.depuis_ligne(ligne, sig)
	aiguilles.position_changee.connect(_sur_aiguille)
	var reg: Node = get_node_or_null("/root/Reglages") if is_inside_tree() else null
	if reg != null:
		terminus.mode = str(reg.call("get_val", "retournement_nation"))
		reg.connect("change", _sur_reglages)
	if ecran != null:
		boutons = BoutonsContextuels.new()
		boutons.attacher(ecran)
		boutons.action.connect(executer)
		# Bouton jaune fixe « Aiguille » : appui court = demander / commander, appui long = confirmer.
		ecran_conduite = ecran
		ecran.aiguille_demandee.connect(bouton_aiguille)
		ecran.aiguille_confirmee.connect(confirmer_aiguille)
	var wb: Node = get_node_or_null("/root/WebBridge") if is_inside_tree() else null
	if wb != null and wb.has_signal("commande"):
		wb.connect("commande", _sur_commande)
	_creer_lames()


static func _lire_json(ligne: LineData) -> Dictionary:
	var chemin := "res://data/lines/%s.json" % ligne.id
	if ligne.id == "" or not FileAccess.file_exists(chemin):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _physics_process(delta: float) -> void:
	pas(delta)


func pas(delta: float) -> void:
	if session == null or session.termine:
		if boutons != null:
			boutons.cacher()
		return
	if not session.en_pause:
		terminus.avancer(delta)
		aiguilles.avancer(delta)
		_surveiller_passage()
	_animer_lames()
	_maj_boutons()


## Actions des boutons contextuels et des commandes externes : "terminus" (étape suivante),
## "terminer" (fin du service), "aiguille" (demander l'aiguille au PCC).
func executer(id: String) -> void:
	match id:
		"terminus":
			terminus.action()
		"terminer":
			terminus.terminer()
		"aiguille":
			demander_aiguille()
		"confirmer_aiguille":
			confirmer_aiguille()


## Commande de la page (couche VoiceOver) : {"type":"conduite","action":"terminus"|
## "terminer_service"|"demander_aiguille"} (les autres actions sont pour CommandesExternes).
func _sur_commande(c: Dictionary) -> void:
	if str(c.get("type", "")) != "conduite":
		return
	match str(c.get("action", "")):
		"terminus", "changer_cabine", "changer_sens":
			executer("terminus")
		"terminer_service":
			executer("terminer")
		"demander_aiguille":
			bouton_aiguille()
		"confirmer_aiguille":
			executer("confirmer_aiguille")


func _pk_tete() -> float:
	return session.trajet.pk_de_r(session.dyn.position)


## Bouton « Demander l'aiguille » : le PCC remet l'aiguille devant en position normale.
func demander_aiguille() -> void:
	var a := aiguilles.aiguille_devant(session.trajet.sens, _pk_tete())
	if a.is_empty():
		session.dire("Aucune aiguille devant vous.", SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	session.son.emit("radio_bip")
	session.dire("PCC, ici le conducteur : je demande l'aiguille %s." % a["id"], Terminus.PRIO_PCC, "radio")
	var r := aiguilles.demander(str(a["id"]), "normale", session.dyn.est_arrete())
	session.dire(str(r["texte"]), Terminus.PRIO_PCC, "radio")
	if bool(r["ok"]):
		_demandees[a["id"]] = true
		_confirmees.erase(a["id"])


## État du bouton jaune pour l'aiguille devant : aucune, demander, manoeuvre, confirmer, confirmee.
func etat_aiguille_devant() -> String:
	var a := aiguilles.aiguille_devant(session.trajet.sens, _pk_tete())
	if a.is_empty():
		return "aucune"
	if float(a["minuterie"]) > 0.0:
		return "manoeuvre"
	if not Aiguilles.bien_placee(a):
		return "demander"
	if _confirmees.has(a["id"]):
		return "confirmee"
	if _demandees.has(a["id"]):
		return "confirmer"
	return "aucune"


## Bouton jaune, appui court : demande au PCC, ou dit l'état de l'aiguille.
func bouton_aiguille() -> void:
	var a := aiguilles.aiguille_devant(session.trajet.sens, _pk_tete())
	match etat_aiguille_devant():
		"manoeuvre":
			session.dire("Aiguille %s en manœuvre : patientez." % a["id"], SessionConduite.PRIO_GUIDAGE, "aiguille")
		"confirmer":
			session.dire("Aiguille %s en position. Gardez le doigt appuyé sur le bouton jaune pour confirmer." % a["id"], SessionConduite.PRIO_GUIDAGE, "aiguille")
		"confirmee":
			session.dire("Aiguille %s en position, confirmée. Partez au signal ouvert." % a["id"], SessionConduite.PRIO_GUIDAGE, "aiguille")
		_:
			demander_aiguille()


## Bouton jaune, appui long : le conducteur confirme au PCC l'aiguille en position.
func confirmer_aiguille() -> void:
	if etat_aiguille_devant() != "confirmer":
		session.dire("Rien à confirmer : demandez d'abord l'aiguille, puis attendez qu'elle soit en position.", SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	var a := aiguilles.aiguille_devant(session.trajet.sens, _pk_tete())
	_confirmees[a["id"]] = true
	session.son.emit("radio_bip")
	session.dire("PCC, ici le conducteur : aiguille %s en position normale, je confirme." % a["id"], Terminus.PRIO_PCC, "radio")
	session.dire("PCC : bien reçu. Partez au signal ouvert.", Terminus.PRIO_PCC, "radio")


func _sur_aiguille(id: String, position: String) -> void:
	if position == "manoeuvre":
		session.son.emit("chuintement_air")
	elif position == "normale" and session.dyn.est_arrete():
		session.son.emit("joint_rail") # claquement des lames qui se verrouillent
		var suite := " Confirmez avec un appui long sur le bouton jaune." if _demandees.has(id) else ""
		session.dire("PCC : aiguille %s en position normale, contrôlée. Attendez le signal voie libre.%s" % [id, suite], Terminus.PRIO_PCC, "radio")


## Sons de passage (pointe et cœur) ; aiguille mal placée : freinage d'urgence et erreur.
func _surveiller_passage() -> void:
	var pk := _pk_tete()
	if is_nan(_pk_prec):
		_pk_prec = pk
		return
	for f in aiguilles.franchies(session.trajet.sens, _pk_prec, pk):
		if audio != null:
			audio.jouer("joint_rail")
		if not bool(f["bien_placee"]):
			# Conduite libre : pas de freinage automatique ni de déraillement. Aiguille
			# abordée mal placée : talonnée (faute au bilan), avec un choc au-delà du pas.
			var id := str((f["aiguille"] as Dictionary)["id"])
			if session.vitesse_kmh() > Consequences.VITESSE_TALONNAGE_KMH:
				session.son.emit("choc")
				session.consequences.faute("aiguille_talonnee", "Aiguille %s talonnée à %d kilomètres heure : elle n'était pas en position. Il fallait s'arrêter au signal fermé et demander l'aiguille." % [id, int(session.vitesse_kmh())])
			else:
				session.consequences.faute("aiguille_mal_placee", "Aiguille %s talonnée : elle n'était pas en position." % id)
	_pk_prec = pk


func _maj_boutons() -> void:
	if boutons == null:
		return
	var voulu := ""
	if terminus.actif():
		voulu = "terminus|" + terminus.libelle()
	else:
		var a := aiguilles.aiguille_devant(session.trajet.sens, _pk_tete())
		if not a.is_empty() and not Aiguilles.bien_placee(a) and float(a["minuterie"]) <= 0.0:
			if not _aiguilles_dites.has(a["id"]):
				_aiguilles_dites[a["id"]] = true
				session.dire("Aiguille %s devant vous, pas en position. Arrêtez-vous, puis touchez le bouton jaune, à droite." % a["id"], SessionConduite.PRIO_GUIDAGE, "aiguille")
		elif not a.is_empty() and Aiguilles.bien_placee(a):
			_aiguilles_dites.erase(a["id"])
	_maj_bouton_jaune()
	if voulu == _affiche:
		return
	_affiche = voulu
	if voulu.begins_with("terminus|"):
		boutons.montrer("terminus", terminus.libelle(), "terminer", "Terminer")
	else:
		boutons.cacher()


## Mot et état du bouton jaune fixe de l'écran de conduite.
func _maj_bouton_jaune() -> void:
	var e := etat_aiguille_devant()
	if e == etat_bouton:
		return
	etat_bouton = e
	if ecran_conduite != null:
		ecran_conduite.regler_aiguille(e)


func _camera() -> CameraCabine:
	return monde.camera_cabine() as CameraCabine if monde != null else null


func _sur_marche(duree: float) -> void:
	var cam := _camera()
	if cam == null:
		return
	var a: Dictionary = session.trajet.arrets[session.trajet.arrets.size() - 1]
	cam.commencer_marche(duree, 1.0 if str(a.get("cote", "droite")) == "droite" else -1.0)


func _sur_pupitre(allume: bool) -> void:
	var cam := _camera()
	if cam != null:
		cam.allumer_cabine(allume)


## Nouveau trajet : monde replacé, caméra dans l'autre cabine, main.gd informé, trafic
## dégagé du quai de départ, aiguille de sortie éventuelle à demander.
func _sur_trajet_inverse(t: Trajet) -> void:
	_pk_prec = NAN
	_aiguilles_dites.clear()
	_demandees.clear()
	_confirmees.clear()
	if monde != null:
		if monde.has_method("changer_trajet"):
			monde.call("changer_trajet", t)
		else:
			monde.trajet = t
			monde.plan = PlanLigne.new(t)
			var morceaux := monde.get_node_or_null("Morceaux") as GestionnaireMorceaux
			if morceaux != null:
				morceaux.configurer(monde.plan, monde.get("_materiau"))
				morceaux.charger_autour(t.pk_de_r(0.0), Monde.RAYON_INITIAL)
		var cam := _camera()
		if cam != null and cam.en_marche():
			cam.finir_marche()
	if hote != null:
		if "trajet_id" in hote:
			hote.set("trajet_id", t.id)
		if "options_depart" in hote and hote.get("options_depart") is Dictionary:
			(hote.get("options_depart") as Dictionary)["station_depart"] = ""
	_degager_quai(t)
	var a := aiguilles.aiguille_devant(t.sens, t.pk_de_r(0.0), DISTANCE_DEPART)
	if not a.is_empty():
		aiguilles.forcer(str(a["id"]), "deviee")
		session.dire("L'aiguille de sortie %s est encore déviée par la manœuvre précédente : avant de partir, touchez le bouton jaune Aiguille, à droite." % a["id"], SessionConduite.PRIO_GUIDAGE, "aiguille")


## Retire les rames du jeu qui chevauchent la place du joueur sur sa nouvelle voie.
func _degager_quai(t: Trajet) -> void:
	if trafic_branchement == null or trafic_branchement.get("trafic") == null:
		return
	var tete := t.pk_de_r(0.0) * t.sens
	for r in (trafic_branchement.get("trafic") as Trafic).rames:
		var ar := r.pk_tete() * r.sens
		if r.sens == t.sens and ar > tete - t.longueur_train - 20.0 and ar - r.longueur < tete + 20.0:
			r.fini = true


func _creer_lames() -> void:
	if monde == null or monde.plan == null:
		return
	var conteneur := Node3D.new()
	conteneur.name = "LamesAiguilles"
	add_child(conteneur)
	var materiau: Material = monde.get("_materiau")
	for a in aiguilles.liste:
		for p in a["points"]:
			var n := Aiguillages.creer_lames(monde.plan, p, materiau)
			conteneur.add_child(n)
			_lames.append({"aiguille": a["id"], "noeud": n, "pk": float(p["pk"])})


func _animer_lames() -> void:
	if _lames.is_empty():
		return
	var pk := _pk_tete()
	var dev := {}
	for e in aiguilles.liste_affichage():
		dev[e["id"]] = float(e["deviation"])
	for l in _lames:
		var n: Aiguillages.LamesAiguille = l["noeud"]
		n.visible = absf(float(l["pk"]) - pk) < DISTANCE_LAMES
		if n.visible:
			n.regler(float(dev.get(l["aiguille"], 0.0)))


func _sur_reglages(v: Dictionary) -> void:
	terminus.mode = str(v.get("retournement_nation", terminus.mode))
