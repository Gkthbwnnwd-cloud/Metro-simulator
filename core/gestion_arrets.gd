class_name GestionArrets
extends RefCounted
## Arrêts en station : annonce d'approche, guidage vers le repère, notation de l'arrêt,
## ouverture et fermeture des portes, temps d'arrêt, station dépassée, fin du trajet.

const DISTANCE_ANNONCE := 250.0
const PALIERS := [100.0, 50.0, 20.0, 10.0, 5.0]
const ZONE_ARRET := 60.0 # m autour du repère où un arrêt compte comme « en station »

var s: SessionConduite
var indice := 0 # arrêt en cours ou prochain arrêt à desservir
var temps_arret_restant := 0.0
var embarquement := false # portes ouvertes pour les voyageurs de cet arrêt
var approche_annoncee := false
var paliers_dits: Array = []
var arret_evalue := false
var ecart := 0.0
var notes: Array = []
var _bip := 0.0
var _fin := -1.0
var _replace := false # vrai si le train a été replacé : la note est déjà comptée
## Station dépassée : le jeu ne ramène JAMAIS le train. La faute est notée, le PCC dit de
## poursuivre jusqu'à la station suivante. Sur demande au PCC (bouton Radio, à l'arrêt),
## le joueur peut reculer lui-même au levier jusqu'au repère (RECUL_MAX m au plus).
const RECUL_MAX := 150.0
var depassee: Dictionary = {} # {"indice", "nom", "r_repere"} : dernière station dépassée
var recul := false # recul autorisé en cours
var _repere_signale := false # arrêt après le repère déjà compté pour cet arrêt
## Voyageurs animés (passengers/branchement_voyageurs.gd) : objet ayant restants_joueur() ->
## int (voyageurs qui montent ou descendent encore de la rame du joueur), ou null. Le temps
## d'arrêt s'allonge tant qu'il en reste (foule) ; la fermeture reste possible (le conducteur
## décide : fermer sur une personne qui monte est une faute, voir PersonneMalvoyante).
var voyageurs: Object = null
var _attente_voyageurs := false


func voyageurs_restants() -> int:
	if voyageurs == null or not is_instance_valid(voyageurs) or not voyageurs.has_method("restants_joueur"):
		return 0
	return int(voyageurs.call("restants_joueur"))


func _init(session: SessionConduite) -> void:
	s = session


func arret_vise() -> Dictionary:
	return s.trajet.arrets[indice] if indice < s.trajet.arrets.size() else {}


func distance_repere() -> float:
	var a := arret_vise()
	return INF if a.is_empty() else a["r_repere"] - s.dyn.position


func commencer_embarquement() -> void:
	embarquement = true
	arret_evalue = true
	ecart = 0.0
	temps_arret_restant = s.trajet.temps_arret_s


func avancer_temps(dt: float) -> void:
	if embarquement and s.portes.ouvertes():
		var avant := temps_arret_restant
		temps_arret_restant = maxf(temps_arret_restant - dt, 0.0)
		var dernier: bool = arret_vise().get("dernier", false)
		if avant > 0.0 and temps_arret_restant <= 0.0 and not dernier:
			if voyageurs_restants() > 0:
				_attente_voyageurs = true # foule : on attend la fin de la montée
				s.dire("Des voyageurs montent encore. Attendez la fin de la montée.", SessionConduite.PRIO_GUIDAGE, "conseil")
			else:
				s.dire("Vous pouvez fermer les portes.", SessionConduite.PRIO_GUIDAGE, "conseil")
		elif _attente_voyageurs and temps_arret_restant <= 0.0 and voyageurs_restants() == 0:
			_attente_voyageurs = false
			if not dernier:
				s.dire("Les derniers voyageurs sont montés. Vous pouvez fermer les portes.", SessionConduite.PRIO_GUIDAGE, "conseil")
	if _fin > 0.0:
		_fin -= dt
		if _fin <= 0.0:
			s.terminer()


## Appelé à chaque pas, après le mouvement du train.
func surveiller(dt: float, etait_en_marche: bool) -> void:
	var a := arret_vise()
	if a.is_empty() or embarquement:
		return
	var d := distance_repere()
	if not approche_annoncee and d < DISTANCE_ANNONCE:
		approche_annoncee = true
		s.station_approche.emit(a)
		s.dire("%s, dans %d mètres. Quai à %s." % [a["nom"], int(round(d / 10.0) * 10.0), a["cote"]], SessionConduite.PRIO_GUIDAGE, "station")
	if recul and s.dyn.est_arrete() and d > -EvaluationArret.tolerance(s.notation):
		_finir_recul()
	if not s.dyn.est_arrete():
		arret_evalue = false
		_guider(d, dt)
	elif etait_en_marche and absf(d) < ZONE_ARRET:
		_evaluer_arret(d)
	if d < -30.0 and not recul:
		_station_depassee(a, d)


## Le train a passé la station sans s'y arrêter. Rien n'est imposé : on vise la suivante.
func _station_depassee(a: Dictionary, d: float) -> void:
	if a.get("dernier", false):
		# Pas de station après : il faut s'arrêter puis reculer (le heurtoir est plus loin).
		if not _repere_signale:
			_repere_signale = true
			s.consequences.faute("depassement_repere", "Vous avez dépassé %s, la dernière station. Arrêtez-vous, puis appelez le PCC avec le bouton Radio pour reculer." % a["nom"])
		return
	depassee = {"indice": indice, "nom": a["nom"], "r_repere": a["r_repere"]}
	notes.append({"station": a["nom"], "ecart_m": snappedf(-d, 0.1), "note": 0, "mention": "Station dépassée"})
	_passer_a(indice + 1)
	s.consequences.faute("station_brulee", "Station %s dépassée." % a["nom"])
	var b := arret_vise()
	if not b.is_empty():
		s.dire("Prochaine station : %s." % b["nom"], SessionConduite.PRIO_GUIDAGE, "station")


func _passer_a(i: int) -> void:
	indice = i
	approche_annoncee = false
	paliers_dits.clear()
	arret_evalue = false
	_repere_signale = false


## Réponse possible du PCC à une demande de recul : "ok", "loin" (trop loin) ou "" (rien à faire).
func possibilite_recul() -> String:
	if not s.dyn.est_arrete() or recul or embarquement:
		return ""
	var d := distance_repere()
	if d < -EvaluationArret.tolerance(s.notation) and d != INF:
		return "ok" if -d <= RECUL_MAX else "loin"
	if not depassee.is_empty() and int(depassee["indice"]) == indice - 1:
		var ecart_recul := s.dyn.position - float(depassee["r_repere"])
		return "ok" if ecart_recul <= RECUL_MAX else "loin"
	return ""


## Recul autorisé par le PCC : le levier fait reculer le train (10 km/h au plus).
func commencer_recul() -> void:
	if possibilite_recul() != "ok":
		return
	if distance_repere() >= -EvaluationArret.tolerance(s.notation) and not depassee.is_empty():
		# On revient à la station dépassée : sa note « dépassée » est retirée (la faute reste).
		for i in range(notes.size() - 1, -1, -1):
			if notes[i].get("mention", "") == "Station dépassée" and notes[i]["station"] == depassee["nom"]:
				notes.remove_at(i)
				break
		_passer_a(int(depassee["indice"]))
		approche_annoncee = true
		depassee = {}
	recul = true
	s.dyn.sens = -1.0
	s.manip.placer(Manipulateur.NEUTRE)
	s.dire("Marche arrière. Levier vers le haut : le train recule, 10 kilomètres heure au plus. Arrêtez-vous au repère de %s." % arret_vise()["nom"], SessionConduite.PRIO_GUIDAGE, "conseil")


func _finir_recul() -> void:
	recul = false
	s.dyn.sens = 1.0
	s.dire("Marche avant.", SessionConduite.PRIO_GUIDAGE, "conseil")


func _guider(d: float, dt: float) -> void:
	for p in PALIERS:
		if d <= p and d > p - 15.0 and not paliers_dits.has(p):
			paliers_dits.append(p)
			var t := ("Repère dans %d mètres" % int(p)) if p == PALIERS[0] else ("%d mètres" % int(p))
			s.dire(t, SessionConduite.PRIO_GUIDAGE, "distance")
	if d < 30.0 and d > -3.0:
		_bip -= dt
		if _bip <= 0.0:
			s.son.emit("bip_repere")
			_bip = lerpf(0.15, 0.9, clampf(d / 30.0, 0.0, 1.0))


func _evaluer_arret(d: float) -> void:
	arret_evalue = true
	ecart = -d
	var a := arret_vise()
	var r := EvaluationArret.evaluer(ecart, s.notation)
	if r["ouverture_possible"]:
		s.dire(EvaluationArret.phrase(ecart, r["mention"]) + " Touchez Portes pour ouvrir, à %s." % a["cote"], SessionConduite.PRIO_GUIDAGE, "arret")
	elif ecart < 0.0:
		s.dire("Vous êtes à %d mètres avant le repère. Avancez doucement, en traction 1." % int(round(-ecart)), SessionConduite.PRIO_GUIDAGE, "arret")
	elif not _repere_signale and not recul:
		_repere_signale = true
		s.consequences.faute("depassement_repere", "Arrêt %d mètres après le repère : les portes restent fermées. Appelez le PCC avec le bouton Radio pour reculer, ou repartez vers la prochaine station." % int(round(ecart)))


func commande_portes() -> void:
	var p := s.portes
	var a := arret_vise()
	if p.ouvertes():
		if a.get("dernier", false):
			s.dire("C'est la fin du trajet.", SessionConduite.PRIO_GUIDAGE, "portes")
		elif temps_arret_restant > 0.5:
			s.dire("Attendez encore %d secondes : les voyageurs montent et descendent." % int(ceil(temps_arret_restant)), SessionConduite.PRIO_GUIDAGE, "portes")
		else:
			p.fermer()
			s.son.emit("sonnerie_fermeture")
			s.dire("Fermeture des portes.", SessionConduite.PRIO_GUIDAGE, "portes")
	elif p.en_mouvement():
		s.dire("Les portes sont en mouvement, patientez.", SessionConduite.PRIO_GUIDAGE, "portes")
	elif not s.dyn.est_arrete():
		s.dire("Arrêtez complètement le train avant d'ouvrir les portes.", SessionConduite.PRIO_GUIDAGE, "portes")
	elif a.is_empty() or not arret_evalue or absf(distance_repere()) > EvaluationArret.tolerance(s.notation):
		s.dire("Les portes restent fermées : le train n'est pas au repère d'arrêt.", SessionConduite.PRIO_GUIDAGE, "portes")
	else:
		var r := EvaluationArret.evaluer(ecart, s.notation)
		if not _replace:
			notes.append({"station": a["nom"], "ecart_m": snappedf(ecart, 0.01), "note": r["note"], "mention": r["mention"]})
		_replace = false
		p.ouvrir(a["cote"])
		s.son.emit("portes_ouverture")
		s.dire("Ouverture à %s." % a["cote"], SessionConduite.PRIO_GUIDAGE, "portes")
		embarquement = true
		temps_arret_restant = s.trajet.temps_arret_s
		if a.get("dernier", false):
			var fin := "Terminus, %s. Tout le monde descend." if a.get("terminus", false) else "%s : fin du trajet d'essai. Bravo !"
			s.dire(fin % a["nom"], SessionConduite.PRIO_GUIDAGE, "fin")
			_fin = 6.0


func sur_portes(etat: int, _cote: String) -> void:
	if etat == Portes.Etat.FERMETURE:
		s.son.emit("portes_fermeture")
	elif etat == Portes.Etat.FERMEES and embarquement:
		embarquement = false
		_attente_voyageurs = false
		depassee = {}
		_passer_a(indice + 1)
		var a := arret_vise()
		if not a.is_empty():
			s.dire("Portes fermées. Vous pouvez partir vers %s. Limite %d." % [a["nom"], int(s.limite_kmh())], SessionConduite.PRIO_GUIDAGE, "portes")


func apres_repositionnement() -> void:
	arret_evalue = true
	ecart = 0.0
	approche_annoncee = true
	notes.append({"station": arret_vise()["nom"], "ecart_m": 0.0, "note": 0, "mention": "Train replacé"})
	_replace = true


func note_moyenne() -> int:
	if notes.is_empty():
		return 0
	var total := 0
	for n in notes:
		total += int(n["note"])
	return int(round(float(total) / notes.size()))


func vers_dict() -> Dictionary:
	return {"indice": indice, "temps_arret_restant": temps_arret_restant, "embarquement": embarquement,
		"approche_annoncee": approche_annoncee, "paliers_dits": paliers_dits,
		"arret_evalue": arret_evalue, "ecart": ecart, "notes": notes, "fin": _fin,
		"depassee": depassee, "recul": recul}


func depuis_dict(d: Dictionary) -> void:
	indice = int(d.get("indice", 0))
	temps_arret_restant = d.get("temps_arret_restant", 0.0)
	embarquement = d.get("embarquement", false)
	approche_annoncee = d.get("approche_annoncee", false)
	paliers_dits = d.get("paliers_dits", [])
	arret_evalue = d.get("arret_evalue", false)
	ecart = d.get("ecart", 0.0)
	notes = d.get("notes", [])
	_fin = d.get("fin", -1.0)
	depassee = d.get("depassee", {})
	recul = bool(d.get("recul", false))
