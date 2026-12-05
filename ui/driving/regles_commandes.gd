class_name ReglesCommandes
extends RefCounted
## Règles des gros boutons de cabine (testées sans affichage par tests/unit/test_commandes_cabine.gd) :
## - carré rouge « Sortir » : à une station, rame arrêtée, portes fermées, frein serré ;
## - bouton jaune « Aiguille » : mot et état selon l'aiguille devant (game/branchement_terminus.gd).
## Aucune aide automatique : ces règles disent seulement si l'action est possible et pourquoi.

## Fenêtre autour du repère d'arrêt où la rame est « à quai » (m) : de 15 m après le repère
## à une longueur de quai avant (la tête peut s'arrêter un peu avant le repère).
const QUAI_AVANT_M := 75.0
const QUAI_APRES_M := 15.0

## États du bouton Aiguille (posés par le branchement du terminus).
const ETATS_AIGUILLE := {
	"aucune": {"mot": "Aiguille", "libelle": "Aiguille : aucune aiguille devant", "inactif": true},
	"demander": {"mot": "Demander", "libelle": "Aiguille : demander l'aiguille au PCC", "inactif": false},
	"manoeuvre": {"mot": "Manœuvre", "libelle": "Aiguille en manœuvre : attendez", "inactif": true},
	"confirmer": {"mot": "Confirmer", "libelle": "Aiguille en position : gardez le doigt appuyé pour confirmer", "inactif": false},
	"confirmee": {"mot": "Confirmée", "libelle": "Aiguille en position, confirmée", "inactif": true},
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
	if not a_quai(s):
		return "Pour sortir, arrêtez-vous à une station, le long du quai."
	if not s.portes.fermees():
		return "Pour sortir, fermez d'abord les portes."
	if not s.manip.est_neutre() or not s.dyn.frein_maintien:
		return "Pour sortir, lâchez le manipulateur : le frein de maintien doit être serré."
	return ""


static func etat_aiguille(etat: String) -> Dictionary:
	return ETATS_AIGUILLE.get(etat, ETATS_AIGUILLE["aucune"])
