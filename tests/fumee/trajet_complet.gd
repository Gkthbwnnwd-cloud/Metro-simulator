extends SceneTree
## Essai « fumée » du jeu entier, sans affichage : la vraie scène principale (game/main.tscn),
## un pilote automatique qui conduit Nation → Denfert-Rochereau, s'arrête à chaque repère,
## ouvre et ferme les portes, fait le changement de cabine et revient vers Nation.
## Relève à chaque arrêt le nombre d'objets et de nœuds (fuites) et la mémoire statique.
## Usage : G --headless --fixed-fps 60 -s tests/fumee/trajet_complet.gd
## Variables : FUMEE_TRAJET (défaut nation_denfert_rochereau), FUMEE_SENS_RETOUR (0 : pas de
## demi-tour), FUMEE_MAX_S (temps de jeu maximal), FUMEE_HEURE (secondes depuis minuit).

var main: Node
var etape := "attente"
var t_jeu := 0.0
var t_etape := 0.0
var releves: Array = []
var max_s := 4000.0
var retour := true
var demi_tours := 0
var _derniere_r := -1.0
var _stagne := 0.0
var _depart: Array = []
var _au_signal := 0.0


func _initialize() -> void:
	max_s = float(OS.get_environment("FUMEE_MAX_S")) if OS.get_environment("FUMEE_MAX_S") != "" else 4000.0
	retour = OS.get_environment("FUMEE_SENS_RETOUR") != "0"
	var trajet := OS.get_environment("FUMEE_TRAJET")
	var heure := OS.get_environment("FUMEE_HEURE")
	if OS.get_environment("FUMEE_ACCEL") != "":
		Engine.time_scale = float(OS.get_environment("FUMEE_ACCEL"))
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_depart = [trajet if trajet != "" else "nation_denfert_rochereau",
		{"heure_s": float(heure) if heure != "" else 43200.0}]
	if OS.get_environment("FUMEE_PERTURBATION") != "":
		(_depart[1] as Dictionary)["perturbation"] = OS.get_environment("FUMEE_PERTURBATION")


func _releve(quoi: String) -> void:
	var r := {"t": int(t_jeu), "quoi": quoi,
		"objets": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"noeuds": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphelins": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"ressources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"mem_mo": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)}
	releves.append(r)
	print("RELEVE ", JSON.stringify(r))


func _physics_process(delta: float) -> bool:
	t_jeu += delta
	t_etape += delta
	if not _depart.is_empty() and t_jeu > 0.1: # après le démarrage hors web de main.gd
		main.call("demarrer", _depart[0], _depart[1])
		_depart = []
	var s = main.get("session")
	if s == null:
		if t_jeu > 5.0:
			print("FUMEE FIN : plus de session")
			_finir()
		return false
	if t_jeu > max_s:
		print("FUMEE FIN : temps maximal, etape ", etape, " r ", s.dyn.position)
		_finir()
		return false
	var term = main.get("terminus")
	if term != null and term.terminus != null and term.terminus.actif():
		_piloter_terminus(s, term)
		return false
	if s.termine:
		print("FUMEE FIN : trajet terminé")
		_finir()
		return false
	if not s.erreur_en_cours.is_empty():
		print("FUMEE erreur de conduite : ", s.erreur_en_cours.get("code"))
		s.acquitter_erreur()
	_piloter(s)
	return false


func _piloter_terminus(s, term) -> void:
	if etape != "terminus":
		etape = "terminus"
		t_etape = 0.0
		_releve("terminus " + str(s.trajet.id))
		if not retour or demi_tours >= 1:
			term.executer("terminer")
			return
	_cran(s, 0) # manipulateur au neutre : la sortie de cabine est possible
	var pt = main.get("pieton")
	if term.terminus.etape == "marche" and term.terminus.attente == INF and pt != null and pt.dehors:
		# Le joueur marche lui-même jusqu'à la cabine arrière (agent Piéton), puis touche Entrer.
		if t_etape > 3.0:
			print("FUMEE piéton : entrée dans la cabine arrière")
			pt.entrer(false)
			t_etape = 0.0
		return
	if t_etape > 1.0 and term.terminus.attente <= 0.0:
		t_etape = 0.0
		var avant: String = term.terminus.etape
		term.executer("terminus")
		print("FUMEE terminus : ", avant, " -> ", term.terminus.etape)
		if avant == "depart":
			demi_tours += 1
			etape = "quai"
			_releve("demi-tour fait " + str(s.trajet.id))


func _piloter(s) -> void:
	var p = s.portes
	var a = s.arrets
	if a.embarquement and p.ouvertes():
		if etape != "quai":
			etape = "quai"
			t_etape = 0.0
		if t_etape > 3.0 and fmod(t_etape, 1.0) < 1.0 / 60.0 * Engine.time_scale:
			s.commande_portes()
		return
	if not p.fermees():
		return
	etape = "route"
	if s.radio != null and not (s.radio.get("attente") as Dictionary).is_empty():
		s.radio_bien_recu()
	var d: float = a.distance_repere()
	var signal_r: float = s.arret_impose_r - s.dyn.position - 8.0 # signal fermé devant : on s'y arrête
	if signal_r < d:
		d = signal_r
		if d < 1.5 and s.dyn.vitesse < 0.3:
			_cran(s, -4)
			_au_signal += 1.0 / 60.0 * Engine.time_scale
			var term = main.get("terminus")
			if term != null and _au_signal > 5.0: # aiguille à demander, puis confirmer
				_au_signal = 0.0
				if term.etat_aiguille_devant() == "confirmer":
					term.confirmer_aiguille()
				else:
					term.bouton_aiguille()
			return
	var v: float = s.dyn.vitesse
	if d == INF:
		_cran(s, -4)
		return
	if absf(d) < 1.0 and v < 0.3:
		_cran(s, -4)
		if s.dyn.est_arrete():
			_releve("arret " + str(a.arret_vise().get("nom", "")))
			s.commande_portes()
		return
	var lim: float = s.limite_kmh() / 3.6 - 1.5
	var freinage := v * v / (2.0 * 0.7) + v * 0.6 + 0.5
	if d <= freinage:
		_cran(s, -3 if d > 3.0 else -2)
		if v < 0.6 and d > 0.4:
			_cran(s, 1)
	elif v < minf(lim, sqrt(maxf(d, 0.0)) * 1.2 + 1.0):
		_cran(s, 4 if v < lim - 3.0 or v < 1.0 else 1) # plein cran au démarrage (rampe du viaduc)
	else:
		_cran(s, 0)
	# Garde-fou : train immobile trop longtemps hors station.
	if absf(s.dyn.position - _derniere_r) < 0.01:
		_stagne += 1.0 / 60.0 * Engine.time_scale
		if _stagne > 30.0:
			print("FUMEE bloqué à r=", s.dyn.position, " pk=", s.trajet.pk_de_r(s.dyn.position), " d=", d, " portes=", p.etat, " signal_r=", s.arret_impose_r, " v=", s.dyn.vitesse, " cran=", s.manip.cran().get("code", ""), " pente=", s.trajet.pente(s.dyn.position), " limite=", s.limite_kmh(), " urgence=", s.dyn.urgence, " erreur=", s.erreur_en_cours.get("code", ""))
			var tb = main.get("trafic")
			if tb != null and tb.get("trafic") != null:
				for r in tb.get("trafic").rames:
					print("   rame ", r.id, " sens ", r.sens, " pk ", snappedf(r.pk_tete(), 1.0), " etat ", r.etat, " fini ", r.fini, " type ", r.get("type"))
			_stagne = 0.0
	else:
		_stagne = 0.0
	_derniere_r = s.dyn.position


func _cran(s, v: int) -> void:
	var i: int = (load("res://game/commandes_externes.gd") as GDScript).call("index_pour", v)
	if s.manip.index != i:
		s.manip.placer(i)


func _finir() -> void:
	_releve("fin")
	print("FUMEE RELEVES ", JSON.stringify(releves))
	main.call("_arreter")
	quit(0)
