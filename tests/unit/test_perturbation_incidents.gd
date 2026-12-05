extends "res://tests/test_case.gd"
## Incidents (demande 9) : signal en panne (marche à vue), rame en panne devant, malaise,
## signal d'alarme, colis suspect, coupure de courant : déclenchement, radio PCC, annonces,
## procédure, fin et ligne au bilan ; mode de jeu et tirage au hasard.

const Fab := preload("res://tests/fixtures/fabrique.gd")

var messages: Array[String] = []
var annonces: Array = []


func _monter() -> Array:
	var s := Fab.session()
	s.message.connect(func(m, _p, _c): messages.append(m))
	var radio := RadioPcc.new(s)
	s.radio = radio
	s.evenement.connect(radio.sur_evenement)
	var sig := Signalisation.creer(s.trajet.ligne)
	var tr := Trafic.new(s.trajet.ligne, sig, Fab.spec())
	tr.voies_actives = {1: false, -1: false}
	var p := Perturbations.new(s, radio)
	p.rng.seed = 2
	p.trafic = tr
	p.annonce.connect(func(ids, _pr): annonces.append(ids[0]))
	var ctrl := ControleSignaux.new(s, sig)
	return [s, p, tr, ctrl]


func _joueur(s: SessionConduite) -> Dictionary:
	return {"id": "joueur", "sens": s.trajet.sens, "pk_tete": s.trajet.pk_de_r(s.dyn.position), "longueur": s.trajet.longueur_train, "vitesse": s.dyn.vitesse}


## Fait avancer tout le monde (session, contrôle des signaux, trafic, perturbations).
func _pas(m: Array, duree: float) -> void:
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	var tr: Trafic = m[2]
	var ctrl: ControleSignaux = m[3]
	for i in int(duree * 60.0):
		s.avancer(1.0 / 60.0)
		ctrl.verifier()
		tr.avancer(1.0 / 60.0, _joueur(s))
		ctrl.annoncer()
		p.avancer(1.0 / 60.0)
		s.radio.avancer(1.0 / 60.0)
		s.limites_temporaires = p.limites_r()


## Conduite simple jusqu'à s'arrêter la tête au pk `cible` (vitesse de croisière `kmh`).
func _conduire_jusqu_a(m: Array, cible: float, kmh: float = 40.0) -> void:
	var s: SessionConduite = m[0]
	for k in 60 * 300:
		var reste := (cible - s.trajet.pk_de_r(s.dyn.position)) * s.trajet.sens
		var v := s.dyn.vitesse
		var v_ok := sqrt(maxf(2.0 * 0.8 * maxf(reste, 0.0), 0.0))
		if reste < 0.5 and s.dyn.est_arrete():
			break
		if reste < 1.0 or v > v_ok:
			s.placer_cran(Manipulateur.index_de("F3"))
		elif v * 3.6 < kmh - 3.0 and v < v_ok - 1.0:
			s.placer_cran(Manipulateur.index_de("T2"))
		else:
			s.relacher_manipulateur()
		_pas(m, 1.0 / 60.0)
	s.relacher_manipulateur()
	_pas(m, 0.5)


func _partir(m: Array) -> void:
	var s: SessionConduite = m[0]
	Fab.avancer(s, s.trajet.temps_arret_s + 0.5)
	s.commande_portes()
	Fab.avancer(s, 6.0)


## Signal en panne : arrêt devant, appel radio, autorisation, marche à vue 15 km/h sans faute.
func test_signal_en_panne_marche_a_vue() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	var tr: Trafic = m[2]
	_partir(m)
	verifier(p.declencher("signal_panne"), "panne déclenchée")
	var id := str(p.incident["signal"])
	verifier_egal(int(tr.signalisation.signal_par_id(id)["etat"]), Signalisation.Etat.ARRET, "signal fermé")
	verifier(s.radio.journal.any(func(j): return str(j).contains("Panne de signalisation") or str(j) == "pcc_panne_signal_annonce"), "radio du PCC")
	verifier(annonces.has("ann_panne_signal"), "annonce aux voyageurs")
	# Le joueur roule puis s'arrête 20 m avant le signal.
	var pk_sig := float(p.incident["pk_signal"])
	verifier(pk_sig < 1100.0, "signal avant Bravo (%.0f)" % pk_sig)
	_conduire_jusqu_a(m, pk_sig - 20.0)
	verifier(s.dyn.est_arrete(), "arrêté devant le signal")
	verifier_egal(str(p.incident["phase"]), "arret", "phase : arrêt au signal")
	s.radio.appel()
	verifier_egal(str(p.incident["phase"]), "marche_vue", "autorisation donnée par radio")
	verifier(p.limites_r().any(func(l): return float(l["kmh"]) == 15.0), "marche à vue 15 km/h")
	# Marche à vue jusqu'à Bravo (arrêt voyageurs), puis jusqu'au signal suivant.
	_conduire_jusqu_a(m, 1243.5, 12.0)
	s.commande_portes()
	_pas(m, s.trajet.temps_arret_s + 4.0)
	s.commande_portes()
	_pas(m, 6.0)
	_conduire_jusqu_a(m, 1290.0, 12.0)
	verifier(not s.erreurs.has("signal_ferme"), "signal franchi avec autorisation : pas de faute (%s)" % [s.erreurs])
	verifier_egal(str(p.incident.get("phase", "")), "reparation", "fin de marche à vue après le canton")
	_pas(m, Perturbations.DUREE_REPARATION_SIGNAL + 2.0)
	verifier(not p.actif(), "incident terminé")
	verifier(bool(p.historique[0]["ok"]), "bien géré : %s" % [p.historique])
	verifier(not bool(tr.signalisation.cantons[int(tr.signalisation.signal_par_id(id)["canton"])]["ferme"]), "signal réparé (canton rouvert)")


## Franchir le signal en panne sans autorisation : faute, incident mal géré.
func test_signal_en_panne_franchi_sans_autorisation() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	_partir(m)
	verifier(p.declencher("signal_panne"), "panne déclenchée")
	var pk_sig := float(p.incident["pk_signal"])
	_conduire_jusqu_a(m, pk_sig + 30.0, 30.0)
	verifier(s.erreurs.has("signal_ferme"), "faute : signal fermé franchi")
	verifier(s.radio.fautes_graves.has("signal"), "le PCC crie")
	_conduire_jusqu_a(m, 1243.5, 12.0)
	s.commande_portes()
	_pas(m, s.trajet.temps_arret_s + 4.0)
	s.commande_portes()
	_pas(m, 6.0)
	_conduire_jusqu_a(m, 1290.0, 12.0)
	_pas(m, Perturbations.DUREE_REPARATION_SIGNAL + 2.0)
	verifier(not p.historique.is_empty() and not bool(p.historique[0]["ok"]), "incident mal géré au bilan")


func test_rame_en_panne_devant() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	var tr: Trafic = m[2]
	_partir(m)
	verifier(p.declencher("rame_panne"), "rame en panne")
	var r := tr.rame_par_id(str(p.incident["rame"]))
	verifier(r != null and r.etat == RameTrafic.Etat.BLOQUEE, "une rame immobilisée devant")
	verifier(annonces.has("ann_train_panne"), "annonce aux voyageurs")
	verifier(s.radio.journal.any(func(j): return str(j).contains("en panne") or str(j) == "pcc_rame_panne"), "radio du PCC")
	_pas(m, Perturbations.DUREE_PANNE_RAME[1] + 5.0)
	verifier(not p.actif(), "la rame repart : fin")
	verifier(annonces.has("rame_repart"), "« Votre train va repartir »")
	verifier(bool(p.historique[0]["ok"]), "attente sans faute")


## Malaise à quai : appel du PCC, rame retenue, secours, autorisation de repartir.
func test_malaise_voyageur() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	_partir(m)
	verifier(p.declencher("malaise"), "malaise prévu à la prochaine station")
	p.sur_ouverture(s.arrets.indice)
	verifier_egal(str(p.incident["phase"]), "signale", "interphone : malaise signalé")
	verifier(s.arrets.temps_arret_restant > 60.0, "la rame est retenue à quai")
	s.radio.appel()
	verifier_egal(str(p.incident["phase"]), "secours", "le conducteur a prévenu le PCC")
	verifier(annonces.has("rame_malaise"), "annonce « malaise voyageur »")
	p.avancer(Perturbations.DUREE_MALAISE + 1.0)
	p.avancer(0.1)
	verifier(not p.actif() and bool(p.historique[0]["ok"]), "fin, bien géré")
	verifier(s.arrets.temps_arret_restant <= 3.0, "autorisé à repartir")


func test_malaise_non_signale() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	_partir(m)
	p.declencher("malaise")
	p.sur_ouverture(s.arrets.indice)
	p.avancer(Perturbations.ATTENTE_APPEL + 1.0)
	verifier(s.radio.journal.any(func(j): return str(j).contains("on me signale") or str(j) == "pcc_malaise_signale"), "le PCC appelle lui-même")
	p.avancer(Perturbations.DUREE_MALAISE + 1.0)
	p.avancer(0.1)
	verifier(not p.historique.is_empty() and not bool(p.historique[0]["ok"]), "malaise non signalé : noté au bilan")


## Signal d'alarme en marche : continuer jusqu'à la station, vérifier, rendre compte.
func test_signal_d_alarme() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	_partir(m)
	verifier(p.declencher("signal_alarme"), "alarme prévue")
	s.placer_cran(Manipulateur.index_de("T2"))
	for k in 60 * 40:
		_pas(m, 1.0 / 60.0)
		if str(p.incident.get("phase", "")) == "vers_station":
			break
	verifier_egal(str(p.incident.get("phase", "")), "vers_station", "alarme déclenchée en marche")
	verifier(messages.any(func(x): return x.contains("continuez jusqu'à la prochaine station")), "consigne : aller jusqu'à la station")
	verifier(annonces.has("rame_signal_alarme"), "annonce voyageurs")
	p.sur_ouverture(s.arrets.indice)
	verifier_egal(str(p.incident["phase"]), "verification", "vérification à quai")
	s.radio.appel()
	verifier(not p.actif() and bool(p.historique[0]["ok"]), "compte rendu au PCC, incident terminé")


## Colis suspect : la station est retirée des arrêts, traversée à 30 km/h, rames du jeu aussi.
func test_colis_suspect_station_fermee() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	var tr: Trafic = m[2]
	_partir(m)
	var avant := s.trajet.arrets.size()
	verifier(p.declencher("colis_suspect"), "colis déclenché")
	verifier_egal(s.trajet.arrets.size(), avant - 1, "station retirée des arrêts")
	verifier_egal(str(s.arrets.arret_vise()["nom"]), "Charlie", "prochain arrêt : la station d'après")
	verifier(tr.stations_fermees.has("b"), "les rames du jeu ne s'y arrêtent pas")
	verifier(p.limites_r().any(func(l): return float(l["kmh"]) == 30.0), "traversée à 30 km/h")
	verifier(p.texte_ecran("b").contains("STATION FERMÉE"), "écran du quai")
	verifier(annonces.has("ann_colis_b") or annonces.size() > 0, "annonce aux voyageurs")
	var r := tr.ajouter_rame(1, 1000.0)
	for k in 60 * 60:
		tr.avancer(1.0 / 60.0, {})
	verifier(r.etat != RameTrafic.Etat.QUAI or r.station_quai != "b", "la rame du jeu ne s'arrête pas à la station fermée")
	verifier(r.pk_tete() > 1260.0, "elle l'a traversée")


func test_coupure_de_courant() -> void:
	var m := _monter()
	var s: SessionConduite = m[0]
	var p: Perturbations = m[1]
	var tr: Trafic = m[2]
	_partir(m)
	verifier(p.declencher("coupure_courant"), "coupure prévue")
	s.placer_cran(Manipulateur.index_de("T2"))
	_pas(m, 20.0)
	verifier_egal(str(p.incident.get("phase", "")), "coupe", "courant coupé")
	verifier(not s.courant_traction and tr.courant_coupe, "plus de traction, rames du jeu arrêtées")
	verifier(annonces.has("ann_coupure_courant"), "annonce voyageurs")
	var v := s.vitesse_kmh()
	_pas(m, 5.0)
	verifier(s.vitesse_kmh() <= v + 0.1, "la traction ne répond plus")
	s.placer_cran(Manipulateur.index_de("F3"))
	_pas(m, Perturbations.DUREE_COUPURE)
	verifier(s.courant_traction and not tr.courant_coupe, "courant rétabli")
	verifier(not p.actif() and not p.historique.is_empty(), "incident terminé")


## Mode de jeu : l'incident choisi arrive au premier départ ; « normal » : rare ; « hasard » : fréquent.
func test_modes_de_jeu() -> void:
	for mode in Perturbations.TYPES:
		if mode == "interruption":
			continue # ligne de test sans station de demi-tour (voir test_perturbation_retournement)
		var m := _monter()
		var s: SessionConduite = m[0]
		var p: Perturbations = m[1]
		p.regler_mode(mode)
		_partir(m)
		p.sur_depart(0)
		verifier(p.actif() and str(p.incident["type"]) == mode, "mode %s : incident au premier départ" % mode)
	var compte := {"normal": 0, "hasard": 0}
	for mode in ["normal", "hasard"]:
		for k in 200:
			var m := _monter()
			var p: Perturbations = m[1]
			p.rng.seed = k
			p.regler_mode(mode)
			(m[0] as SessionConduite).arrets.indice = 1
			p.sur_depart(0)
			if p.actif():
				compte[mode] += 1
	verifier_entre(float(compte["normal"]), 2.0, 25.0, "normal : rare (%d sur 200)" % compte["normal"])
	verifier_entre(float(compte["hasard"]), 40.0, 110.0, "hasard : fréquent (%d sur 200)" % compte["hasard"])
	var p2: Perturbations = _monter()[1]
	p2.regler_mode("n_importe_quoi")
	verifier_egal(p2.mode, "normal", "mode inconnu (ancienne sauvegarde) : normal")


## Chaque clip de perturbation existe dans le catalogue des voix avec le texte exact du jeu.
func test_clips_dans_le_catalogue() -> void:
	var cat := CatalogueVoix.new()
	var ids: Array[String] = []
	for k in Perturbations.TEXTES.keys():
		ids.append(str(k))
	for st in ["place_d_italie", "corvisart"]:
		for v in [1, 2]:
			ids.append("pcc_interruption_v%d_%s" % [v, st])
			ids.append("ann_interruption_v%d_%s" % [v, st])
			ids.append("quai_interruption_v%d_%s" % [v, st])
		ids.append("ann_terminus_partiel_" + st)
	for st in Perturbations.NOMS_STATIONS.keys():
		ids.append("pcc_colis_" + st)
		ids.append("ann_colis_" + st)
	for id in ids:
		verifier(cat.contient(id), "clip %s fabriqué" % id)
		if cat.contient(id):
			verifier_egal(cat.texte(id), Perturbations.texte_clip(id), "texte identique : " + id)
	for id in ["pcc_malaise", "pcc_malaise_fin", "pcc_signal_alarme", "pcc_autorise_repartir", "pcc2_coupure_incident",
			"pcc2_courant_retabli", "pcc_marche_vue_fin", "rame_malaise", "rame_signal_alarme", "rame_repart"]:
		verifier(cat.contient(id), "clip existant %s" % id)
