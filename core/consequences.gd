class_name Consequences
extends RefCounted
## Conduite libre : le jeu ne freine, ne limite et n'arrête JAMAIS le train à la place du
## joueur. Il constate seulement :
## - les fautes (excès de vitesse, courbe ou station abordée trop vite, signal fermé
##   franchi, heurt léger) : dites une fois, comptées dans le bilan, et la radio PCC réagit ;
## - les secousses en courbe trop rapide (vue et son ; jamais de déraillement) ;
## - les accidents (collision avec la rame de devant, heurtoir de l'arrière-gare) : le train s'immobilise sous le choc et le trajet se termine sur
##   l'écran « Accident ».
## Appelé à chaque pas, après le mouvement du train (SessionConduite.avancer).

const MARGE_FAUTE_KMH := 5.0 # au-delà de limite + marge : faute (une fois par dépassement)
const RAYON_COURBE_MAX := 400.0 # m : en dessous, la limite est due à la courbe
## Accélération latérale (m/s²) des secousses les plus violentes (plus de déraillement).
## Les limites de courbe sont calculées pour 0,65 m/s².
const ACCEL_LATERALE_DERAILLEMENT := 2.6
const VITESSE_TALONNAGE_KMH := 10.0 # aiguille mal placée : au-delà, déraillement
const VITESSE_HEURT_KMH := 5.0 # contact plus lent : heurt léger ; plus rapide : collision
const LONGUEUR_ARRIERE_GARE := 180.0 # m après le repère du terminus jusqu'au heurtoir
const DISTANCE_QUAI := 80.0 # m avant le repère : le train est le long du quai

const NOMS_ACCIDENTS := {
	"collision": "Collision avec la rame de devant",
	"deraillement": "Déraillement en courbe",
	"deraillement_aiguille": "Déraillement sur une aiguille mal placée",
	"heurtoir": "Heurtoir de l'arrière-gare percuté",
}

var s: SessionConduite
var _en_survitesse := false
var _heurt_en_cours := false
## Secousses en courbe (0..1), lues par la caméra de cabine (game/main.gd → monde).
var secousse := 0.0
var _t_choc := 0.0
const SEUIL_SECOUSSE := 0.9 # m/s² latéraux : au-delà de la limite de confort (0,65), ça secoue


func _init(p_session: SessionConduite) -> void:
	s = p_session


func avancer() -> void:
	if s.termine:
		return
	_vitesse()
	_courbe()
	_heurtoir()


# ---------- Fautes ----------

## Excès de vitesse : constaté une fois par dépassement (réarmé sous la limite).
func _vitesse() -> void:
	var limite := s.limite_kmh()
	var v := s.vitesse_kmh()
	if v <= limite:
		_en_survitesse = false
		return
	if _en_survitesse or v <= limite + MARGE_FAUTE_KMH:
		return
	_en_survitesse = true
	var code := "survitesse"
	var r := s.trajet.rayon(s.dyn.position)
	var d_quai := s.arrets.distance_repere() if not s.arrets.arret_vise().is_empty() else INF
	if d_quai < DISTANCE_QUAI and d_quai > -10.0:
		code = "station_trop_vite"
	elif r > 0.0 and r < RAYON_COURBE_MAX:
		code = "courbe_trop_vite"
	faute(code, "Trop vite : %d kilomètres heure, limite %d." % [int(v), int(limite)])
	s.son.emit("alerte")
	s.evenement.emit("survitesse", {"kmh": v, "limite": limite})


## Faute : dite une fois, comptée dans le bilan. Le train n'est jamais freiné.
func faute(code: String, phrase: String) -> void:
	s.erreurs.append(code)
	s.dire(phrase, SessionConduite.PRIO_SECURITE, "faute")
	s.evenement.emit("faute", {"code": code})


# ---------- Accidents ----------

## Courbe prise trop vite : PAS de déraillement (demande du joueur), mais des secousses
## de la vue et du son de plus en plus fortes. secousse : 0 (rien) .. 1 (très violent).
## La faute « courbe trop vite » est notée par _vitesse().
func _courbe() -> void:
	var r := s.trajet.rayon(s.dyn.position)
	var v := s.dyn.vitesse
	var a := v * v / r if r > 0.0 else 0.0
	secousse = clampf((a - SEUIL_SECOUSSE) / (ACCEL_LATERALE_DERAILLEMENT - SEUIL_SECOUSSE), 0.0, 1.0)
	_t_choc -= 1.0 / 60.0
	if secousse > 0.35 and _t_choc <= 0.0:
		s.son.emit("choc")
		_t_choc = lerpf(1.6, 0.45, secousse)


func _heurtoir() -> void:
	if s.trajet.arrets.is_empty():
		return
	if s.dyn.position > s.trajet.r_fin() + LONGUEUR_ARRIERE_GARE:
		accident("heurtoir", "Le train a dépassé le terminus et percuté le heurtoir au bout de l'arrière-gare, à %d kilomètres heure." % int(s.vitesse_kmh()))


## Contact avec la rame de devant (core/trafic_alerte.gd). d ≤ 0 : les deux rames se touchent.
func contact_rame(vitesse_rame_ms: float) -> void:
	var relative := (s.dyn.vitesse - vitesse_rame_ms) * 3.6
	if relative > VITESSE_HEURT_KMH:
		accident("collision", "Le train a percuté la rame de devant à %d kilomètres heure de différence. Elle était annoncée par la voix et protégée par un signal fermé." % int(relative))
		return
	# Heurt léger : le train est arrêté par la rame (choc physique, pas une aide).
	s.dyn.vitesse = minf(s.dyn.vitesse, vitesse_rame_ms)
	if not _heurt_en_cours:
		_heurt_en_cours = true
		s.son.emit("choc")
		faute("heurt", "Choc contre la rame de devant.")


func fin_contact() -> void:
	_heurt_en_cours = false


## Accident : choc, train immobilisé, trajet terminé sur l'écran « Accident ».
func accident(code: String, texte: String) -> void:
	if s.termine or not s.accident.is_empty():
		return
	s.accident = {"code": code, "titre": NOMS_ACCIDENTS.get(code, "Accident"), "texte": texte}
	s.erreurs.append(code)
	s.son.emit("choc")
	s.dyn.vitesse = 0.0
	s.dyn.acceleration = 0.0
	s.dire("Accident. " + str(s.accident["titre"]) + ".", SessionConduite.PRIO_SECURITE, "accident")
	s.evenement.emit("accident", s.accident)
	s.terminer(true)
