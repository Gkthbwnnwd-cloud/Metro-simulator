class_name ControleSignaux
extends RefCounted
## Signaux vus par le joueur : annonces vocales du prochain signal et constat du
## franchissement d'un signal fermé (faute comptée dans le bilan, la radio PCC réagit).
## Conduite libre : AUCUN freinage automatique ; derrière un signal fermé, il y a une rame,
## et la percuter est un accident (core/consequences.gd). Point d'arrêt informatif :
## SessionConduite.arret_impose_r.
##
## Appelé à chaque pas physique APRÈS session.avancer() et AVANT la mise à jour de
## l'occupation (les feux vus sont ceux d'avant le mouvement : le canton dans lequel le
## joueur entre ne devient rouge qu'ensuite, à cause de lui-même).

const DISTANCE_ANNONCE := 150.0 # m (augmentée à grande vitesse : temps de réaction)
const TEMPS_REACTION := 6.0 # s de marche ajoutées à la distance de freinage pour l'annonce
const MARGE_ARRET := 5.0 # m avant le signal : point d'arrêt (information)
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
		if signalisation.consommer_autorisation(str(sig["id"])):
			continue # franchissement autorisé par le PCC (marche à vue)
		if int(sig["etat"]) == Signalisation.Etat.ARRET:
			session.son.emit("alerte")
			session.consequences.faute("signal_ferme", "Signal fermé %s franchi." % sig["id"])
			return


## Étape 2 (après la mise à jour des cantons) : annonce vocale du prochain signal.
func annoncer() -> void:
	var sig := prochain_signal()
	if sig.is_empty():
		session.arret_impose_r = INF
		return
	var d := float(sig["distance"])
	var etat := int(sig["etat"])
	# Point d'arrêt avant un signal fermé (information pour la radio et l'aide).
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
