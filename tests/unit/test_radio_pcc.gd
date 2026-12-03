extends "res://tests/test_case.gd"
## Radio PCC : ralentissement quand une rame bloque, rappels à l'ordre, « Bien reçu »
## attendu puis relancé, cris en cas de faute grave, fréquence réglable.

const Fab := preload("res://tests/fixtures/fabrique.gd")

var paroles: Array = [] # [ids, texte, priorite]
var attentes: Array[bool] = []


func _radio(s: SessionConduite = null) -> RadioPcc:
	if s == null:
		s = Fab.session()
	paroles.clear()
	attentes.clear()
	var r := RadioPcc.new(s)
	r.rng.seed = 3
	s.radio = r
	s.evenement.connect(r.sur_evenement)
	r.parle.connect(func(ids, texte, prio): paroles.append([ids, texte, prio]))
	r.attente_reponse.connect(func(actif): attentes.append(actif))
	return r


func _avancer(r: RadioPcc, duree: float) -> void:
	for i in int(duree * 10.0):
		r.avancer(0.1)


func test_ralentissement_quand_une_rame_bloque() -> void:
	var l := Fab.ligne()
	var t := Trafic.new(l, Signalisation.creer(l), Fab.spec())
	t.voies_actives = {1: false, -1: false}
	var rame := t.ajouter_rame(1, 1100.0)
	rame.dyn.vitesse = 12.0
	var r := _radio()
	var joueur := {"id": "joueur", "sens": 1, "pk_tete": 750.0, "longueur": 90.0, "vitesse": 10.0}
	r.surveiller_trafic(t, joueur)
	verifier(r.journal.is_empty(), "rame qui roule : rien à dire")
	t.bloquer_rame(rame.id, 3.0)
	rame.dyn.vitesse = 0.0
	r.surveiller_trafic(t, joueur)
	verifier_egal(r.journal.size(), 1, "rame bloquée devant : le PCC prévient")
	verifier(str(r.journal[0]).contains("Ralentissez") or r.journal[0] == "pcc_rame_arretee", "« rame arrêtée devant vous, ralentissez »")
	verifier_egal(int(paroles[0][2]), RadioPcc.PRIO_PCC, "priorité 2 (PCC)")
	r.surveiller_trafic(t, joueur)
	verifier_egal(r.journal.size(), 1, "dit une seule fois pour cette rame")
	var loin := joueur.duplicate()
	loin["pk_tete"] = 300.0
	var r2 := _radio()
	r2.surveiller_trafic(t, loin)
	verifier(r2.journal.is_empty(), "rame à plus de 500 m : pas encore")


func test_rappel_si_portes_fermees_trop_tot() -> void:
	var s := Fab.session()
	var r := _radio(s)
	s.commande_portes() # temps d'arrêt pas fini
	verifier(r.journal.has("pcc_portes_vite"), "rappel « vous fermez les portes trop vite »")
	verifier(r.rappels.has("portes"), "rappel noté pour le bilan")
	verifier(s.portes.ouvertes(), "les portes restent ouvertes")
	s.commande_portes()
	verifier_egal(r.rappels.size(), 1, "pas répété tout de suite")
	Fab.avancer(s, s.trajet.temps_arret_s + 0.5)
	s.commande_portes()
	verifier_egal(r.rappels.size(), 1, "fermeture à la fin du temps d'arrêt : aucun rappel")


func test_retenue_rappel_restez_a_quai() -> void:
	var s := Fab.session()
	var r := _radio(s)
	r.retenue_en_cours = true
	s.commande_portes()
	verifier(r.journal.has("pcc_restez_quai"), "pendant une retenue : « restez à quai »")


func test_bien_recu_attendu_puis_relance() -> void:
	var r := _radio()
	r.retenue(120.0)
	verifier(r.journal.has("pcc_retenue_2min"), "retenue de deux minutes")
	verifier(not r.attente.is_empty(), "la radio attend « Bien reçu »")
	verifier_egal(attentes.back(), true, "bouton Bien reçu montré")
	_avancer(r, 19.0)
	verifier(not r.journal.has("pcc_rappel_radio"), "pas de relance avant 20 s")
	_avancer(r, 2.0)
	verifier(r.journal.has("pcc_rappel_radio"), "relance au bout de 20 s")
	var derniere: Array = paroles.back()[0]
	verifier(derniere.has("pcc_retenue_2min"), "la relance répète le message")
	_avancer(r, 21.0)
	verifier_egal(r.reponses_oubliees, 1, "oubli noté au bilan")
	verifier(r.attente.is_empty(), "plus d'attente après l'oubli")
	verifier_egal(attentes.back(), false, "bouton Bien reçu caché")
	verifier(r.score_consignes() < 100, "la note des consignes baisse")


func test_bien_recu_repond() -> void:
	var s := Fab.session()
	var r := _radio(s)
	r.debut_service()
	verifier(not r.attente.is_empty(), "prise de service : réponse attendue")
	s.radio_bien_recu()
	verifier(r.journal.has("conducteur_bien_recu"), "le conducteur répond « Bien reçu »")
	verifier_egal(r.reponses_donnees, 1, "réponse comptée")
	verifier(r.attente.is_empty(), "plus d'attente")
	_avancer(r, 45.0)
	verifier_egal(r.reponses_oubliees, 0, "rien d'oublié")


func test_faute_grave_cri() -> void:
	var r := _radio()
	r.faute_grave("voies")
	verifier_egal(r.journal[0], "pcc_cri_voies", "cri : descente sur les voies")
	verifier_egal(int(paroles[0][2]), RadioPcc.PRIO_CRI, "le cri passe avant tout")
	verifier(paroles[0][0].has("pcc_cri_inacceptable"), "suivi de « c'est inacceptable »")
	verifier(not r.attente.is_empty(), "le PCC attend « Bien reçu »")
	r.faute_grave("voies")
	verifier_egal(r.fautes_graves.size(), 1, "pas de répétition immédiate")


func test_signal_franchi_et_survitesse() -> void:
	var s := Fab.session()
	var r := _radio(s)
	s.signaler_erreur("signal_ferme", "Signal fermé", "Vous avez franchi le signal fermé S1.")
	verifier(r.journal.has("pcc_cri_signal"), "signal fermé franchi : cri")
	r.sur_evenement("survitesse", {"kmh": 66.0, "limite": 60.0})
	verifier(r.journal.has("pcc_ralentissez"), "survitesse : « ralentissez »")


func test_depart_portes_ouvertes() -> void:
	var s := Fab.session()
	var r := _radio(s)
	s.placer_cran(Manipulateur.index_de("T2"))
	s.avancer(1.0 / 60.0)
	verifier_egal(r.rappels.has("depart_portes"), true, "traction portes ouvertes : rappel à l'ordre")


func test_frequence_reglable() -> void:
	var r := _radio()
	r.regler_frequence("rare")
	verifier_proche(r.facteur, 0.4, 0.001, "rare")
	r.regler_frequence("frequente")
	verifier_proche(r.facteur, 2.0, 0.001, "fréquente")
	r.regler_frequence("inconnue")
	verifier_proche(r.facteur, 1.0, 0.001, "normale par défaut")
	_avancer(r, 60.0)
	verifier(r.dire_info(["pcc_intervalle"]), "information possible après un silence")
	verifier(not r.dire_info(["pcc_intervalle"]), "pas deux informations à la suite")


## Bouton Radio sans message en attente : le conducteur appelle, le PCC répond et attend
## « Bien reçu » ; un second appui répond.
func test_appel_pcc() -> void:
	var s := Fab.session()
	var r := _radio(s)
	s.radio_bien_recu()
	verifier(r.journal.has("conducteur_appel"), "le conducteur appelle le PCC")
	verifier(r.journal.has("pcc_reponse_heure"), "le PCC répond (horaire)")
	verifier(not r.attente.is_empty(), "le PCC attend « Bien reçu »")
	s.radio_bien_recu()
	verifier(r.journal.has("conducteur_bien_recu"), "second appui : « Bien reçu »")
	verifier(r.attente.is_empty(), "plus d'attente")
