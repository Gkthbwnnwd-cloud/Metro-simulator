class_name ReglesCommandes
extends RefCounted
## Règles des gros boutons de cabine (testées sans affichage par tests/unit/test_commandes_cabine.gd) :
## - carré rouge « Sortir » : à une station, rame arrêtée, portes fermées, frein serré ;
## - bouton jaune « Aiguille » : mot et état selon l'aiguille devant (game/branchement_terminus.gd) ;
##   sortie aussi permise rame arrêtée près d'une aiguille (manœuvre au levier).
## Aucune aide automatique : ces règles disent seulement si l'action est possible et pourquoi.

## Fenêtre autour du repère d'arrêt où la rame est « à quai » (m) : de 15 m après le repère
## à une longueur de quai avant (la tête peut s'arrêter un peu avant le repère).
const QUAI_AVANT_M := 75.0
const QUAI_APRES_M := 15.0

## États du bouton Aiguille (posés par le branchement du terminus). Le mot dit ce que fera
## l'appui, tout de suite (décision du joueur du 05/12/2026) : « Dévier » ou « Normale ».
const ETATS_AIGUILLE := {
	"aucune": {"mot": "Aiguille", "libelle": "Aiguille : aucune aiguille devant", "inactif": true},
	"devier": {"mot": "Dévier", "libelle": "Aiguille : la mettre en position déviée", "inactif": false},
	"remettre": {"mot": "Normale", "libelle": "Aiguille : la remettre en position normale", "inactif": false},
	"manoeuvre": {"mot": "Manœuvre", "libelle": "Aiguille en mouvement : attendez", "inactif": true},
	"locale": {"mot": "À pied", "libelle": "Aiguille en commande locale : manœuvre au levier", "inactif": true},
}


## Vrai si la tête de la rame est le long d'un quai (près du repère d'une station du trajet).
static func a_quai(s: SessionConduite) -> bool:
	for a in s.trajet.arrets:
		var d := float(a["r_repere"]) - s.dyn.position
		if d >= -QUAI_APRES_M and d <= QUAI_AVANT_M:
			return true
	return false


## Raison du refus de « Sortir de la cabine » ("" si c'est possible). Le piéton
## (game/branchement_pieton.gd) garde ses propres vérifications en plus.
static func raison_sortie(s: SessionConduite) -> String:
	if s == null:
		return "Aucun trajet en cours."
	if s.bloquee():
		return "Attendez : le jeu est en pause ou une explication est affichée."
	if not s.dyn.est_arrete():
		return "Pour sortir, arrêtez d'abord complètement le train à une station."
	if not a_quai(s) and not bool(s.get_meta("aiguille_proche", false)):
		return "Pour sortir, arrêtez-vous à une station, le long du quai, ou près d'une aiguille à manœuvrer."
	if not s.portes.fermees():
		return "Pour sortir, fermez d'abord les portes."
	if not s.manip.est_neutre() or not s.dyn.frein_maintien:
		return "Pour sortir, lâchez le manipulateur : le frein de maintien doit être serré."
	return ""


static func etat_aiguille(etat: String) -> Dictionary:
	return ETATS_AIGUILLE.get(etat, ETATS_AIGUILLE["aucune"])
