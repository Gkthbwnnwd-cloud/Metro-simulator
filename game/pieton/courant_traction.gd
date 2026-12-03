class_name CourantTraction
extends RefCounted
## Courant de traction (barres de guidage sous 750 V) : coupure demandée au PCC par la
## radio, confirmée après quelques secondes ; rétablissement au retour (jamais depuis la voie).
## État lu par la session et le trafic : `coupe` (voir docs/contrats/pieton.md).

signal message(texte: String, priorite: int, cle: String)
signal change(coupe: bool)

const DELAI_CONFIRMATION := 5.0 # s entre la demande et la confirmation du PCC
const PRIO_PCC := 2

var coupe := false
var attente := -1.0 # s restantes avant la confirmation (< 0 : aucune demande en cours)
var lieu := "" # nom de la station (pour les messages)


func en_attente() -> bool:
	return attente >= 0.0


## Demande de coupure (bouton ou commande externe). Faux si déjà coupé ou déjà demandé.
func demander() -> bool:
	if coupe or en_attente():
		message.emit("Le courant est déjà coupé." if coupe else "Demande déjà transmise : attendez la réponse du PCC.", 1, "courant")
		return false
	attente = DELAI_CONFIRMATION
	var ici := " à " + lieu if lieu != "" else ""
	message.emit("PCC, ici le conducteur%s. Je demande la coupure du courant traction pour descendre sur la voie." % ici, PRIO_PCC, "courant")
	return true


## Rétablissement : refusé tant que le conducteur est sur la voie.
func retablir(sur_voie: bool) -> bool:
	if not coupe and not en_attente():
		return false
	if sur_voie:
		message.emit("Remontez d'abord sur le quai : on ne rétablit jamais le courant avec quelqu'un sur la voie.", 1, "courant")
		return false
	attente = -1.0
	_regler(false)
	message.emit("Ici le PCC. Personne sur la voie, bien reçu : le courant traction est rétabli. Les rames peuvent repartir.", PRIO_PCC, "courant")
	return true


func avancer(dt: float) -> void:
	if not en_attente():
		return
	attente -= dt
	if attente < 0.0:
		attente = -1.0
		_regler(true)
		message.emit("Ici le PCC. Coupure du courant traction confirmée sur les deux voies. Les rames sont arrêtées. Vous pouvez descendre sur la voie. Prévenez-moi à votre retour.", PRIO_PCC, "courant")


func _regler(oui: bool) -> void:
	if oui != coupe:
		coupe = oui
		change.emit(coupe)
