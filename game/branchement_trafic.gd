class_name BranchementTrafic
extends Node
## Branche la signalisation et le trafic sur la session de conduite en cours :
## crée Signalisation + Trafic + ControleSignaux + AlerteRameDevant, les rames visibles
## (RameExterieure) et le contexte du son (voie, aiguilles, rames entendues), et met tout à jour à chaque pas physique,
## juste après la session (process_physics_priority élevé). Contrat : docs/contrats/trafic.md.
##
## Utilisation (game/main.gd, à la fin de _creer_session) :
##   var bt := BranchementTrafic.new()
##   add_child(bt)
##   bt.brancher(session, audio, monde)

## Son (docs/contrats/audio.md) : chaque pas, le contexte de la voie (pk, section, aiguilles)
## et les rames du trafic (point le plus proche de l'auditeur, vitesse) vont au directeur du
## son, qui fait Doppler, atténuation, occlusion et croisements (AudioDirector.regler_contexte).
const DISTANCE_SON := 400.0 # m : rames transmises au son en deçà de cette distance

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
var _aiguilles_son: Dictionary = {} # voie (1, 2) → [{pk, pk_coeur}] pour les chocs d'aiguille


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


func _sur_rame_retiree(r: RameTrafic) -> void:
	if _visuels.has(r.id):
		(_visuels[r.id] as RameExterieure).queue_free()
	_visuels.erase(r.id)


func _mettre_a_jour_visuels(_delta: float) -> void:
	var ecoute: Vector3 = session.trajet.transform(session.dyn.position).origin
	if audio != null and audio.ecoute.get("mode", "cabine") == "pieton":
		ecoute = audio.ecoute["position"]
	var rames_son: Array = []
	for r in trafic.rames:
		if not _visuels.has(r.id):
			_sur_rame_ajoutee(r)
			if not _visuels.has(r.id):
				continue
		var v: RameExterieure = _visuels[r.id]
		v.regler_portes(r.ouverture_portes, r.cote_portes)
		v.placer(r.ligne, r.pk_tete(), r.sens, plan)
		if audio != null:
			var e := etat_son_rame(r, v.centre(), ecoute, plan)
			if (e["position"] as Vector3).distance_to(ecoute) < DISTANCE_SON:
				rames_son.append(e)
	if audio != null:
		audio.regler_contexte(contexte_son(rames_son))


## Contexte de la voie pour le son : pk de la tête, section, station aérienne, aiguilles de
## la voie parcourue, rames du trafic.
func contexte_son(rames_son: Array) -> Dictionary:
	var ligne := session.trajet.ligne
	var pk := session.trajet.pk_de_r(session.dyn.position)
	var voie := Aiguilles.voie_du_sens(session.trajet.sens)
	if _aiguilles_son.is_empty():
		_aiguilles_son = aiguilles_par_voie(ligne)
	return {"pk": pk, "section": ligne.section(pk), "rames": rames_son,
		"station_aerienne": ligne.air_libre(pk) and plan != null and plan.en_station(pk),
		"aiguilles": _aiguilles_son.get(voie, [])}


## Points d'aiguille de chaque voie : {1: [{pk, pk_coeur}], 2: [...]}, traversées comprises.
static func aiguilles_par_voie(ligne: LineData) -> Dictionary:
	var res := {1: [], 2: []}
	for a in Aiguilles.depuis_ligne(ligne).liste:
		for pt in a["points"]:
			(res[int(pt["voie"])] as Array).append({"pk": float(pt["pk"]), "pk_coeur": float(pt["pk_coeur"])})
	var chemin := "res://data/lines/%s.json" % ligne.id
	if ligne.id != "" and FileAccess.file_exists(chemin):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		if d is Dictionary:
			for e in (d as Dictionary).get("aiguillages", []):
				if e is Dictionary and str(e.get("type", "")) == "croisement" and not bool(e.get("hors_axe", false)):
					for voie in [1, 2]: # traversée : deux cœurs sur chaque voie
						(res[voie] as Array).append({"pk": float(e["pk"]) - 6.0, "pk_coeur": float(e["pk"]) + 6.0})
	return res


## Rame du trafic pour le son : point de la rame le plus proche de l'auditeur, vitesse.
static func etat_son_rame(r: RameTrafic, centre: Vector3, ecoute: Vector3, p_plan: PlanLigne) -> Dictionary:
	var pk_c := r.pk_tete() - float(r.sens) * r.longueur * 0.5
	var t := r.ligne.tangente(pk_c)
	var s := clampf((ecoute - centre).dot(t), -r.longueur * 0.5, r.longueur * 0.5)
	var proche := centre + t * s
	var horiz := Vector2(ecoute.x - proche.x, ecoute.z - proche.z).length()
	var air := r.ligne.air_libre(pk_c)
	return {"id": r.id, "position": proche, "vitesse": t * float(r.sens) * r.dyn.vitesse,
		"vitesse_ms": absf(r.dyn.vitesse), "lieu": "air_libre" if air else "tunnel",
		"station_aerienne": air and p_plan != null and p_plan.en_station(pk_c), "ecart_lateral": horiz}


func _sur_reglages(valeurs: Dictionary) -> void:
	contour = bool(valeurs.get("contour_trains", contour))
	for v in _visuels.values():
		(v as RameExterieure).contour = contour
