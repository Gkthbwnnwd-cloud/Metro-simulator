class_name BranchementTerminus
extends Node
## Branche le terminus (core/terminus.gd), les aiguilles motorisées (signaling/aiguilles.gd),
## leurs lames animées (world/voie/aiguillages.gd), l'itinéraire réel de la rame
## (core/terminus_itineraire.gd : contre-voie, voie déviée), les boîtiers de manœuvre à main
## (game/pieton/levier_aiguille.gd, game/manoeuvre_levier.gd, game/manoeuvre_ecran.gd), le
## mode Garage et dépôt (game/manoeuvre_depot.gd) et les boutons contextuels du terminus
## (ui/driving/boutons_contextuels.gd). Mis à jour à chaque pas physique, après la session et
## le trafic. Contrat : docs/contrats/trafic.md, § Terminus et § Aiguilles.
##
## Commande des aiguilles (décision du joueur du 05/12/2026) :
## - BOUTON JAUNE « Aiguille » du pupitre : agit tout de suite à l'appui (commande à distance,
##   comme le poste du PCC) : met l'aiguille devant dans la position prévue par l'itinéraire,
##   sinon la bascule ; voix courte, bruit du moteur et des lames, lames animées ; aucun écran
##   bloquant. Appui long : dit l'état de l'aiguille ;
## - RADIO : si une aiguille devant n'est pas en position, l'appel du PCC la demande aussi ;
## - à pied, au LEVIER : manœuvre de secours sur place, courant coupé (ManoeuvreLevier).
##
## Utilisation (game/main.gd, à la fin de _creer_session, après le trafic) :
##   terminus = BranchementTerminus.new()
##   add_child(terminus)
##   terminus.brancher(session, audio, monde, ecran, trajets, trafic, self)

## Passage d'une aiguille par la rame du joueur (pour le son : agent SON) :
## {id, element "pointe" | "coeur", en_pointe, deviee, talonnee, non_controlee, pk, type, vers,
##  vitesse_kmh}. Aussi émis par session.evenement("aiguille_passage", evt).
signal passage_aiguille(evt: Dictionary)

const DISTANCE_LAMES := 400.0 # m : lames animées seulement près du train
const DISTANCE_DEPART := 150.0 # m : bretelle de sortie cherchée au changement de sens
const DISTANCE_LEVIER := 2.5 # m : le conducteur à pied atteint le levier
const DISTANCE_ANNONCE_LEVIER := 12.0 # m : « levier à N mètres »
const DISTANCE_SORTIE := 80.0 # m : arrêté près d'une aiguille, on peut descendre la manœuvrer
const VITESSE_DEVIEE_KMH := 30.0 # au-delà, faute (voie déviée et contre-voie : estimé)

var session: SessionConduite
var terminus: Terminus
var aiguilles: Aiguilles
var boutons: BoutonsContextuels
var audio: AudioDirector
var monde: Monde
var hote: Node # game/main.gd (trajet_id, options_depart mis à jour au changement de sens)
var trafic_branchement: Node
var signalisation: Signalisation
var ecran_conduite: EcranConduite = null
var depot: ManoeuvreDepot = null # mode Garage et dépôt (trajet avec « manoeuvre »)
## Position voulue pour l'itinéraire du joueur : id d'aiguille → "deviee" (sinon normale).
var voulu: Dictionary = {}
var manoeuvre: ManoeuvreLevier = null # manœuvre à la main en cours
var ecran_manoeuvre: ManoeuvreEcran = null
var leviers: Array[Dictionary] = [] # [{id, noeud (LevierAiguille ou null), pk, x}]
var levier_proche: Dictionary = {} # levier à portée du conducteur à pied ({} sinon)
var _lames: Array = [] # [{aiguille: id, noeud: LamesAiguille, pk}]
var _pk_prec := NAN
var _affiche := ""
var _aiguilles_dites: Dictionary = {}
var _demandees: Dictionary = {} # id → vrai : itinéraire demandé au PCC par le joueur
var _autorisees: Dictionary = {} # id → vrai : passage autorisé par le PCC
var _a_renormaliser: Dictionary = {} # id → pk au-delà duquel la queue a dégagé l'aiguille
var _levier_annonce := ""
var _par_radio: Dictionary = {} # id → vrai : demandée par la radio (réponse du PCC)
var _t := 0.0
var _sons_levier: Dictionary = {}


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
	signalisation = p_trafic.get("signalisation") if p_trafic != null else null
	aiguilles = Aiguilles.depuis_ligne(ligne, signalisation)
	aiguilles.position_changee.connect(_sur_aiguille)
	if session.trajet.itineraire == null:
		session.trajet.itineraire = ItineraireVoie.creer(session.trajet.sens, ligne.entraxe)
	var reg: Node = get_node_or_null("/root/Reglages") if is_inside_tree() else null
	if reg != null:
		terminus.mode = str(reg.call("get_val", "retournement_nation"))
		reg.connect("change", _sur_reglages)
	if ecran != null:
		boutons = BoutonsContextuels.new()
		boutons.attacher(ecran)
		boutons.action.connect(executer)
		ecran_conduite = ecran
		# Bouton jaune fixe « Aiguille » : appui court = agir tout de suite, appui long = état.
		ecran.aiguille_demandee.connect(bouton_aiguille)
		ecran.aiguille_confirmee.connect(confirmer_aiguille)
	# La commande des aiguilles depuis la cabine passe par la radio (bouton Radio).
	if session.radio != null and "intercepteur_appel" in session.radio:
		var avant: Callable = session.radio.get("intercepteur_appel")
		session.radio.set("intercepteur_appel", func() -> bool:
			if appel_radio():
				return true
			return avant.is_valid() and bool(avant.call()))
	var wb: Node = get_node_or_null("/root/WebBridge") if is_inside_tree() else null
	if wb != null and wb.has_signal("commande"):
		wb.connect("commande", _sur_commande)
	_creer_lames()
	_creer_leviers()
	var def: Dictionary = trajets.get(session.trajet.id, {})
	if def.has("manoeuvre"):
		depot = ManoeuvreDepot.new(self, def["manoeuvre"])
		depot.commencer()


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
		if ecran_manoeuvre != null:
			ecran_manoeuvre.montrer(false)
		return
	_t += delta
	if not session.en_pause:
		terminus.avancer(delta)
		aiguilles.avancer(delta)
		if manoeuvre != null:
			manoeuvre.avancer(delta)
		_surveiller_passage()
		_renormaliser()
		if depot != null:
			depot.avancer(delta)
	_animer_lames()
	_surveiller_levier()
	_maj_boutons()
	session.set_meta("aiguille_proche", aiguille_proche_arretee())
	session.set_meta("itineraire_trace", not _autorisees.is_empty())


## Actions des boutons contextuels et des commandes externes : "terminus" (étape suivante),
## "terminer" (fin du service), "aiguille" (demander l'itinéraire au PCC), "levier"
## (manœuvre à la main, à pied).
func executer(id: String) -> void:
	match id:
		"terminus":
			terminus.action()
		"terminer":
			terminus.terminer()
		"aiguille":
			bouton_aiguille()
		"confirmer_aiguille":
			confirmer_aiguille()
		"levier":
			bouton_levier()


## Commande de la page (couche VoiceOver) : {"type":"conduite","action":"terminus"|
## "terminer_service"|"demander_aiguille"|"manoeuvrer_aiguille"}.
func _sur_commande(c: Dictionary) -> void:
	if str(c.get("type", "")) != "conduite":
		return
	match str(c.get("action", "")):
		"terminus", "changer_cabine", "changer_sens":
			executer("terminus")
		"terminer_service":
			executer("terminer")
		"demander_aiguille":
			executer("aiguille")
		"confirmer_aiguille":
			executer("confirmer_aiguille")
		"manoeuvrer_aiguille":
			executer("levier")


func _pk_tete() -> float:
	return session.trajet.pk_de_r(session.dyn.position)


func itineraire() -> ItineraireVoie:
	return session.trajet.itineraire


## Voie sous la tête de la rame (contre-voie comprise).
func voie_joueur() -> int:
	var it := itineraire()
	return it.voie_a(_pk_tete()) if it != null else Aiguilles.voie_du_sens(session.trajet.sens)


## Aiguille devant la rame, sur sa voie réelle (copie + distance + point), ou {}.
func aiguille_devant_joueur(horizon: float = -1.0) -> Dictionary:
	if horizon < 0.0:
		horizon = depot.horizon if depot != null else Aiguilles.DISTANCE_DEVANT
	var it := itineraire()
	if it != null and it.hors_ligne(_pk_tete()):
		return {}
	return aiguilles.aiguille_devant(session.trajet.sens, _pk_tete(), horizon, voie_joueur())


## Position que doit avoir l'aiguille pour l'itinéraire du joueur.
func position_voulue(id: String) -> String:
	return str(voulu.get(id, "normale"))


## Vrai si l'aiguille est contrôlée dans la position voulue pour le joueur.
func en_position(a: Dictionary) -> bool:
	return Aiguilles.controlee(a) and str(a["position"]) == position_voulue(str(a["id"]))


# ---------- Commande depuis la cabine : la radio ----------

## Bouton Radio (RadioPcc.intercepteur_appel) : si une aiguille est devant, le conducteur
## demande l'itinéraire au PCC. Vrai si l'appel est pris en charge ici.
func appel_radio() -> bool:
	var a := aiguille_devant_joueur()
	if a.is_empty():
		return false
	if en_position(a) and not voulu.has(a["id"]) and not _demandees.has(a["id"]):
		return false # aiguille normale, rien de spécial : appel ordinaire du PCC
	demander_aiguille()
	return true


## Demande de l'itinéraire au PCC pour l'aiguille devant (position voulue).
func demander_aiguille() -> void:
	var a := aiguille_devant_joueur()
	if a.is_empty():
		session.dire("Aucune aiguille devant vous.", SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	var id := str(a["id"])
	var voulue := position_voulue(id)
	session.son.emit("radio_bip")
	var ou := "vers %s" % Aiguilles.destination(a) if voulue == "deviee" else "en voie principale"
	session.dire("PCC, ici le conducteur, arrêté devant %s. Je demande l'itinéraire %s." % [Aiguilles.nom_parle(a), ou], Terminus.PRIO_PCC, "radio")
	_demandees[id] = true
	_par_radio[id] = true
	if en_position(a):
		_autoriser(id)
		return
	var r := aiguilles.demander(id, voulue, session.dyn.est_arrete())
	session.dire(str(r["texte"]), Terminus.PRIO_PCC, "radio")
	if not bool(r["ok"]) and not session.dyn.est_arrete():
		_demandees.erase(id)


static func majuscule(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


# ---------- Bouton jaune « Aiguille » du pupitre ----------

const DISTANCE_SOUS_TRAIN := 25.0 # m : en marche, plus près, l'aiguille est enclenchée (refus)

## État du bouton jaune pour l'aiguille devant (ReglesCommandes.ETATS_AIGUILLE) : aucune,
## devier, remettre, manoeuvre, locale.
func etat_aiguille_devant() -> String:
	var a := aiguille_devant_joueur()
	if a.is_empty():
		return "aucune"
	if Aiguilles.en_mouvement(a):
		return "manoeuvre"
	if str(a.get("commande", "pcc")) == "locale":
		return "locale"
	return "remettre" if str(a["position"]) == "deviee" else "devier"


## Position que prendra l'aiguille à l'appui : celle de l'itinéraire prévu si elle n'y est pas,
## sinon l'autre (bascule).
func cible_bouton(a: Dictionary) -> String:
	var id := str(a["id"])
	if voulu.has(id) and str(a["position"]) != position_voulue(id):
		return position_voulue(id)
	return "normale" if str(a["position"]) == "deviee" else "deviee"


## Bouton jaune, appui court : agit tout de suite sur l'aiguille devant.
func bouton_aiguille() -> void:
	var a := aiguille_devant_joueur()
	if a.is_empty():
		session.dire("Aucune aiguille devant vous.", SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	var id := str(a["id"])
	if Aiguilles.en_mouvement(a):
		session.dire("Aiguille %s en mouvement." % id, SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	if str(a.get("commande", "pcc")) == "locale":
		session.dire("Aiguille %s en commande locale : manœuvre à pied en cours." % id, SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	if not session.dyn.est_arrete() and float(a["distance"]) < DISTANCE_SOUS_TRAIN:
		session.dire("Trop près : aiguille %s enclenchée. Arrêtez-vous d'abord." % id, SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	var cible := cible_bouton(a)
	if cible == "deviee":
		voulu[id] = "deviee"
	else:
		voulu.erase(id)
	_demandees[id] = true
	_autorisees.erase(id)
	aiguilles.demander(id, cible, true)
	var suite := ""
	if cible == "deviee":
		suite = ", vers %s" % Aiguilles.destination(a)
		if str(a["type"]) != "bretelle" and depot == null:
			suite += ". Attention : elle quitte la ligne"
	session.dire("Aiguille %s : position %s%s." % [id, Aiguilles.nom_position(cible), suite], SessionConduite.PRIO_GUIDAGE, "aiguille")


## Bouton jaune, appui long : état de l'aiguille devant (rien ne bouge).
func confirmer_aiguille() -> void:
	var a := aiguille_devant_joueur()
	if a.is_empty():
		session.dire("Aucune aiguille devant vous.", SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	var id := str(a["id"])
	var etat := "en mouvement" if Aiguilles.en_mouvement(a) else ("contrôlée" if Aiguilles.controlee(a) else "non contrôlée")
	var ou := " vers %s" % Aiguilles.destination(a) if str(a["position"]) == "deviee" else ""
	session.dire("Aiguille %s à %d mètres : position %s%s, %s." % [id, roundi(float(a["distance"])), Aiguilles.nom_position(str(a["position"])), ou, etat], SessionConduite.PRIO_GUIDAGE, "aiguille")


func _maj_bouton_jaune() -> void:
	if ecran_conduite == null:
		return
	var e := etat_aiguille_devant()
	if e != ecran_conduite.etat_aiguille:
		ecran_conduite.regler_aiguille(e)


## Itinéraire tracé : le signal fermé qui protège l'aiguille déviée devient franchissable une
## fois (signal de manœuvre). court : voix brève (bouton jaune), sinon message du PCC.
func _autoriser(id: String, court: bool = false) -> void:
	_autorisees[id] = true
	var a := aiguilles.aiguille(id)
	var p := Aiguilles.nom_position(str(a.get("position", "normale")))
	var sig: Dictionary = {}
	if signalisation != null and (str(a.get("position", "")) == "deviee" or itineraire().contre_voie(_pk_tete())):
		sig = signalisation.signal_ferme_devant(session.trajet.sens, _pk_tete(), 250.0)
	if not sig.is_empty():
		signalisation.autoriser_franchissement(str(sig["id"]))
	if court:
		var t := "Aiguille %s %s, contrôlée." % [id, p]
		if not sig.is_empty():
			t += " Signal de manœuvre : passez à trente au plus."
		session.dire(t, SessionConduite.PRIO_GUIDAGE, "aiguille")
		return
	var texte := "PCC : itinéraire tracé. %s est contrôlée en position %s." % [majuscule(Aiguilles.nom_parle(a)), p]
	if not sig.is_empty():
		texte += " Je vous autorise à franchir le signal fermé %s, en manœuvre." % str(sig["id"])
	if str(a.get("position", "")) == "deviee" or itineraire().contre_voie(_pk_tete()):
		texte += " Trente kilomètres heure au plus sur l'aiguille."
	else:
		texte += " Partez au signal."
	session.dire(texte, Terminus.PRIO_PCC, "radio")


func _sur_aiguille(id: String, position: String) -> void:
	var a := aiguilles.aiguille(id)
	if position == "manoeuvre":
		if str(a.get("commande", "pcc")) == "pcc":
			session.son.emit("chuintement_air") # moteur d'aiguille (son du joueur : levier)
			_jouer_levier("moteur_aiguille", a)
		return
	if not _demandees.has(id) or not Aiguilles.controlee(a):
		return
	session.son.emit("joint_rail") # claquement des lames qui se verrouillent
	_jouer_levier("verrou_aiguille", a)
	if position == position_voulue(id):
		_autoriser(id, not _par_radio.has(id))
	_par_radio.erase(id)


# ---------- Passage de la rame sur les aiguilles ----------

## Itinéraire réel (voie déviée prise en pointe), sons de passage (pointe, cœur), fautes
## (talonnage, aiguille non contrôlée, vitesse sur la voie déviée, mauvais itinéraire).
func _surveiller_passage() -> void:
	var pk := _pk_tete()
	if is_nan(_pk_prec) or absf(pk - _pk_prec) > 30.0:
		_pk_prec = pk
		return
	var it := itineraire()
	var plan: PlanLigne = monde.plan if monde != null else null
	var ecart := Callable()
	if plan != null:
		ecart = func(pk_fin: float, x0: float, vers: float) -> float: return Aiguillages.ecart_devie(plan, pk_fin, x0, vers)
	var contre_avant := it.contre_voie(_pk_prec)
	for evt in it.passage(aiguilles, _pk_prec, pk, ecart):
		evt["vitesse_kmh"] = session.vitesse_kmh()
		_passage(evt, contre_avant)
	_pk_prec = pk
	if depot != null:
		depot.verifier_service(it, pk)
	elif it.hors_ligne(pk) and it.parcouru_service(pk) >= it.longueur_service() * 0.55:
		_sortie_de_ligne()


func _passage(evt: Dictionary, contre_avant: bool) -> void:
	var id := str(evt["id"])
	if audio != null:
		audio.jouer("joint_rail")
	passage_aiguille.emit(evt)
	session.evenement.emit("aiguille_passage", evt)
	var v := session.vitesse_kmh()
	if bool(evt["talonnee"]):
		# Conduite libre : pas de freinage automatique ni de déraillement. Aiguille
		# abordée mal placée : talonnée (faute au bilan), avec un choc au-delà du pas.
		if v > Consequences.VITESSE_TALONNAGE_KMH:
			session.son.emit("choc")
			session.consequences.faute("aiguille_talonnee", "Aiguille %s talonnée à %d kilomètres heure : elle n'était pas en position. Il fallait s'arrêter au signal fermé et demander l'aiguille." % [id, int(v)])
		else:
			session.consequences.faute("aiguille_mal_placee", "Aiguille %s talonnée : elle n'était pas en position." % id)
		return
	if str(evt["element"]) != "pointe" or not bool(evt["en_pointe"]):
		return
	if bool(evt["non_controlee"]):
		session.son.emit("choc")
		session.consequences.faute("aiguille_en_manoeuvre", "Aiguille %s abordée alors qu'elle n'était pas contrôlée : lames en mouvement ou déverrouillées. Danger de déraillement." % id)
	if bool(evt["deviee"]):
		if v > VITESSE_DEVIEE_KMH:
			session.consequences.faute("aiguille_deviee_vite", "Voie déviée prise à %d kilomètres heure : trente au plus." % int(v))
		var a := aiguilles.aiguille(id)
		var vers := "vous passez sur l'autre voie." if str(evt["type"]) == "bretelle" else "vous quittez la ligne vers %s." % Aiguilles.destination(a)
		session.dire("Aiguille %s déviée : %s" % [id, vers], SessionConduite.PRIO_GUIDAGE, "aiguille")
		_a_renormaliser[id] = _pk_fin_aiguille(a)
	elif (position_voulue(id) == "deviee" or contre_avant) and not bool(evt["deviee"]):
		session.consequences.faute("itineraire_errone", "Aiguille %s en position normale : ce n'était pas votre itinéraire." % id)
		if contre_avant:
			session.son.emit("alerte")
			session.dire("PCC : arrêtez-vous immédiatement ! Vous continuez à contre-voie : l'aiguille %s n'était pas déviée." % id, SessionConduite.PRIO_SECURITE, "radio")
	voulu.erase(id)
	_demandees.erase(id)
	_autorisees.erase(id)


## PK au-delà duquel une rame qui a pris l'aiguille l'a dégagée (dans le sens de marche).
func _pk_fin_aiguille(a: Dictionary) -> float:
	var s := session.trajet.sens
	var m := -INF
	for p in a["points"]:
		m = maxf(m, float(p["pk"]) * s)
		m = maxf(m, float(p["pk_coeur"]) * s)
	return m * s


## Queue de la rame au-delà de l'aiguille : le PCC la remet en position normale (motorisée).
func _renormaliser() -> void:
	if _a_renormaliser.is_empty():
		return
	var s := session.trajet.sens
	var queue := (_pk_tete() - s * session.trajet.longueur_train) * s
	for id in _a_renormaliser.keys():
		if queue > float(_a_renormaliser[id]) * s + 2.0:
			_a_renormaliser.erase(id)
			var a := aiguilles.aiguille(str(id))
			if not a.is_empty() and str(a["position"]) != "normale" and Aiguilles.controlee(a):
				aiguilles.demander(str(id), "normale", true)
				session.dire("PCC : rame dégagée, je remets l'aiguille %s en position normale." % id, Terminus.PRIO_PCC, "radio")


## Service normal : rame entrée sur une voie de service sans itinéraire prévu → fin du service.
func _sortie_de_ligne() -> void:
	session.consequences.faute("itineraire_errone", "Vous êtes entré sur une voie de service sans y être attendu.")
	session.dire("PCC : arrêtez-vous. Vous avez quitté la ligne par une voie de service. Fin du service ; la rame sera ramenée par un autre conducteur.", Terminus.PRIO_PCC, "radio")
	session.dyn.vitesse = 0.0
	session.terminer(true)


# ---------- Manœuvre à la main, à pied ----------

func _pieton() -> Node:
	return hote.get("pieton") if hote != null and "pieton" in hote else null


## Vrai si la rame est arrêtée à moins de DISTANCE_SORTIE m d'une aiguille (devant ou
## derrière) : le conducteur peut descendre la manœuvrer (ReglesCommandes.raison_sortie).
func aiguille_proche_arretee() -> bool:
	if not session.dyn.est_arrete():
		return false
	var pk := _pk_tete()
	for l in leviers:
		if absf(float(l["pk"]) - pk) < DISTANCE_SORTIE:
			return true
	return false


## Leviers (un par point d'aiguille : la bretelle en a un à chaque bout).
func _creer_leviers() -> void:
	var ligne := session.trajet.ligne
	var conteneur: Node3D = null
	if monde != null:
		conteneur = Node3D.new()
		conteneur.name = "LeviersAiguilles"
		add_child(conteneur)
	for a in aiguilles.liste:
		for p in a["points"]:
			var pl := LevierAiguille.place(ligne.entraxe, p)
			var n: LevierAiguille = null
			if conteneur != null:
				n = LevierAiguille.creer(ligne, p, str(a["id"]))
				conteneur.add_child(n)
			leviers.append({"id": a["id"], "noeud": n, "pk": pl.x, "x": pl.y})
	if monde != null and is_inside_tree():
		var calque := CanvasLayer.new()
		calque.layer = 3 # au-dessus de l'écran à pied (calque 2)
		add_child(calque)
		ecran_manoeuvre = ManoeuvreEcran.new()
		calque.add_child(ecran_manoeuvre)
		ecran_manoeuvre.appuye.connect(bouton_levier)


## Levier le plus proche du point (pk, x) du conducteur à pied, à moins de `portee` m.
func levier_pres(pk: float, x: float, portee: float = DISTANCE_LEVIER) -> Dictionary:
	var meilleur: Dictionary = {}
	var d_min := portee
	for l in leviers:
		var d := Vector2(float(l["pk"]) - pk, float(l["x"]) - x).length()
		if d <= d_min:
			d_min = d
			meilleur = l.duplicate()
			meilleur["distance"] = d
	return meilleur


func _surveiller_levier() -> void:
	var p := _pieton()
	var dehors := p != null and bool(p.get("dehors"))
	var proche: Dictionary = {}
	if dehors:
		var c: Variant = p.get("pieton")
		var pk := float((c as Object).get("pk"))
		var x := float((c as Object).get("x"))
		proche = levier_pres(pk, x)
		var annonce := levier_pres(pk, x, DISTANCE_ANNONCE_LEVIER)
		if not annonce.is_empty() and str(annonce["id"]) != _levier_annonce and proche.is_empty():
			_levier_annonce = str(annonce["id"])
			Voix.dire("Levier de manœuvre de l'aiguille %s à %d mètres, au bord de la voie." % [annonce["id"], maxi(1, roundi(float(annonce["distance"])))], 1, "levier")
	levier_proche = proche
	if not proche.is_empty() and (manoeuvre == null or manoeuvre.id != str(proche["id"])):
		_nouvelle_manoeuvre(str(proche["id"]))
		Voix.dire("Vous êtes devant le levier de l'aiguille %s. %s Touchez le gros bouton jaune, en bas au milieu : %s." % [proche["id"], manoeuvre.phrase_voyant(), manoeuvre.mot()], 1, "levier")
	if ecran_manoeuvre != null:
		var montrer := not proche.is_empty() and manoeuvre != null
		ecran_manoeuvre.montrer(montrer, manoeuvre.mot() if montrer else "", manoeuvre.libelle() if montrer else "")
	session.set_meta("levier_aiguille", {"id": str(proche.get("id", "")), "etape": manoeuvre.etape if manoeuvre != null and not proche.is_empty() else ""})


func _nouvelle_manoeuvre(id: String) -> void:
	var a := aiguilles.aiguille(id)
	manoeuvre = ManoeuvreLevier.new(aiguilles, id, position_voulue(id) if voulu.has(id) else "")
	manoeuvre.dire.connect(func(t: String, prio: int, cle: String) -> void: session.dire(t, prio, cle))
	manoeuvre.son.connect(func(n: String) -> void: _son_manoeuvre(n, a))
	manoeuvre.courant_coupe = func() -> bool:
		var p := _pieton()
		var c: Variant = p.get("courant") if p != null else null
		return c == null or bool((c as Object).get("coupe"))
	manoeuvre.etape_changee.connect(func(e: String) -> void:
		if e == "fini":
			_demandees[id] = true
			if position_voulue(id) == str(aiguilles.aiguille(id)["position"]):
				_autorisees[id] = true
				if signalisation != null:
					var sig := signalisation.signal_ferme_devant(session.trajet.sens, _pk_tete(), 250.0)
					if not sig.is_empty():
						signalisation.autoriser_franchissement(str(sig["id"]))
		if depot != null:
			depot.sur_etape_levier(id, e))


## Gros bouton jaune de l'écran à pied (ou commande VoiceOver « manoeuvrer_aiguille »).
func bouton_levier() -> void:
	if levier_proche.is_empty() or manoeuvre == null:
		Voix.dire("Aucun levier d'aiguille à portée. Marchez jusqu'au boîtier jaune et noir, au bord de la voie, près de l'aiguille.", 1, "levier")
		return
	session.son.emit("bouton")
	if manoeuvre.termine():
		_nouvelle_manoeuvre(manoeuvre.id)
	manoeuvre.action()


func _son_manoeuvre(nom: String, a: Dictionary) -> void:
	if nom == "radio_bip" or nom == "bouton":
		session.son.emit(nom)
		return
	_jouer_levier(nom, a)


## Sons du levier, du verrou et des lames (audio/sons/aiguilles/, recréés par
## tools/audio_synth/sons_levier_aiguille.py), placés au boîtier.
func _jouer_levier(nom: String, a: Dictionary) -> void:
	if not is_inside_tree():
		return
	var chemin := "res://audio/sons/aiguilles/%s.wav" % nom
	if not _sons_levier.has(nom):
		_sons_levier[nom] = load(chemin) if ResourceLoader.exists(chemin) else null
	var flux: AudioStream = _sons_levier[nom]
	if flux == null:
		session.son.emit("joint_rail")
		return
	var lecteur := AudioStreamPlayer3D.new()
	lecteur.stream = flux
	lecteur.unit_size = 6.0
	lecteur.max_distance = 120.0
	add_child(lecteur)
	var pos := Vector3.ZERO
	for l in leviers:
		if str(l["id"]) == str(a.get("id", "")) and l["noeud"] != null:
			pos = (l["noeud"] as Node3D).global_position
			if not levier_proche.is_empty() and str(levier_proche["id"]) == str(l["id"]):
				break
	lecteur.global_position = pos
	lecteur.finished.connect(lecteur.queue_free)
	lecteur.play()


# ---------- Écran de conduite ----------

func _maj_boutons() -> void:
	if boutons == null:
		return
	var voulu_b := ""
	if terminus.actif():
		voulu_b = "terminus|" + terminus.libelle()
	else:
		var a := aiguille_devant_joueur()
		if not a.is_empty() and not en_position(a) and not Aiguilles.en_mouvement(a):
			if not _aiguilles_dites.has(a["id"]):
				_aiguilles_dites[a["id"]] = true
				var quoi := "pas en position pour votre itinéraire" if voulu.has(a["id"]) or str(a["position"]) != "normale" else "pas contrôlée"
				session.dire("%s devant vous, %s. Touchez le bouton jaune Aiguille, à droite." % [majuscule(Aiguilles.nom_parle(a)), quoi], SessionConduite.PRIO_GUIDAGE, "aiguille")
		elif not a.is_empty() and en_position(a):
			_aiguilles_dites.erase(a["id"])
	_maj_bouton_jaune()
	if voulu_b == _affiche:
		return
	_affiche = voulu_b
	if voulu_b.begins_with("terminus|"):
		boutons.montrer("terminus", terminus.libelle(), "terminer", "Terminer")
	else:
		boutons.cacher()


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
## dégagé du quai de départ. La rame est toujours sur la même voie : si une bretelle est
## devant elle (Place d'Italie, Corvisart), elle part à contre-voie et doit la prendre en
## position déviée pour rejoindre sa voie ; sinon (Nation, Denfert-Rochereau : pas de
## bretelle devant dans les données), elle est remise sur la voie de son sens (simplification).
func _sur_trajet_inverse(t: Trajet) -> void:
	_pk_prec = NAN
	_aiguilles_dites.clear()
	_demandees.clear()
	_autorisees.clear()
	voulu.clear()
	preparer_depart_inverse(t)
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


## Itinéraire du départ après le changement de cabine (testable sans monde).
func preparer_depart_inverse(t: Trajet) -> void:
	var ancienne := Aiguilles.voie_du_sens(-t.sens)
	var pk := t.pk_de_r(0.0)
	var a := aiguilles.aiguille_devant(t.sens, pk, DISTANCE_DEPART, ancienne)
	var pt: Dictionary = (a["points"] as Array)[int(a["point"])] if not a.is_empty() else {}
	if a.is_empty() or str(a["type"]) != "bretelle" or (float(pt["pk_coeur"]) - float(pt["pk"])) * t.sens <= 0.0:
		t.itineraire = ItineraireVoie.creer(t.sens, t.ligne.entraxe)
		return
	t.itineraire = ItineraireVoie.creer(t.sens, t.ligne.entraxe, ancienne)
	var id := str(a["id"])
	voulu[id] = "deviee"
	if not t.arrets.is_empty():
		t.arrets[0]["cote"] = ItineraireVoie.cote_quai(t.arrets[0]["station"], ancienne, t.sens)
	session.dire("Vous repartez à contre-voie, sur la voie %d. La bretelle %s, à %d mètres, doit être déviée pour vous ramener sur votre voie : touchez le bouton jaune Aiguille. Ou manœuvrez-la à pied, au levier." % [ancienne, id, roundi(float(a["distance"]))], SessionConduite.PRIO_GUIDAGE, "aiguille")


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
	if _lames.is_empty() and leviers.is_empty():
		return
	var pk := _pk_tete()
	var p := _pieton()
	if p != null and bool(p.get("dehors")):
		pk = float((p.get("pieton") as Object).get("pk"))
	var dev := {}
	var etats := {}
	for e in aiguilles.liste_affichage():
		dev[e["id"]] = float(e["deviation"])
	for a in aiguilles.liste:
		etats[a["id"]] = LevierAiguille.etat_de(a)
	for l in _lames:
		var n: Aiguillages.LamesAiguille = l["noeud"]
		n.visible = absf(float(l["pk"]) - pk) < DISTANCE_LAMES
		if n.visible:
			n.regler(float(dev.get(l["aiguille"], 0.0)))
	for l in leviers:
		var nl: LevierAiguille = l["noeud"]
		if nl == null:
			continue
		nl.visible = absf(float(l["pk"]) - pk) < DISTANCE_LAMES
		if nl.visible:
			nl.regler(float(dev.get(l["id"], 0.0)), str(etats.get(l["id"], "controlee")), _t)


func _sur_reglages(v: Dictionary) -> void:
	terminus.mode = str(v.get("retournement_nation", terminus.mode))
