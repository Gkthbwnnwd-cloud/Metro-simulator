class_name Bilan
extends RefCounted
## Bilan de fin de trajet en phrases simples, pour l'écran « Trajet terminé ».
## Format : [{"titre": String, "elements": [String]}] (lu par la page web).

const NOMS_ERREURS := {
	"survitesse": "Freinage d'urgence pour excès de vitesse",
	"station_brulee": "Station dépassée sans arrêt",
	"depassement_repere": "Arrêt après le repère",
	"aiguille_mal_placee": "Passage sur une aiguille mal placée",
	"signal_ferme": "Signal fermé franchi ou abordé trop vite",
	"rapprochement": "Trop près de la rame de devant",
}


static func lignes(s: SessionConduite) -> Array:
	var arrets: Array = []
	for n in s.arrets.notes:
		var ecart := float(n["ecart_m"])
		var ou := "pile sur le repère"
		if absf(ecart) >= 0.1:
			ou = "%s %s le repère" % [EvaluationArret.distance_parlee(absf(ecart)), "après" if ecart > 0.0 else "avant"]
		arrets.append("%s : %s, %s. Note %d sur 100." % [n["station"], str(n["mention"]).to_lower(), ou, int(n["note"])])
	var erreurs: Array = []
	for e in s.erreurs:
		erreurs.append(NOMS_ERREURS.get(e, e))
	var minutes := int(s.temps_total) / 60
	var secondes := int(s.temps_total) % 60
	var l: Array = [
		{"titre": "Note des arrêts : %d sur 100" % s.arrets.note_moyenne(), "elements": []},
		{"titre": "Arrêts :", "elements": arrets},
		{"titre": "Erreurs : aucune, bravo !" if erreurs.is_empty() else "Erreurs :", "elements": erreurs},
		{"titre": "Durée : %d min %02d s" % [minutes, secondes], "elements": []},
	]
	# Exploitation (core/exploitation.gd) : ponctualité, précision, confort, consignes radio.
	if s.exploitation != null and s.exploitation.has_method("lignes_bilan"):
		l.append_array(s.exploitation.call("lignes_bilan"))
	return l
