class_name BranchementTrafic
extends Node
## Branche la signalisation et le trafic sur la session de conduite en cours :
## crée Signalisation + Trafic + ControleSignaux + AlerteRameDevant, les rames visibles
## (RameExterieure) et leur son spatial, et met tout à jour à chaque pas physique,
## juste après la session (process_physics_priority élevé). Contrat : docs/contrats/trafic.md.
##
## Utilisation (game/main.gd, à la fin de _creer_session) :
##   var bt := BranchementTrafic.new()
##   add_child(bt)
##   bt.brancher(session, audio, monde)

const SON_PASSAGE := "rame_croisee_viaduc"
const DISTANCE_SON := 150.0 # m : le souffle part quand une rame approche à cette distance
const DISTANCE_REARMEMENT_SON := 300.0

var session: SessionConduite
var signalisation: Signalisation
var trafic: Trafic
var controle: ControleSignaux
var alerte: AlerteRameDevant
var audio: AudioDirector
var plan: PlanLigne
var conteneur: Node3D
var contour := false
var _visuels: Dictionary = {} # id de rame → RameExterieure
var _distances: Dictionary = {} # id de rame → distance au joueur au pas précédent
var _son_arme: Dictionary = {} # id de rame → vrai si le souffle peut repartir


func _init() -> void:
	name = "BranchementTrafic"
	process_physics_priority = 10 # après game/main.gd (session.avancer)


## L'heure du trafic suit session.heure_jeu_s (menu de départ) ; jour : 1 = lundi … 7 = dimanche.
func brancher(p_session: SessionConduite, p_audio: AudioDirector = null, monde: Monde = null,
		jour: int = 1) -> void:
	session = p_session
	audio = p_audio
	plan = monde.plan if monde != null else null
	var ligne := session.trajet.ligne
	signalisation = Signalisation.creer(ligne)
	trafic = Trafic.new(ligne, signalisation, session.spec)
	trafic.heure_h = _heure_session()
	trafic.jour = jour
	controle = ControleSignaux.new(session, signalisation)
	alerte = AlerteRameDevant.new(session, trafic)
	trafic.annonce.connect(session.dire)
	trafic.rame_ajoutee.connect(_sur_rame_ajoutee)
	trafic.rame_retiree.connect(_sur_rame_retiree)
	conteneur = Node3D.new()
	conteneur.name = "Rames"
	add_child(conteneur)
	var reglages := get_node_or_null("/root/Reglages")
	if reglages != null:
		contour = bool(reglages.call("get_val", "contour_trains"))
		reglages.connect("change", _sur_reglages)
	trafic.peupler(joueur())


## État du joueur pour le trafic et la signalisation.
func joueur() -> Dictionary:
	return {"id": "joueur", "sens": session.trajet.sens, "pk_tete": session.trajet.pk_de_r(session.dyn.position),
		"longueur": session.trajet.longueur_train, "vitesse": session.dyn.vitesse}


func _physics_process(delta: float) -> void:
	pas(delta)


## Un pas : franchissement (feux d'avant le mouvement), trafic + cantons, annonces, rames visibles.
func pas(delta: float) -> void:
	if session == null or session.en_pause or session.termine:
		return
	controle.verifier()
	trafic.heure_h = _heure_session()
	trafic.avancer(delta, joueur())
	controle.annoncer()
	alerte.avancer(joueur())
	_mettre_a_jour_visuels(delta)


func _heure_session() -> float:
	return float(session.get("heure_jeu_s")) / 3600.0 if "heure_jeu_s" in session else 6.5 + session.temps_total / 3600.0


## Perturbation de scénario : la rame devant le joueur reste bloquée `minutes` minutes.
func bloquer_rame_devant(minutes: float) -> String:
	return trafic.bloquer_rame_devant(joueur(), minutes)


## Pour l'affichage (monde, tableau de bord) : [{id, pk, sens, voie, etat, couleur, forme, mot}].
func signaux_affichage() -> Array[Dictionary]:
	return signalisation.liste_affichage()


## État des rames pour le son et la vue à pied : voir Trafic.etat_rames() et
## docs/contrats/trafic.md (§ État des rames). Vide avant le branchement.
func etat_rames() -> Array[Dictionary]:
	return trafic.etat_rames() if trafic != null else ([] as Array[Dictionary])


## Livrée d'une rame du trafic, stable pour un même identifiant : sur la ligne 6 roulent
## à la fois des rames vertes et des rames rénovées blanches et bleues (vidéos du joueur).
static func livree_de(id: String) -> String:
	return RameExterieure.LIVREES[absi(hash(id)) % RameExterieure.LIVREES.size()]


func _sur_rame_ajoutee(r: RameTrafic) -> void:
	if not is_inside_tree():
		return
	var v := RameExterieure.new(livree_de(r.id), r.type)
	v.name = r.id
	v.contour = contour
	conteneur.add_child(v)
	v.placer(r.ligne, r.pk_tete(), r.sens, plan)
	_visuels[r.id] = v
	_son_arme[r.id] = true


func _sur_rame_retiree(r: RameTrafic) -> void:
	if _visuels.has(r.id):
		(_visuels[r.id] as RameExterieure).queue_free()
	_visuels.erase(r.id)
	_distances.erase(r.id)
	_son_arme.erase(r.id)


func _mettre_a_jour_visuels(delta: float) -> void:
	var ecoute := session.trajet.transform(session.dyn.position).origin
	for r in trafic.rames:
		if not _visuels.has(r.id):
			_sur_rame_ajoutee(r)
			if not _visuels.has(r.id):
				continue
		var v: RameExterieure = _visuels[r.id]
		v.regler_portes(r.ouverture_portes, r.cote_portes)
		v.placer(r.ligne, r.pk_tete(), r.sens, plan)
		var d := v.centre().distance_to(ecoute)
		var approche := (float(_distances.get(r.id, d)) - d) / maxf(delta, 0.001)
		_distances[r.id] = d
		if d > DISTANCE_REARMEMENT_SON:
			_son_arme[r.id] = true
		if audio != null and bool(_son_arme.get(r.id, true)) and d < DISTANCE_SON and approche > 3.0:
			_son_arme[r.id] = false
			v.lecteur_son = audio.jouer_spatial(SON_PASSAGE, v.centre(), 1.0)
		v.suivre_son(approche)


func _sur_reglages(valeurs: Dictionary) -> void:
	contour = bool(valeurs.get("contour_trains", contour))
	for v in _visuels.values():
		(v as RameExterieure).contour = contour
