class_name Conseiller
extends RefCounted
## Bouton « Aide » : dit au joueur, simplement, ce qu'il doit faire MAINTENANT.
## Règles examinées dans l'ordre ; la première qui s'applique donne le conseil.


static func conseil(s: SessionConduite) -> String:
	# Au terminus (changement de cabine, boucle), l'étape en cours donne le conseil.
	var tm: Variant = s.terminus.get_ref() if s.terminus != null else null
	if tm != null and tm.actif():
		return tm.conseil()
	var a: Dictionary = s.arrets.arret_vise()
	var g := s.arrets
	var simple := s.mode_simple
	var accelerer := "Touchez Avancer et gardez le doigt dessus." if simple else "Poussez la manette vers le haut, sur Traction 1 ou 2."
	var freiner := "Touchez Freiner et gardez le doigt dessus." if simple else "Tirez la manette vers le bas, sur Freinage 1 ou 2."
	if not s.accident.is_empty():
		return "Accident : %s. Le trajet est terminé." % s.accident["titre"]
	if s.termine:
		return "Le trajet est terminé. Bravo !"
	if not s.erreur_en_cours.is_empty():
		return "Lisez le message, puis touchez Compris pour reprendre."
	if s.dyn.urgence and not s.dyn.est_arrete():
		return "Freinage d'urgence en cours. Attendez l'arrêt complet du train."
	if s.dyn.urgence:
		return "Lâchez le manipulateur pour réarmer le freinage d'urgence, puis repartez."
	if s.controle.niveau != ControleVitesse.Niveau.OK:
		return "Vous roulez au-dessus de la limite, %d. Le train ne freinera pas tout seul. %s" % [int(s.limite_kmh()), freiner]
	if s.portes.etat == Portes.Etat.OUVERTURE:
		return "Les portes s'ouvrent. Patientez."
	if s.portes.etat == Portes.Etat.SONNERIE or s.portes.etat == Portes.Etat.FERMETURE:
		return "Les portes se ferment. Patientez, puis accélérez."
	if s.portes.ouvertes():
		if a.get("dernier", false):
			return "C'est la fin du trajet. Les voyageurs descendent."
		if g.temps_arret_restant > 0.5:
			return "Les voyageurs montent et descendent. Touchez Portes pour fermer quand vous voulez : le départ est prévu dans %d secondes." % int(ceil(g.temps_arret_restant))
		return "Touchez Portes pour fermer les portes, puis accélérez."
	if a.is_empty():
		return "Le trajet est terminé."
	var d := g.distance_repere()
	var tol := EvaluationArret.tolerance(s.notation)
	if s.dyn.est_arrete():
		if g.arret_evalue and absf(d) <= tol:
			return "Vous êtes bien arrêté à %s. Touchez Portes pour ouvrir, à %s." % [a["nom"], a["cote"]]
		if d > 0.0 and d < 80.0:
			return "Le repère de %s est à %d mètres devant. Avancez doucement, puis freinez." % [a["nom"], int(round(d))]
		return "Accélérez pour rouler vers %s, à %d mètres. %s" % [a["nom"], int(round(d)), accelerer]
	var marge := s.dyn.distance_freinage(0.8)
	if d > 0.0 and d < marge * 1.3 + 15.0:
		return "Freinez maintenant pour vous arrêter au repère de %s, dans %d mètres. %s" % [a["nom"], int(round(d)), freiner]
	return "Roulez vers %s, dans %d mètres. La limite est %d kilomètres heure." % [a["nom"], int(round(d)), int(s.limite_kmh())]
