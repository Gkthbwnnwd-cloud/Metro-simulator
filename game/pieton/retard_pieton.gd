class_name RetardPieton
extends RefCounted
## « La rame ne part pas sans moi » : hors de la cabine, la rame reste à quai (traction
## coupée, cabine verrouillée). Le temps passé dehors au-delà de ce qui est permis devient
## du retard : compté ici (retard_s), dans la ponctualité (core/exploitation.gd : l'horaire
## de la station suivante est dépassé) et, au-delà de SEUIL_FAUTE, en faute au bilan
## (« retard_pieton »). Le PCC le signale par radio. Permis : le temps d'arrêt restant en
## station, et au terminus le temps de pause (battement) restant. Sans nœud : testable.

signal radio(texte: String) # message du PCC
signal faute(code: String, texte: String)

const PREMIER_APPEL := 30.0 # s de retard avant le premier appel du PCC
const RAPPEL := 60.0 # s entre deux appels
const SEUIL_FAUTE := 90.0 # s de retard pendant une même sortie : faute au bilan

var retard_s := 0.0 # retard total dû aux sorties
var retard_sortie := 0.0 # retard de la sortie en cours
var _prochain := PREMIER_APPEL
var _faute_notee := false


func debut_sortie() -> void:
	retard_sortie = 0.0
	_prochain = PREMIER_APPEL
	_faute_notee = false


## dt : pas ; permis : secondes encore permises (temps d'arrêt, battement) ; lieu : station.
func avancer(dt: float, permis: float, lieu: String) -> void:
	if permis > 0.0:
		return
	retard_s += dt
	retard_sortie += dt
	if retard_sortie >= _prochain:
		_prochain += RAPPEL
		radio.emit(_phrase(lieu))
	if retard_sortie >= SEUIL_FAUTE and not _faute_notee:
		_faute_notee = true
		faute.emit("retard_pieton", "Vous êtes resté hors de la cabine %s : la rame part en retard." % duree_parlee(retard_sortie))


func _phrase(lieu: String) -> String:
	var ou := " à " + lieu if lieu != "" else ""
	if retard_sortie < PREMIER_APPEL + 1.0:
		return "Train 6 12, ici le PCC. Votre rame est immobilisée%s, portes fermées, depuis %s. Tout va bien ? Regagnez votre cabine et reprenez le service." % [ou, duree_parlee(retard_sortie)]
	return "Train 6 12, ici le PCC. Vous avez maintenant %s de retard%s. Les rames derrière vous attendent. Regagnez votre cabine." % [duree_parlee(retard_sortie), ou]


static func duree_parlee(s: float) -> String:
	var m := int(s) / 60
	var r := int(s) % 60
	if m == 0:
		return "%d secondes" % r
	if r < 10:
		return "%d minute%s" % [m, "s" if m > 1 else ""]
	return "%d minute%s %d" % [m, "s" if m > 1 else "", r]
