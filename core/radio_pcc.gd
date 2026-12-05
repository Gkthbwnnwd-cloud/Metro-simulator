class_name RadioPcc
extends RefCounted
## Radio du PCC : parle souvent et à propos, avec les clips du catalogue (bip radio compris).
## Consignes (départ, retenue, travaux, vent), informations, rappels à l'ordre (portes fermées
## trop tôt, départ portes ouvertes ou au signal fermé, vitesse, station brûlée) et cris en cas
## de faute grave (faute_grave(code)). Certains messages attendent « Bien reçu » (relance au
## bout de 20 s, oubli noté au bilan). Sans nœud : testable. Contrat : docs/contrats/trafic.md.
##
## Sortie : signal parle(ids, texte, priorite). ids non vide → Voix.dire_id(ids, priorite) ;
## ids vide → Voix.dire(texte, …) (synthèse, ou le clip s'il existe déjà avec ce texte).

signal parle(ids: Array, texte: String, priorite: int)
signal attente_reponse(actif: bool)

const PRIO_PCC := 2
const PRIO_CRI := 0
const DELAI_RELANCE := 20.0 # s sans « Bien reçu » avant la relance (puis avant l'oubli)
const FACTEURS := {"rare": 0.4, "normale": 1.0, "frequente": 2.0}
const ECART_INFO := 70.0 # s entre deux informations (fréquence normale)
const ATTENTE_RAPPEL := 45.0 # s avant de répéter le même rappel à l'ordre
const ATTENTE_CRI := 8.0
const DISTANCE_RAME := 500.0 # m : rame arrêtée devant signalée en dessous
const KLAXON_RECENT := 15.0 # s : klaxon avant l'entrée dans une zone de travaux
## Clips encore à fabriquer (voix « pcc ») : texte exact, dit par la synthèse en attendant.
const A_FABRIQUER := {
	"pcc_rame_arretee": "Train 6 12, rame arrêtée devant vous. Ralentissez.",
	"pcc_depart_portes": "Train 6 12, ne partez pas portes ouvertes. Attendez la fermeture des portes.",
	"pcc_prise_service_italie": "Train 6 12, ici le PCC. Bonne prise de service. Départ de Place d'Italie, voie 2, à l'heure.",
	"pcc_prise_service_depart": "Train 6 12, ici le PCC. Bonne prise de service. Départ autorisé.",
}
const CRIS := {"voies": "pcc_cri_voies", "cabine": "pcc_cri_cabine", "courant": "pcc_cri_courant",
	"signal": "pcc_cri_signal", "portes": "pcc_cri_portes", "stop": "pcc_cri_stop"}

var session: SessionConduite
var catalogue: CatalogueVoix
var rng := RandomNumberGenerator.new()
var facteur := 1.0
var journal: Array[String] = [] # premier id (ou texte) de chaque message dit : tests, débogage
var rappels: Array[String] = [] # codes des rappels à l'ordre (bilan)
var fautes_graves: Array[String] = []
var reponses_donnees := 0
var reponses_oubliees := 0
var retenue_en_cours := false # posé par Exploitation pendant une retenue à quai
var attente: Dictionary = {} # message qui attend « Bien reçu » : {ids, texte, temps, relance, suite}
var _delais := {} # code → temps restant avant de pouvoir le redire
var _info := 0.0 # s avant la prochaine information possible
var _rames := {} # id de rame déjà signalée arrêtée
var _klaxon := 999.0
var _au_signal := 0.0
var _d_rame_devant := INF # distance de la rame de devant (surveiller_trafic)
## Perturbations (core/exploitation_perturbation.gd) : appelé au début de appel() ; vrai = la
## perturbation en cours a répondu (autorisation de franchir, malaise, signal d'alarme).
var intercepteur_appel: Callable


func _init(p_session: SessionConduite, p_catalogue: CatalogueVoix = null) -> void:
	session = p_session
	catalogue = p_catalogue if p_catalogue != null else CatalogueVoix.new()
	_info = ECART_INFO * 0.5


## Réglage radio_frequence : "rare", "normale" (défaut) ou "frequente".
func regler_frequence(nom: String) -> void:
	facteur = float(FACTEURS.get(nom, 1.0))


# ---------- Parole ----------

## Dit les clips `ids` qui existent ; sinon `texte` (synthèse). reponse : attend « Bien reçu ».
func dire(ids: Array, texte: String = "", priorite: int = PRIO_PCC, reponse: bool = false,
		suite: Array = []) -> bool:
	var dispo := ids.filter(func(x): return catalogue.contient(str(x)))
	if dispo.is_empty() and texte == "":
		for x in ids:
			texte = str(A_FABRIQUER.get(str(x), texte))
	if dispo.is_empty() and texte == "":
		return false
	journal.append(str(dispo[0]) if not dispo.is_empty() else texte)
	parle.emit(dispo, texte, priorite)
	if reponse:
		attente = {"ids": dispo, "texte": texte, "temps": DELAI_RELANCE, "relance": false, "suite": suite}
		attente_reponse.emit(true)
	return true


## Information (bavardage utile) : seulement si la radio s'est tue assez longtemps.
func dire_info(ids: Array, texte: String = "", reponse: bool = false) -> bool:
	if _info > 0.0 or not attente.is_empty():
		return false
	_info = ECART_INFO / facteur * rng.randf_range(0.7, 1.3)
	return dire(ids, texte, PRIO_PCC, reponse)


## Rappel à l'ordre : noté au bilan, pas répété avant ATTENTE_RAPPEL s.
func rappel(code: String, ids: Array, texte: String = "") -> bool:
	if float(_delais.get(code, 0.0)) > 0.0:
		return false
	_delais[code] = ATTENTE_RAPPEL
	rappels.append(code)
	return dire(ids, texte)


## Faute grave (agent Piéton : "voies", "cabine", "courant" ; aussi "signal", "portes", "stop") :
## le PCC crie, puis « C'est inacceptable ! … c'est compris ? » attend « Bien reçu ».
func faute_grave(code: String) -> void:
	if float(_delais.get("cri_" + code, 0.0)) > 0.0:
		return
	_delais["cri_" + code] = ATTENTE_CRI
	fautes_graves.append(code)
	dire([CRIS.get(code, "pcc_cri_stop"), "pcc_cri_inacceptable"], "", PRIO_CRI, true)


## Bouton « Bien reçu » (SessionConduite.radio_bien_recu).
func bien_recu() -> void:
	dire(["conducteur_bien_recu"], "Bien reçu.", 1)
	if attente.is_empty():
		return
	var suite: Array = attente["suite"]
	reponses_donnees += 1
	attente = {}
	attente_reponse.emit(false)
	if not suite.is_empty():
		dire(suite)


## Bouton Radio de l'écran de conduite : « Bien reçu » si le PCC attend une réponse,
## sinon le conducteur appelle le PCC, qui répond selon la situation.
func bouton_radio() -> void:
	if not attente.is_empty():
		bien_recu()
	else:
		appel()


func appel() -> void:
	var s := session
	if intercepteur_appel.is_valid() and bool(intercepteur_appel.call()):
		return
	# Station ou repère dépassé, train arrêté : demande de recul (jamais de retour automatique).
	match s.arrets.possibilite_recul():
		"ok":
			dire(["conducteur_recul"], "PCC, ici train 6 12. J'ai dépassé le repère, je demande à revenir en arrière.", 1)
			dire(["pcc_reponse_recul"], "Bien reçu. Je vous autorise à reculer jusqu'au repère, 10 kilomètres heure au plus.")
			s.arrets.commencer_recul()
			return
		"loin":
			dire(["conducteur_recul"], "PCC, ici train 6 12. J'ai dépassé le repère, je demande à revenir en arrière.", 1)
			dire(["pcc_reponse_recul_refus"], "Négatif, vous êtes trop loin. Poursuivez jusqu'à la prochaine station.")
			return
	dire(["conducteur_appel"], "PCC, ici train 6 12, à vous.", 1)
	var ids: Array = [_reponse_horaire()]
	if s.portes.ouvertes():
		ids.append("pcc_reponse_quai")
	elif s.dyn.est_arrete() and s.arret_impose_r - s.dyn.position < 80.0:
		ids.append("pcc_reponse_signal")
	elif _d_rame_devant < 400.0:
		ids.append("pcc_reponse_rame_devant")
	else:
		ids.append("pcc_reponse_voie_libre")
	dire(ids, "Ici PCC, je vous écoute.", PRIO_PCC, true)


func _reponse_horaire() -> String:
	if session.ecart_horaire_s == null:
		return "pcc_reponse_heure"
	var e := float(session.ecart_horaire_s)
	if e > 60.0:
		return "pcc_reponse_retard"
	if e < -30.0:
		return "pcc_reponse_avance"
	return "pcc_reponse_heure"


# ---------- Boucle ----------

func avancer(dt: float) -> void:
	for code in _delais.keys():
		_delais[code] = float(_delais[code]) - dt
	_info -= dt
	_klaxon += dt
	if not attente.is_empty():
		attente["temps"] = float(attente["temps"]) - dt
		if float(attente["temps"]) <= 0.0:
			if not attente["relance"]:
				attente["relance"] = true
				attente["temps"] = DELAI_RELANCE
				var ids: Array = attente["ids"]
				journal.append("pcc_rappel_radio")
				parle.emit(["pcc_rappel_radio"] + ids, "", PRIO_PCC)
				if ids.is_empty():
					parle.emit([], str(attente["texte"]), PRIO_PCC)
				attente_reponse.emit(true)
			else:
				reponses_oubliees += 1
				attente = {}
				attente_reponse.emit(false)
	_surveiller_signal(dt)


## Arrêté devant un signal fermé : départ sans autorisation, ou attente longue (rassurer).
func _surveiller_signal(dt: float) -> void:
	var s := session
	var devant := s.arret_impose_r - s.dyn.position
	if devant > 60.0 or not s.dyn.est_arrete() or not s.portes.fermees():
		_au_signal = 0.0
		return
	if s.manip.traction() > 0.0:
		rappel("depart_signal", ["pcc_canton_occupe"])
	_au_signal += dt
	if _au_signal > 20.0 and _au_signal - dt <= 20.0:
		dire(["pcc_signal_ferme"])


## Évènements de la session (SessionConduite.evenement).
func sur_evenement(nom: String, d: Dictionary) -> void:
	match nom:
		"portes_trop_tot":
			# Fermer avant l'heure n'est plus une faute (demande du joueur du 05/12/2026) :
			# seule la retenue ordonnée par le PCC est rappelée.
			if retenue_en_cours:
				rappel("retenue", ["pcc_restez_quai"])
		"traction_portes":
			rappel("depart_portes", ["pcc_depart_portes"])
		"survitesse":
			rappel("ralentissez", ["pcc_ralentissez"])
		"klaxon":
			_klaxon = 0.0
		"erreur":
			_sur_erreur(str(d.get("code", "")), str(d.get("texte", "")))
		"faute":
			_sur_erreur(str(d.get("code", "")), "franchi")
		"accident":
			faute_grave("stop")


func _sur_erreur(code: String, texte: String) -> void:
	match code:
		"signal_ferme":
			if texte.contains("franchi"):
				faute_grave("signal")
			else:
				rappel("vitesse_signal", ["pcc_arretez_vous"])
		"survitesse":
			rappel("vitesse", ["pcc_rappel_vitesse"])
		"station_brulee": # à chaque fois : c'est l'ordre de poursuivre
			dire(["pcc_rappel_station"], "Train 6 12, station dépassée. Poursuivez jusqu'à la prochaine station.")
		"rapprochement", "heurt":
			faute_grave("stop")
		"courbe_trop_vite", "station_trop_vite":
			rappel("vitesse", ["pcc_rappel_vitesse"])


# ---------- Consignes et informations (appelées par Exploitation) ----------

## Début de service : prise de service et autorisation de départ (attend « Bien reçu »).
func debut_service() -> void:
	var a: Dictionary = session.trajet.arrets[0] if not session.trajet.arrets.is_empty() else {}
	var id := str(a.get("station", {}).get("id", ""))
	var clip := "pcc_prise_service_depart"
	if id == "nation" and session.trajet.sens > 0:
		clip = "pcc_prise_service"
	elif id == "place_d_italie" and session.trajet.sens < 0:
		clip = "pcc_prise_service_italie"
	dire([clip], "", PRIO_PCC, true)


func retenue(secondes: float) -> void:
	var clip := "pcc_avance" if secondes <= 30.0 else ("pcc_retenue_1min" if secondes <= 60.0 else "pcc_retenue_2min")
	dire([clip], "", PRIO_PCC, true)


func fin_retenue() -> void:
	dire(["pcc_fin_retenue"])


func annoncer_travaux(z: Dictionary) -> void:
	var ids: Array = [TravauxLigne.id_clip(z)]
	if z["stations"] == ["chevaleret", "nationale"] and int(z["sens"]) < 0:
		ids = ["pcc_travaux"] # clip existant : voie 2 entre Chevaleret et Nationale
	dire(ids, TravauxLigne.texte_annonce(z), PRIO_PCC, true)


## Entrée de la tête dans une zone de travaux : klaxon obligatoire.
func entree_travaux() -> void:
	if _klaxon > KLAXON_RECENT:
		rappel("klaxon", ["pcc_rappel_klaxon"])


func sortie_travaux() -> void:
	dire(["pcc_travaux_fin"])


func annoncer_vent() -> void:
	dire(["pcc_vent_viaduc"], "", PRIO_PCC, true)


func fin_vent() -> void:
	dire(["pcc_vent_fin"])


## Départ alors qu'une personne était en difficulté (agent Voyageurs / Piéton).
func depart_personne_difficulte() -> void:
	rappel("difficulte", ["pcc_depart_difficulte"])


## Rame arrêtée (bloquée, ou à l'arrêt hors quai) à moins de 500 m devant un joueur qui roule.
func surveiller_trafic(trafic: Trafic, joueur: Dictionary) -> void:
	var info := trafic.rame_devant(joueur)
	_d_rame_devant = INF if info.is_empty() else float(info["distance"])
	if info.is_empty():
		return
	var r: RameTrafic = info["rame"]
	var arretee := r.etat == RameTrafic.Etat.BLOQUEE or (r.etat == RameTrafic.Etat.ROULE and r.dyn.est_arrete())
	if r.etat == RameTrafic.Etat.ROULE and r.dyn.vitesse > 3.0:
		_rames.erase(r.id) # repartie : pourra être signalée de nouveau
	if not arretee or float(info["distance"]) > DISTANCE_RAME or float(joueur.get("vitesse", 0.0)) < 2.0 or _rames.has(r.id):
		return
	_rames[r.id] = true
	dire(["pcc_rame_arretee"])


## Note « respect des consignes radio » sur 100.
func score_consignes() -> int:
	return clampi(100 - 10 * rappels.size() - 15 * reponses_oubliees - 30 * fautes_graves.size(), 0, 100)
