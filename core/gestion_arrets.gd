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
		if avant > 0.0 and temps_arret_restant <= 0.0 and not arret_vise().get("dernier", false):
			s.dire("Vous pouvez fermer les portes.", SessionConduite.PRIO_GUIDAGE, "conseil")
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
	if not s.dyn.est_arrete():
		arret_evalue = false
		_guider(d, dt)
	elif etait_en_marche and absf(d) < ZONE_ARRET:
		_evaluer_arret(d)
	if d < -30.0 and not s.dyn.urgence:
		s.dire_une_fois("Vous avez dépassé la station %s. Freinez." % a["nom"], SessionConduite.PRIO_SECURITE, "brulee", 8.0)
		s.signaler_erreur("station_brulee", "Station dépassée",
			"Le train ne s'est pas arrêté à %s. Pour l'éviter : commencez à freiner dès que la voix annonce la station, puis suivez le décompte des mètres." % a["nom"], ["repositionner"])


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
		s.dire(EvaluationArret.phrase(ecart, r["mention"]) + " Touchez Portes pour ouvrir, côté %s." % a["cote"], SessionConduite.PRIO_GUIDAGE, "arret")
	elif ecart < 0.0:
		s.dire("Vous êtes à %d mètres avant le repère. Avancez doucement, en traction 1." % int(round(-ecart)), SessionConduite.PRIO_GUIDAGE, "arret")
	else:
		s.signaler_erreur("depassement_repere", "Repère dépassé",
			"Le train s'est arrêté %d mètres après le repère : les portes ne peuvent pas s'ouvrir. Pour l'éviter : freinez plus tôt, dès l'annonce des 50 mètres." % int(round(ecart)), ["repositionner"])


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
		s.dire("Ouverture côté %s." % a["cote"], SessionConduite.PRIO_GUIDAGE, "portes")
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
		indice += 1
		approche_annoncee = false
		paliers_dits.clear()
		arret_evalue = false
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
		"arret_evalue": arret_evalue, "ecart": ecart, "notes": notes, "fin": _fin}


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
