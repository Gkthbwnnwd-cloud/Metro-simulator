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
	# Demande du joueur (déc. 2026) : on descend dès que la rame est arrêtée, quels que soient
	# les portes, le manipulateur et le frein (le frein de maintien se serre tout seul), à
	# quai comme en ligne (en tunnel, la coupure du courant est demandée d'office).
	if s == null:
		return "Aucun trajet en cours."
	if s.bloquee():
		return "Attendez : le jeu est en pause ou une explication est affichée."
	if not s.dyn.est_arrete():
		return "Arrêtez la rame pour descendre."
	return ""


static func etat_aiguille(etat: String) -> Dictionary:
	return ETATS_AIGUILLE.get(etat, ETATS_AIGUILLE["aucune"])
