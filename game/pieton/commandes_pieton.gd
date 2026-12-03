class_name CommandesPieton
extends RefCounted
## Commandes « à pied » de la couche VoiceOver ({"type":"conduite","action":...}, section
## « Piéton » de docs/contrats/pont_web.md), appelées par CommandesExternes.executer.
## Hors de la cabine, les commandes de conduite (cran, portes, klaxon, phares) sont refusées
## avec une explication ; « aide » donne l'aide à pied.

const ACTIONS := ["sortir", "entrer", "marcher", "tourner", "couper_courant", "retablir_courant",
	"repondre", "reprendre", "ou_suis_je"]
const CONDUITE := ["cran", "portes", "klaxon", "phares"]


## Vrai si la commande a été prise en charge ici (sinon : commande de conduite normale).
static func executer(p: BranchementPieton, c: Dictionary) -> bool:
	var action := str(c.get("action", ""))
	if p == null:
		if action in ACTIONS:
			Voix.dire("Pas de trajet en cours.", 1, "pieton")
			return true
		return false
	if p.dehors and action in CONDUITE:
		Voix.dire("Vous êtes hors de la cabine : rentrez d'abord au poste de conduite.", 1, "pieton")
		return true
	if p.dehors and action == "aide":
		p.aide()
		return true
	if not (action in ACTIONS):
		return false
	var panneau := p.ecran.panneau
	match action:
		"sortir":
			p.sortir()
		"entrer":
			_entrer(p)
		"marcher":
			p.auto_sens = -1.0 if float(c.get("valeur", 1)) < 0.0 else 1.0
			p.auto_restant = clampf(float(c.get("metres", 1.0)), 0.1, 20.0) if p.dehors else 0.0
		"tourner":
			if p.dehors:
				p.pieton.tourner(-deg_to_rad(float(c.get("degres", 45.0))), 0.0)
				Voix.dire(ReglesPieton.phrase_cabine(p.pieton), 1, "pieton")
		"couper_courant":
			if not (p.courant.coupe or p.courant.en_attente()):
				p.bouton_courant()
			else:
				Voix.dire("Le courant est déjà coupé ou la demande est en cours.", 1, "courant")
		"retablir_courant":
			if p.courant.coupe or p.courant.en_attente():
				p.bouton_courant()
		"repondre":
			if panneau.visible and panneau.mode == "confirmation":
				panneau.repondre(bool(c.get("valeur", false)))
		"reprendre":
			if panneau.visible and panneau.mode == "accident":
				panneau.valider_reprise()
		"ou_suis_je":
			if p.dehors:
				p.aide()
			else:
				Voix.dire("Vous êtes au poste de conduite.", 1, "pieton")
	return true


## « Entrer » : la cabine la plus proche si l'on est à sa porte, sinon retour direct au poste.
static func _entrer(p: BranchementPieton) -> void:
	if not p.dehors:
		return
	var porte := ReglesPieton.porte_proche(p.pieton)
	var pres := not porte.is_empty() and float(porte["distance"]) <= ReglesPieton.DISTANCE_PORTE
	p.entrer(bool(porte["avant"]) if pres else true)
