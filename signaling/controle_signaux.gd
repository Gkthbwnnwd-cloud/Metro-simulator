class_name ControleSignaux
extends RefCounted
## Signaux vus par le joueur : annonces vocales du prochain signal, contrôle de
## franchissement (freinage d'urgence automatique + erreur expliquée) et point d'arrêt
## pour le limiteur du mode simple (SessionConduite.arret_impose_r).
##
## Appelé à chaque pas physique APRÈS session.avancer() et AVANT la mise à jour de
## l'occupation (les feux vus sont ceux d'avant le mouvement : le canton dans lequel le
## joueur entre ne devient rouge qu'ensuite, à cause de lui-même).

const DISTANCE_ANNONCE := 150.0 # m (augmentée à grande vitesse : temps de réaction)
const TEMPS_REACTION := 6.0 # s de marche ajoutées à la distance de freinage pour l'annonce
const MARGE_ARRET := 5.0 # m avant le signal pour le limiteur du mode simple
const TEMPS_MISE_EN_ACTION := 0.6 # s : retard du freinage d'urgence (contrôle de franchissement)
const SAUT_MAX := 30.0 # m : au-delà, la tête a été replacée (repositionner), pas franchie

var session: SessionConduite
var signalisation: Signalisation
## Annonce aussi chaque signal vert à 150 m (sinon : seulement quand un signal annoncé
## fermé ou en avertissement repasse au vert, pour ne pas saturer la voix).
var annoncer_voie_libre := false

var _pk_avant := NAN
var _suivi := "" # id du prochain signal suivi
var _etat_dit := -1 # dernier état annoncé pour ce signal (-1 : rien dit)


func _init(p_session: SessionConduite, p_signalisation: Signalisation) -> void:
	session = p_session
	signalisation = p_signalisation


func pk_tete() -> float:
	return session.trajet.pk_de_r(session.dyn.position)


func sens() -> int:
	return session.trajet.sens


## Prochain signal du joueur (copie + distance) : pour l'écran et les tests.
func prochain_signal() -> Dictionary:
	return signalisation.prochain_signal(sens(), pk_tete())


## Les deux étapes d'un coup (tests, ou sans trafic entre les deux).
func avancer(_dt: float) -> void:
	verifier()
	annoncer()


## Étape 1 (avant la mise à jour des cantons) : signal fermé franchi ou trop proche.
func verifier() -> void:
	var pk := pk_tete()
	if is_nan(_pk_avant) or absf(pk - _pk_avant) > SAUT_MAX:
		_pk_avant = pk
	_controler_franchissement(_pk_avant, pk)
	_pk_avant = pk


func _controler_franchissement(pk0: float, pk1: float) -> void:
	for sig in signalisation.signaux_franchis(sens(), pk0, pk1):
		if int(sig["etat"]) == Signalisation.Etat.ARRET:
			_urgence("Vous avez franchi le signal fermé %s : le canton suivant est occupé par une autre rame." % sig["id"])
			return
	# Contrôle de franchissement : trop vite pour s'arrêter avant un signal fermé.
	var dyn := session.dyn
	var ferme := signalisation.signal_ferme_devant(sens(), pk1, 400.0)
	if ferme.is_empty() or dyn.urgence or dyn.est_arrete():
		return
	var v := dyn.vitesse
	var arret_possible := v * TEMPS_MISE_EN_ACTION + v * v / (2.0 * dyn.spec.freinage_urgence * 0.9) + 0.5
	if float(ferme["distance"]) <= arret_possible:
		_urgence("Le train arrivait trop vite sur le signal fermé %s : il n'aurait pas pu s'arrêter avant." % ferme["id"])


func _urgence(cause: String) -> void:
	var dyn := session.dyn
	if not dyn.urgence:
		dyn.declencher_urgence()
		session.son.emit("urgence")
	session.dire("Freinage d'urgence automatique : signal fermé.", SessionConduite.PRIO_SECURITE, "urgence")
	session.signaler_erreur("signal_ferme", "Signal fermé",
		cause + " Pour l'éviter : dès que la voix annonce « Signal fermé », freinez et arrêtez-vous avant le signal, puis attendez qu'il passe au vert.")


## Étape 2 (après la mise à jour des cantons) : annonce vocale du prochain signal.
func annoncer() -> void:
	var sig := prochain_signal()
	if sig.is_empty():
		session.arret_impose_r = INF
		return
	var d := float(sig["distance"])
	var etat := int(sig["etat"])
	# Mode simple : point d'arrêt avant un signal fermé (le limiteur freine tout seul).
	session.arret_impose_r = session.dyn.position + d - MARGE_ARRET if etat == Signalisation.Etat.ARRET else INF
	if str(sig["id"]) != _suivi:
		_suivi = str(sig["id"])
		_etat_dit = -1
	var v := session.dyn.vitesse
	var portee := maxf(DISTANCE_ANNONCE, v * TEMPS_REACTION + session.dyn.distance_freinage(1.0))
	if d > portee or etat == _etat_dit:
		return
	var metres := maxi(10, int(round(d / 10.0) * 10.0))
	match etat:
		Signalisation.Etat.ARRET:
			session.dire("Signal fermé à %d mètres." % metres, SessionConduite.PRIO_SECURITE, "signal")
		Signalisation.Etat.AVERTISSEMENT:
			session.dire("Signal avertissement à %d mètres : le suivant est fermé, ralentissez." % metres, SessionConduite.PRIO_GUIDAGE, "signal")
		_:
			if _etat_dit != -1 or annoncer_voie_libre:
				var suite := " Vous pouvez repartir." if session.dyn.est_arrete() else ""
				session.dire("Signal voie libre." + suite, SessionConduite.PRIO_GUIDAGE, "signal")
	_etat_dit = etat
