class_name SessionConduite
extends RefCounted
## Simulation d'un trajet de conduite : rame, manipulateur, portes, limite de vitesse
## (information seulement), arrêts en station (voir GestionArrets), fautes et accidents
## (voir Consequences : le jeu ne freine jamais à la place du joueur) et sauvegarde.
## Aucune dépendance aux nœuds : testable sans affichage.

## Message à dire et à afficher. priorite : 0 sécurité, 1 guidage, 2 PCC, 3 annonces.
signal message(texte: String, priorite: int, cle: String)
signal son(nom: String)
signal station_approche(arret: Dictionary)
signal erreur(details: Dictionary)
signal trajet_termine(resume: Dictionary)
## Pour la radio PCC : portes_trop_tot, traction_portes, survitesse, klaxon, erreur (docs/contrats/trafic.md).
signal evenement(nom: String, details: Dictionary)

const PRIO_SECURITE := 0
const PRIO_GUIDAGE := 1

var trajet: Trajet
var spec: TrainSpec
var dyn: TrainDynamics
var manip := Manipulateur.new()
var portes: Portes
var controle := ControleVitesse.new()
var arrets: GestionArrets
var notation := "indulgente"
var mode_simple := false
## Point d'extension (signalisation, signaling/controle_signaux.gd) : r où la tête doit
## s'arrêter (signal fermé devant) ; INF = aucun. Information (radio PCC), jamais un freinage.
var arret_impose_r := INF
## Terminus (core/terminus.gd) : cabine_active faux = clé retirée (pas de traction) ;
## intercepteur_fin vrai = la session continue à l'arrivée (terminer(true) force la fin).
var cabine_active := true
## Perturbation « coupure du courant » (core/exploitation_perturbation.gd) : faux = pas de traction.
var courant_traction := true
var intercepteur_fin: Callable
var terminus: RefCounted = null
var trajets_faits: Array[String] = []

## Heure du jeu (secondes depuis minuit) : avance avec le temps de jeu (lue par l'écran de conduite).
var heure_jeu_s := 6.5 * 3600.0
## Météo du trajet : "soleil", "nuageux", "pluie", "neige" (menu de départ).
var meteo := "soleil"
## Exploitation (docs/contrats/trafic.md) : RadioPcc, Exploitation (note du Bilan), retard en s
## (> 0 retard, null inconnu) et limitations temporaires {r_debut, r_fin, kmh} (travaux, vent).
var radio: RefCounted = null
var exploitation: RefCounted = null
var ecart_horaire_s: Variant = null
var limites_temporaires: Array[Dictionary] = []

## Accident (collision, déraillement, heurtoir) : {} si aucun ; sinon code, titre, texte.
var accident: Dictionary = {}
var consequences: Consequences

var en_pause := false
var termine := false
var erreur_en_cours: Dictionary = {}
var erreur_differee: Dictionary = {}
var temps_total := 0.0
var erreurs: Array[String] = []
var _attentes: Dictionary = {} # clé → temps restant avant de pouvoir répéter un message
var _baisse_annoncee := -1.0
var _derniere_limite := -1.0
## Temps passé immobile avec de la traction (cran trop faible dans une rampe) : on le dit.
var _immobile_en_traction := 0.0


func _init(p_trajet: Trajet, p_spec: TrainSpec) -> void:
	trajet = p_trajet
	spec = p_spec
	dyn = TrainDynamics.new(spec, trajet.voyageurs)
	portes = Portes.new(spec)
	arrets = GestionArrets.new(self)
	consequences = Consequences.new(self)
	portes.etat_change.connect(_sur_portes)


## Démarrage : à quai à la première station, portes ouvertes, voyageurs qui montent.
func demarrer() -> void:
	dyn.position = 0.0
	portes.ouvrir(trajet.arrets[0]["cote"])
	portes.etat = Portes.Etat.OUVERTES
	arrets.commencer_embarquement()
	if trajet.voyageurs <= 0: # rame vide (mode Garage et dépôt, agent Aiguilles)
		dire("Vous êtes à quai à %s, rame vide, sans voyageurs. Fermez les portes, puis suivez la consigne de manœuvre." % trajet.arrets[0]["nom"], PRIO_GUIDAGE, "accueil")
	else:
		dire("Vous êtes à quai à %s. Les voyageurs montent. Fermez les portes quand vous voulez, puis accélérez." % trajet.arrets[0]["nom"], PRIO_GUIDAGE, "accueil")


func vitesse_kmh() -> float:
	return dyn.vitesse * 3.6


func limite_kmh() -> float: # limitations temporaires comprises
	return TravauxLigne.limite(self)


func prochaine_baisse(horizon: float) -> Dictionary:
	return TravauxLigne.prochaine_baisse(self, horizon)


func bloquee() -> bool:
	return en_pause or termine or not erreur_en_cours.is_empty()


# ---------- Commandes du joueur ----------

func placer_cran(index: int) -> void:
	if manip.placer(index):
		if manip.est_urgence():
			urgence_manuelle() # cran Urgence, tout en bas de la manette
			return
		son.emit("cran_neutre" if manip.est_neutre() else "cran")
		dire(manip.cran()["libelle"], PRIO_GUIDAGE, "cran")


func relacher_manipulateur() -> void:
	if manip.relacher():
		son.emit("cran_neutre")
		dire("Neutre" if mode_simple else "Manipulateur relâché", PRIO_GUIDAGE, "cran")


func commande_portes() -> void:
	if bloquee():
		return
	# Plus de « portes fermées trop tôt » (demande du joueur) : seule une retenue ordonnée par
	# le PCC (régulation) est rappelée par la radio (core/radio_pcc.gd).
	if portes.ouvertes() and arrets.temps_arret_restant > 0.5 and not arrets.arret_vise().get("dernier", false):
		evenement.emit("portes_trop_tot", {"restant_s": arrets.temps_arret_restant})
	arrets.commande_portes()


func klaxon() -> void:
	son.emit("klaxon")
	evenement.emit("klaxon", {})


func urgence_manuelle() -> void:
	if dyn.urgence or bloquee():
		return
	dyn.declencher_urgence()
	son.emit("urgence")
	dire("Freinage d'urgence.", PRIO_SECURITE, "urgence")


## Le joueur a lu l'explication d'une erreur : on reprend.
func acquitter_erreur() -> void:
	if erreur_en_cours.is_empty():
		return
	erreur_en_cours = {}
	dire(Conseiller.conseil(self), PRIO_GUIDAGE, "conseil")


## Replace le train au repère de la station visée (après un dépassement).
func repositionner() -> void:
	var cible: Dictionary = arrets.arret_vise()
	if cible.is_empty():
		return
	dyn.position = cible["r_repere"]
	dyn.vitesse = 0.0
	dyn.urgence = false
	erreur_en_cours = {}
	erreur_differee = {}
	manip.placer(Manipulateur.NEUTRE)
	arrets.apres_repositionnement()
	dire("Train replacé au repère de %s. Touchez Portes pour ouvrir." % cible["nom"], PRIO_GUIDAGE, "conseil")


# ---------- Boucle de simulation ----------

func avancer(dt: float) -> void:
	if bloquee():
		return
	temps_total += dt
	heure_jeu_s = fposmod(heure_jeu_s + dt, 86400.0)
	for cle in _attentes.keys():
		_attentes[cle] -= dt
	portes.avancer(dt)
	arrets.avancer_temps(dt)
	dyn.traction_autorisee = portes.fermees() and cabine_active and courant_traction
	dyn.consigne_traction = manip.traction()
	dyn.consigne_frein = manip.frein()
	if manip.traction() > 0.0 and not portes.fermees():
		if dire_une_fois("Les portes ne sont pas fermées : la traction est bloquée. Fermez d'abord les portes.", PRIO_GUIDAGE, "portes_traction", 5.0):
			evenement.emit("traction_portes", {})
	_gerer_urgence()
	var etait_en_marche := not dyn.est_arrete()
	dyn.avancer(dt, trajet.pente(dyn.position))
	# Cran de traction trop faible pour démarrer dans une rampe (ex. 39 ‰ vers le viaduc de
	# Quai de la Gare : T1 ne suffit pas) : la rame reste immobile sans bruit, il faut le dire.
	if manip.traction() > 0.0 and dyn.traction_autorisee and dyn.est_arrete() and not dyn.urgence:
		_immobile_en_traction += dt
		if _immobile_en_traction > 3.0:
			dire_une_fois("La rame ne démarre pas dans la rampe : prenez un cran de traction plus fort.", PRIO_GUIDAGE, "rampe", 20.0)
	else:
		_immobile_en_traction = 0.0
	_annoncer_limites()
	consequences.avancer()
	if termine:
		return
	arrets.surveiller(dt, etait_en_marche)
	if dyn.est_arrete() and not erreur_differee.is_empty():
		erreur_en_cours = erreur_differee
		erreur_differee = {}
		erreurs.append(erreur_en_cours["code"])
		erreur.emit(erreur_en_cours)
		dire(erreur_en_cours["titre"] + ". " + erreur_en_cours["texte"], PRIO_SECURITE, "erreur")


func _gerer_urgence() -> void:
	if not dyn.urgence or not dyn.est_arrete():
		return
	if manip.est_neutre():
		dyn.rearmer_urgence()
		dire("Freinage d'urgence réarmé. Vous pouvez repartir.", PRIO_GUIDAGE, "urgence")
	else:
		dire_une_fois("Lâchez le manipulateur pour réarmer le freinage d'urgence.", PRIO_GUIDAGE, "rearmer", 6.0)


## Limite de vitesse : information seulement (voix, bandeau). Les dépassements sont des
## fautes constatées par Consequences, jamais un freinage automatique.
func _annoncer_limites() -> void:
	var limite := limite_kmh()
	if _derniere_limite > 0.0 and limite != _derniere_limite:
		_baisse_annoncee = -1.0
		if limite > _derniere_limite:
			dire("Fin de limitation. Limite %d." % int(limite), PRIO_GUIDAGE, "limitation")
	_derniere_limite = limite
	if controle.evaluer(vitesse_kmh(), limite) == ControleVitesse.Niveau.ALERTE:
		dire_une_fois("Limite %d." % int(limite), PRIO_GUIDAGE, "survitesse", 6.0)
	var baisse := prochaine_baisse(200.0)
	# Annoncée une seule fois par limitation (remise à zéro quand la limite change).
	if not baisse.is_empty() and float(baisse["kmh"]) != _baisse_annoncee and not dyn.est_arrete():
		_baisse_annoncee = float(baisse["kmh"])
		var d := int(round((baisse["r"] - dyn.position) / 10.0) * 10.0)
		dire("Limitation à %d dans %d mètres." % [int(baisse["kmh"]), d], PRIO_GUIDAGE, "limitation")


# ---------- Utilitaires ----------

func dire(texte: String, priorite: int, cle: String) -> void:
	message.emit(texte, priorite, cle)


## Dit un message seulement s'il n'a pas été dit depuis `attente` secondes.
func dire_une_fois(texte: String, priorite: int, cle: String, attente: float) -> bool:
	if _attentes.get(cle, 0.0) > 0.0:
		return false
	_attentes[cle] = attente
	dire(texte, priorite, cle)
	return true


## Enregistre une erreur : elle sera expliquée dès que le train sera arrêté.
func signaler_erreur(code: String, titre: String, texte: String, options: Array = []) -> void:
	if not erreur_differee.is_empty():
		return
	erreur_differee = {"code": code, "titre": titre, "texte": texte, "options": options}
	evenement.emit("erreur", erreur_differee)


func radio_bien_recu() -> void: # bouton Radio : « Bien reçu » ou appel du PCC
	if radio != null:
		radio.call("bouton_radio")


func _sur_portes(etat: int, cote: String) -> void:
	arrets.sur_portes(etat, cote)


func terminer(force: bool = false) -> void:
	if not force and intercepteur_fin.is_valid() and bool(intercepteur_fin.call()):
		return
	termine = true
	trajet_termine.emit(resume())


## Terminus : même session sur le trajet inverse `t` (horloge, notes, erreurs cumulées).
func changer_trajet(t: Trajet) -> void:
	var notes := arrets.notes
	trajets_faits.append(trajet.nom)
	trajet = t
	arrets = GestionArrets.new(self)
	arrets.notes = notes
	dyn.position = 0.0
	dyn.vitesse = 0.0
	termine = false
	erreur_differee = {}
	arret_impose_r = INF
	_baisse_annoncee = -1.0
	_derniere_limite = -1.0
	manip.placer(Manipulateur.NEUTRE)


func resume() -> Dictionary:
	return {"trajet": " puis ".join(PackedStringArray(trajets_faits + [trajet.nom])), "arrets": arrets.notes, "erreurs": erreurs,
		"accident": accident,
		"duree_s": int(temps_total), "note_moyenne": arrets.note_moyenne(), "bilan": Bilan.lignes(self)}


func vers_dict() -> Dictionary:
	return {"trajet": trajet.id, "dyn": dyn.vers_dict(), "portes": portes.vers_dict(),
		"arrets": arrets.vers_dict(), "temps_total": temps_total, "erreurs": erreurs,
		"erreur_en_cours": erreur_en_cours, "erreur_differee": erreur_differee,
		"cran": manip.index, "accident": accident, "heure_jeu_s": heure_jeu_s, "meteo": meteo, "trajets_faits": trajets_faits}


func depuis_dict(d: Dictionary) -> void:
	dyn.depuis_dict(d.get("dyn", {}))
	portes.depuis_dict(d.get("portes", {}))
	arrets.depuis_dict(d.get("arrets", {}))
	temps_total = d.get("temps_total", 0.0)
	erreurs.assign(d.get("erreurs", []))
	erreur_en_cours = d.get("erreur_en_cours", {})
	erreur_differee = d.get("erreur_differee", {})
	heure_jeu_s = float(d.get("heure_jeu_s", heure_jeu_s))
	meteo = str(d.get("meteo", meteo))
	trajets_faits.assign(d.get("trajets_faits", []))
	manip.index = Manipulateur.NEUTRE # le doigt n'est plus sur le manipulateur
