class_name IncidentsPieton
extends RefCounted
## Confirmations (descendre sur la voie, retour direct en cabine), accident (écran sobre,
## alarme, radio) et reprise au dernier point de sauvegarde, fautes graves criées par la
## radio PCC (RadioPcc.faute_grave si elle existe, sinon message radio simple).

const ALERTE_FAUTE := 20.0 # s entre deux rappels radio de la même faute
## Codes de faute → codes de RadioPcc.CRIS.
const CRIS := {"voie_sans_coupure": "voies", "accident_electrocution": "courant", "accident_rame": "voies"}

var b: BranchementPieton
var question := "" # confirmation en cours : "retour" ou "descente"
var fautes: Dictionary = {}


func _init(p_branchement: BranchementPieton) -> void:
	b = p_branchement


func sur_confirmation(texte: String) -> void:
	b.ecran.routeur.tout_relacher()
	b.auto_restant = 0.0
	question = "descente"
	b.ecran.panneau.confirmer("Danger : voie sous tension", texte, "Oui, descendre", "Non, rester sur le quai")
	Voix.dire(texte + " Non à gauche, Oui à droite.", 0, "confirmation")


func sur_reponse(oui: bool) -> void:
	if question == "retour":
		if oui:
			b.entrer(true)
		return
	if oui:
		b.dangers.confirme = true
		Voix.dire("Vous insistez. Avancez vers la voie pour descendre.", 0, "confirmation")
	else:
		b.dangers.question_posee = false
		Voix.dire("Vous restez sur le quai. Bonne décision.", 1, "confirmation")


func sur_accident(cause: String, titre: String, texte: String) -> void:
	b.ecran.routeur.tout_relacher()
	b.session.en_pause = true
	LiaisonsPieton.jouer(b.principal, "urgence")
	faute("accident_" + cause, "Ici le PCC ! Accident de personne en station ! Tout le trafic est arrêté !")
	b.ecran.panneau.accident(titre, texte + "\n\nVous reprendrez au poste de conduite, au moment où vous en êtes sorti.")
	Voix.dire(titre + ". " + texte, 0, "accident")


## Reprise après un accident : retour au dernier point de sauvegarde (la sortie de cabine).
func reprendre() -> void:
	if not b.point_sauvegarde.is_empty():
		b.session.depuis_dict(b.point_sauvegarde)
	b.session.en_pause = false
	b.dangers.reinitialiser()
	b.entrer(true)


func faute(code: String, texte: String) -> void:
	var maintenant := Time.get_ticks_msec() * 0.001
	if maintenant - float(fautes.get(code, -INF)) < ALERTE_FAUTE:
		return
	fautes[code] = maintenant
	if LiaisonsPieton.appeler_souple(LiaisonsPieton.radio(b.principal, b.session), "faute_grave", [str(CRIS.get(code, code)), texte]):
		return
	b.dire_radio("Radio du PCC : " + texte, CourantTraction.PRIO_PCC, "radio_faute")
