class_name Terminus
extends RefCounted
## Retournement au terminus, sans affichage (contrat : docs/contrats/trafic.md, § Terminus).
## À l'arrivée au dernier arrêt (SessionConduite.intercepteur_fin), au lieu de finir, la
## session propose « Changer de cabine » (ou « Boucle de Nation », réglage
## retournement_nation = "boucle"). Séquence, une action par appui sur LE bouton contextuel :
## vérifier la rame vide (annonce, portes ouvertes puis fermées), retirer la clé, marcher
## jusqu'à l'autre cabine (caméra), mettre la clé (pupitre qui s'allume), essais (portes,
## frein, radio, vigilance), puis « Changer de sens » : même session sur le trajet inverse
## (même horloge, bilan cumulé). « Terminer » reste toujours possible (aucun piège).
## Boucle : la rame vide fait le tour en marche à vue (15 km/h, temps accéléré ×4,
## horloge réelle), puis revient au quai de départ de la même station (TerminusBoucle).

signal etape_changee(etape: String)
## Caméra : vue qui longe la rame (game/branchement_terminus.gd).
signal marche_demandee(duree_s: float)
## Nouveau trajet installé dans la session : monde 3D et caméra à replacer.
signal trajet_inverse_pret(t: Trajet)
## Pupitre de la cabine occupée : allumé (clé mise) ou éteint (clé retirée).
signal pupitre(allume: bool)

const DUREE_VIDAGE := 8.0
const DUREE_MARCHE := 6.0
const DUREE_PUPITRE := 2.0
const DUREE_ESSAI := 2.5
const PRIO_PCC := 2

const BOUTONS := {
	"proposition": "Changer de cabine", "vidage": "Vérifier la rame",
	"fermeture": "Fermer les portes", "coupure": "Retirer la clé",
	"marche": "Marcher vers l'autre cabine", "prise": "Mettre la clé",
	"essai_portes": "Essai des portes", "essai_frein": "Essai de frein",
	"essai_radio": "Essai radio", "essai_vigilance": "Essai vigilance",
	"depart": "Changer de sens", "boucle": "Partir dans la boucle"} # étape → bouton principal
const ORDRE_CABINE := ["proposition", "vidage", "fermeture", "coupure", "marche", "prise",
	"essai_portes", "essai_frein", "essai_radio", "essai_vigilance", "depart"]
const ORDRE_BOUCLE := ["proposition", "vidage", "fermeture", "boucle", "depart"]

var s: SessionConduite
var trajets: Dictionary = {}
var mode := "changement_cabine" # réglage retournement_nation (appliqué seulement à Nation)
var boucle := TerminusBoucle.new()
var etape := "" # "" : inactif
var attente := 0.0 # > 0 : action en cours, le bouton dit « Patientez »
var marche_automatique := true # faux : l'agent Piéton fait marcher le joueur
var _ordre: Array = ORDRE_CABINE
var _inverse_id := ""


func _init(p_session: SessionConduite, p_trajets: Dictionary) -> void:
	s = p_session
	trajets = p_trajets
	s.terminus = weakref(self) # WeakRef : pas de cycle session ↔ terminus
	s.intercepteur_fin = sur_arrivee
	boucle.s = s
	boucle.sur_fin = _fin_boucle


## Id du trajet qui repart du dernier arrêt de `t`, dans l'autre sens, sur la même ligne.
static func trouver_inverse(p_trajets: Dictionary, t: Trajet) -> String:
	if t.arrets.is_empty():
		return ""
	var arrivee := str((t.arrets[t.arrets.size() - 1]["station"] as Dictionary).get("id", ""))
	var depart := str((t.arrets[0]["station"] as Dictionary).get("id", ""))
	# D'abord le trajet exactement inverse (Denfert → Nation puis Nation → Denfert).
	var repli := ""
	for id in p_trajets.keys():
		var d: Dictionary = p_trajets[id]
		var st: Array = d.get("stations", [])
		if d.has("manoeuvre"):
			continue # trajets du mode Garage et dépôt : jamais un retour de service
		if int(d.get("sens", 1)) == -t.sens and not st.is_empty() and str(st[0]) == arrivee \
				and (t.ligne.id == "" or str(d.get("ligne", t.ligne.id)) == t.ligne.id):
			if str(st[st.size() - 1]) == depart:
				return str(id)
			if repli == "":
				repli = str(id)
	return repli


func actif() -> bool:
	return etape != ""


func station_arrivee() -> Dictionary:
	return s.trajet.arrets[s.trajet.arrets.size() - 1]["station"]


## Appelé par SessionConduite.terminer() : vrai = la session continue (proposition).
func sur_arrivee() -> bool:
	if actif():
		return true
	_inverse_id = trouver_inverse(trajets, s.trajet)
	if _inverse_id == "":
		return false
	var nom := str(station_arrivee().get("nom", ""))
	var vers := str(trajets[_inverse_id].get("nom", "")).get_slice("→", 1).strip_edges()
	var en_boucle := mode == "boucle" and str(station_arrivee().get("id", "")) == "nation"
	_ordre = ORDRE_BOUCLE if en_boucle else ORDRE_CABINE
	_aller("proposition")
	var choix := "Touchez Boucle de Nation : la rame vide fait demi-tour par la boucle." if en_boucle \
		else "Touchez Changer de cabine pour repartir vers %s." % vers
	s.dire("Terminus %s. %s Ou touchez Terminer pour finir. %s" % [nom, choix, note_reelle()],
		SessionConduite.PRIO_GUIDAGE, "terminus")
	return true


## Remarque sur la vraie ligne 6 (aide, tutoriel).
func note_reelle() -> String:
	match str(station_arrivee().get("id", "")):
		"place_d_italie":
			return "Sur la vraie ligne 6, Place d'Italie n'est pas un terminus : la ligne continue vers Charles de Gaulle Étoile. Ici, c'est un terminus partiel pour le jeu."
		"denfert_rochereau":
			return "Sur la vraie ligne 6, Denfert-Rochereau n'est pas un terminus : la ligne continue vers Raspail et Charles de Gaulle Étoile. Ici, c'est un terminus partiel pour le jeu."
		"nation":
			if mode == "boucle":
				return "Comme sur la vraie ligne 6, la rame fait demi-tour par la boucle de Nation."
			return "Sur la vraie ligne 6, les rames font demi-tour par une boucle : réglage Retournement à Nation."
	return ""


## Libellé du bouton principal (vide : pas de bouton).
func libelle() -> String:
	if not actif():
		return ""
	if attente > 0.0 or boucle.en_cours:
		return "Patientez"
	if etape == "proposition" and _ordre == ORDRE_BOUCLE:
		return "Boucle de Nation"
	if etape == "depart" and _ordre == ORDRE_BOUCLE:
		return "Ouvrir les portes"
	return str(BOUTONS.get(etape, ""))


## Ce que le joueur doit faire maintenant (bouton Aide).
func conseil() -> String:
	if attente > 0.0 or boucle.en_cours:
		return "Patientez, l'action est en cours."
	return "Terminus : touchez %s. Ou touchez Terminer pour finir." % libelle()


## Bouton principal (ou commande vocale) : fait l'action de l'étape en cours.
func action() -> void:
	if not actif():
		return
	if attente > 0.0 or boucle.en_cours:
		s.dire("Patientez.", SessionConduite.PRIO_GUIDAGE, "terminus")
		return
	match etape:
		"proposition":
			_suivante()
		"vidage":
			if not s.portes.ouvertes():
				_suivante(2)
				return
			s.son.emit("carillon_annonce")
			s.dire("Cette rame ne prend plus de voyageurs. Merci de descendre.", 3, "annonce")
			attente = DUREE_VIDAGE
		"fermeture":
			if s.portes.fermer():
				s.son.emit("sonnerie_fermeture")
				s.dire("Fermeture des portes.", SessionConduite.PRIO_GUIDAGE, "portes")
			attente = s.portes.duree_sonnerie + s.portes.duree_fermeture + 0.2
		"coupure":
			s.cabine_active = false
			s.son.emit("cran_neutre")
			pupitre.emit(false)
			s.dire("Clé retirée : cabine coupée, pupitre éteint.", SessionConduite.PRIO_GUIDAGE, "terminus")
			_suivante()
		"marche":
			commencer_marche_vers_autre_cabine()
		"prise":
			s.son.emit("cran")
			attente = DUREE_PUPITRE
		"essai_portes", "essai_frein", "essai_radio", "essai_vigilance":
			_commencer_essai()
		"boucle":
			boucle.partir()
		"depart":
			_repartir()


## Point d'entrée de la marche jusqu'à l'autre cabine. Automatique : la caméra longe la rame
## (DUREE_MARCHE s). Plus tard, l'agent Piéton met marche_automatique à faux, fait marcher
## le joueur lui-même, puis appelle arrivee_autre_cabine().
func commencer_marche_vers_autre_cabine() -> void:
	if etape != "marche":
		return
	s.dire("Vous descendez de la cabine et marchez le long du quai jusqu'à l'autre bout de la rame, à %d mètres." % int(round(s.trajet.longueur_train)), SessionConduite.PRIO_GUIDAGE, "terminus")
	marche_demandee.emit(DUREE_MARCHE)
	attente = DUREE_MARCHE if marche_automatique else INF


## Arrivée dans la cabine opposée : la session passe sur le trajet inverse (portes fermées).
func arrivee_autre_cabine() -> void:
	if etape != "marche":
		return
	attente = 0.0
	installer_inverse()
	s.dire("Vous montez dans la cabine opposée, face à %s. Mettez la clé." % str(s.trajet.arrets[s.trajet.arrets.size() - 1]["nom"]), SessionConduite.PRIO_GUIDAGE, "terminus")
	_suivante()


## Crée le trajet inverse et l'installe dans la session (même horloge, notes cumulées).
func installer_inverse() -> void:
	var t := Trajet.creer(_inverse_id, trajets[_inverse_id], s.trajet.ligne, s.trajet.longueur_train)
	s.changer_trajet(t)
	s.arrets.approche_annoncee = true # déjà à quai : ni annonce d'approche ni notation
	s.arrets.arret_evalue = true
	trajet_inverse_pret.emit(t)


## À appeler à chaque pas physique (game/branchement_terminus.gd).
func avancer(dt: float) -> void:
	if not actif() or s.en_pause:
		return
	boucle.avancer(dt)
	if attente <= 0.0 or attente == INF:
		return
	attente -= dt
	if attente <= 0.0:
		attente = 0.0
		_fin_action()


func _fin_action() -> void:
	match etape:
		"vidage":
			s.dire("Rame vérifiée : plus personne à bord.", SessionConduite.PRIO_GUIDAGE, "terminus")
			_suivante()
		"fermeture":
			if s.portes.fermees():
				s.dire("Portes fermées.", SessionConduite.PRIO_GUIDAGE, "portes")
				_suivante()
			else:
				attente = 0.5
		"marche":
			arrivee_autre_cabine()
		"prise":
			s.cabine_active = false # la clé est mise, mais la traction attend les essais
			pupitre.emit(true)
			s.dire("Pupitre allumé. Faites les essais : touchez Essai des portes.", SessionConduite.PRIO_GUIDAGE, "terminus")
			_suivante()
		"essai_portes":
			_dire_suivante("Essai des portes bon : voyant portes fermées allumé.")
		"essai_frein":
			_dire_suivante("Essai de frein bon : serrage et desserrage corrects.")
		"essai_radio":
			s.dire("PCC : je vous reçois cinq sur cinq. Bon service.", PRIO_PCC, "radio")
			_suivante()
		"essai_vigilance":
			_dire_suivante("Essai vigilance bon. Vous pouvez changer de sens.")


func _commencer_essai() -> void:
	match etape:
		"essai_portes":
			s.son.emit("sonnerie_fermeture")
		"essai_frein":
			s.son.emit("chuintement_air")
			s.dire("Serrage du frein, puis desserrage.", SessionConduite.PRIO_GUIDAGE, "terminus")
		"essai_radio":
			s.son.emit("radio_bip")
			if s.radio != null and s.radio.has_method("essai_radio"):
				s.radio.call("essai_radio")
			s.dire("PCC, ici le conducteur à %s, essai radio." % str(s.trajet.arrets[0]["nom"]), PRIO_PCC, "radio")
		"essai_vigilance":
			s.son.emit("bip_repere")
			s.dire("Appui sur la vigilance.", SessionConduite.PRIO_GUIDAGE, "terminus")
	attente = DUREE_ESSAI


func _fin_boucle() -> void:
	installer_inverse()
	s.dire("Vous arrivez au quai de départ de %s. Touchez Ouvrir les portes pour reprendre le service." % str(s.trajet.arrets[0]["nom"]), SessionConduite.PRIO_GUIDAGE, "terminus")
	_suivante()


## Fin de la séquence : portes ouvertes au quai de départ, les voyageurs montent.
func _repartir() -> void:
	s.cabine_active = true
	_aller("")
	s.demarrer()


## Bouton « Terminer » : fin du service, bilan cumulé.
func terminer() -> void:
	if not actif():
		return
	_aller("")
	s.cabine_active = true
	s.terminer(true)


func _dire_suivante(texte: String) -> void:
	s.dire(texte, SessionConduite.PRIO_GUIDAGE, "terminus")
	_suivante()


func _suivante(pas: int = 1) -> void:
	var i := _ordre.find(etape)
	_aller(str(_ordre[mini(i + pas, _ordre.size() - 1)]) if i >= 0 else "")


func _aller(e: String) -> void:
	etape = e
	attente = 0.0
	etape_changee.emit(e)
