class_name Bilan
extends RefCounted
## Bilan de fin de trajet en phrases simples, pour l'écran « Trajet terminé ».
## Format : [{"titre": String, "elements": [String]}] (lu par la page web).

const NOMS_ERREURS := {
	"survitesse": "Excès de vitesse",
	"courbe_trop_vite": "Courbe abordée trop vite",
	"station_trop_vite": "Entrée en station trop rapide",
	"station_brulee": "Station dépassée sans arrêt",
	"depassement_repere": "Arrêt après le repère",
	"aiguille_mal_placee": "Aiguille talonnée (mal placée)",
	"signal_ferme": "Signal fermé franchi",
	"heurt": "Choc contre la rame de devant",
	"collision": "Accident : collision avec la rame de devant",
	"deraillement": "Accident : déraillement en courbe",
	"deraillement_aiguille": "Accident : déraillement sur une aiguille",
	"aiguille_talonnee": "Aiguille talonnée à vitesse élevée",
	"aiguille_en_manoeuvre": "Aiguille abordée non contrôlée (en mouvement ou déverrouillée)", # agent Aiguilles
	"aiguille_deviee_vite": "Voie déviée prise à plus de 30 km/h", # agent Aiguilles
	"itineraire_errone": "Itinéraire erroné (aiguille mal placée pour votre parcours)", # agent Aiguilles
	"heurtoir": "Accident : heurtoir percuté",
	"rapprochement": "Trop près de la rame de devant",
	"fermeture_malvoyant": "Portes fermées avant la montée de la personne malvoyante", # agent Piéton
	"retard_pieton": "Retard : conducteur trop longtemps hors de la cabine", # agent Piéton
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
	var l: Array = []
	if not s.accident.is_empty():
		l.append({"titre": "ACCIDENT : " + str(s.accident["titre"]), "elements": [str(s.accident["texte"])]})
	if s.has_meta("mode_depot"): # mode Garage et dépôt (agent Aiguilles) : pas de note d'arrêts
		var d: Dictionary = s.get_meta("mode_depot")
		l.append_array([
			{"titre": "Manœuvre réussie" if bool(d.get("reussi", false)) else "Manœuvre non terminée", "elements": []},
			{"titre": "Fautes : aucune, bravo !" if erreurs.is_empty() else "Fautes :", "elements": erreurs},
			{"titre": "Durée : %d min %02d s" % [minutes, secondes], "elements": []},
		])
		return l
	l.append_array([
		{"titre": "Note des arrêts : %d sur 100" % s.arrets.note_moyenne(), "elements": []},
		{"titre": "Arrêts :", "elements": arrets},
		{"titre": "Fautes : aucune, bravo !" if erreurs.is_empty() else "Fautes :", "elements": erreurs},
		{"titre": "Durée : %d min %02d s" % [minutes, secondes], "elements": []},
	])
	# Exploitation (core/exploitation.gd) : ponctualité, précision, confort, consignes radio.
	if s.exploitation != null and s.exploitation.has_method("lignes_bilan"):
		l.append_array(s.exploitation.call("lignes_bilan"))
	return l
