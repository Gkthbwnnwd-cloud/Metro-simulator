class_name BranchementVoyageurs
extends Node
## Voyageurs animés de la station où se trouve le joueur (VoyageursQuai + VueVoyageurs) :
## branchés sur la rame du joueur (portes, temps d'arrêt allongé par la foule via
## GestionArrets.voyageurs), sur les rames du trafic arrêtées à quai (agent Trafic) et sur
## la personne malvoyante de Saint-Jacques (une scène : information du PCC, ni faute ni attente).
## Demande du joueur du 05/12/2026 : les portes se ferment quand il veut ; les voyageurs montent
## et descendent pendant l'ouverture, c'est tout (aucun blocage, aucune faute au bilan).
## Créé par game/branchement_pieton.gd (aucun changement de game/main.gd).

const ID_JOUEUR := "joueur"
const STATION_MALVOYANT := "saint_jacques"
const DISTANCE_ACTIVE := 90.0 # m au-delà du bout de quai : station encore peuplée
const ANNONCE_MALVOYANT_M := 1500.0 # m avant Saint-Jacques : message radio du PCC
const FAUTE_MALVOYANT := "fermeture_malvoyant"

var principal: Node
var session: SessionConduite
var geo: GeometriePieton
var vq: VoyageursQuai
var vue := VueVoyageurs.new()
## Fournit le pk du piéton quand il est dehors (Callable -> float, NAN en cabine).
var pk_pieton: Callable = func() -> float: return NAN
## Position (pk, x) du piéton dehors (NAN en cabine) : zone libre autour de lui.
var pos_pieton: Callable = func() -> Vector2: return Vector2(NAN, NAN)
var jour := Foule.jour_actuel()
var malvoyant_annonce := false
var malvoyant_servi: Dictionary = {} # trajet id → vrai (une fois par passage)
var _etat_malvoyant := ""


func _init() -> void:
	name = "BranchementVoyageurs"
	process_physics_priority = 12


func brancher(p_principal: Node, p_geo: GeometriePieton) -> void:
	principal = p_principal
	session = principal.get("session")
	geo = p_geo
	vq = VoyageursQuai.new(geo)
	vq.porte_retenue.connect(_sur_porte_retenue)
	vq.fermeture_sur_malvoyant.connect(_sur_fermeture_malvoyant)
	vq.malvoyant_monte.connect(_sur_malvoyant_monte)
	var monde: Node = principal.get("monde")
	if monde != null:
		monde.add_child(vue)


func _exit_tree() -> void:
	if is_instance_valid(vue):
		vue.queue_free()


## Appelé par GestionArrets : voyageurs qui montent ou descendent encore de la rame du joueur.
func restants_joueur() -> int:
	return vq.restants(ID_JOUEUR) if vq != null else 0


func regler_geo(g: GeometriePieton) -> void:
	geo = g
	vq.geo = g


func _physics_process(delta: float) -> void:
	pas(delta)


func pas(delta: float) -> void:
	if session == null or session.termine or session.en_pause:
		return
	if session.arrets.voyageurs != self:
		session.arrets.voyageurs = self
	_annoncer_malvoyant()
	_choisir_station()
	vq.pieton = pos_pieton.call()
	vq.avancer(delta, rames())
	_suivre_malvoyant()
	if vue.is_inside_tree():
		vue.mettre_a_jour(vq)


func heure_h() -> float:
	return session.heure_jeu_s / 3600.0


## Station à peupler : celle du piéton, sinon celle où se trouve la rame du joueur.
func _choisir_station() -> void:
	var pk: float = pk_pieton.call()
	if is_nan(pk):
		pk = geo.rame.pk_tete - float(geo.rame.sens) * geo.rame.longueur * 0.5
	var z := geo.plan.zone_a(pk)
	if not z.is_empty() and absf(pk - float(z["pk"])) > float(z["demi_quai"]) + DISTANCE_ACTIVE:
		z = {}
	var id := "" if z.is_empty() else str((z["station"] as Dictionary).get("id", ""))
	if id == vq.station_id:
		return
	var avec := id == STATION_MALVOYANT and _arret_dessert(id) and not malvoyant_servi.has(session.trajet.id)
	if avec:
		malvoyant_servi[session.trajet.id] = true
	vq.preparer(z, heure_h(), jour, avec, session.trajet.sens)
	_etat_malvoyant = ""


## Vrai si le trajet du joueur s'arrête encore à cette station (arrêt visé ou suivant).
func _arret_dessert(id: String) -> bool:
	var a := session.arrets.arret_vise()
	return not a.is_empty() and str((a["station"] as Dictionary).get("id", "")) == id


## Rames à quai pour les voyageurs : celle du joueur et celles du trafic.
func rames() -> Array:
	var s := session
	var a := s.arrets.arret_vise()
	var term := LiaisonsPieton.terminus(principal)
	var terminus_actif := term != null and term.has_method("actif") and bool(term.call("actif"))
	var liste: Array = [{"id": ID_JOUEUR, "sens": s.trajet.sens, "pk_tete": geo.rame.pk_tete,
		"longueur": geo.rame.longueur, "ouvert": s.portes.ouvertes(),
		"prend": not terminus_actif and not bool(a.get("dernier", false)) and s.trajet.voyageurs > 0, # rame vide : mode dépôt
		"terminus": bool(a.get("dernier", false)), "heure_h": heure_h(), "jour": jour}]
	var tr := LiaisonsPieton.trafic(principal)
	if tr != null:
		for r in tr.rames:
			var ouvert := portes_trafic_ouvertes(r)
			liste.append({"id": r.id, "sens": r.sens, "pk_tete": r.pk_tete(), "longueur": r.longueur,
				"ouvert": ouvert, "prend": true, "terminus": false, "heure_h": heure_h(), "jour": jour})
	return liste


## Portes d'une rame du trafic ouvertes : état réel des portes (core/trafic_rame.gd).
static func portes_trafic_ouvertes(r: RameTrafic) -> bool:
	return r.portes_ouvertes()


# ---------- Personne malvoyante (Saint-Jacques) ----------

func _annoncer_malvoyant() -> void:
	var a := session.arrets.arret_vise()
	if a.is_empty() or str((a["station"] as Dictionary).get("id", "")) != STATION_MALVOYANT:
		malvoyant_annonce = false
		return
	if malvoyant_annonce or malvoyant_servi.has(session.trajet.id) or session.arrets.distance_repere() > ANNONCE_MALVOYANT_M:
		return
	malvoyant_annonce = true
	_radio("Train 6 12, ici le PCC. Information pour Saint-Jacques : une personne malvoyante, avec une canne blanche, attend sur le quai, en tête de train.", false)


func _suivre_malvoyant() -> void:
	var m := vq.malvoyant
	if m == null or m.etat == _etat_malvoyant:
		return
	_etat_malvoyant = m.etat
	match m.etat:
		"avance":
			Voix.dire("La personne à la canne blanche laisse descendre les voyageurs, puis s'avance lentement vers la porte de la voiture %d en balayant le sol avec sa canne." % m.voiture, 1, "malvoyant")
		"reperage":
			Voix.dire("Elle repère le bord de la porte avec sa canne.", 1, "malvoyant")


func _sur_malvoyant_monte(train_id: String, voiture: int) -> void:
	if train_id == ID_JOUEUR:
		Voix.dire("La personne malvoyante est montée dans la voiture %d." % voiture, 1, "malvoyant")


## Portes fermées avant sa montée : elle recule et prendra la rame suivante. Ni faute, ni
## rappel du PCC (demande du joueur du 05/12/2026).
func _sur_fermeture_malvoyant(_train_id: String) -> void:
	pass


## Un retardataire se glisse à bord pendant la sonnerie : seulement visible, la fermeture
## n'est plus retardée (aucune attente imposée, demande du joueur du 05/12/2026).
func _sur_porte_retenue(_train_id: String, _voiture: int) -> void:
	pass


func _radio(texte: String, reponse: bool) -> void:
	var r := LiaisonsPieton.radio(principal, session)
	if r != null and r.has_method("dire"):
		r.call("dire", [], texte, RadioPcc.PRIO_PCC, reponse)
		return
	LiaisonsPieton.jouer(principal, "radio_bip")
	Voix.dire(texte, 2, "radio")
