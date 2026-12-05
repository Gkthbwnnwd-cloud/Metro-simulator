class_name PersonneMalvoyante
extends RefCounted
## Voyageuse malvoyante avec une canne blanche (Saint-Jacques, demande du joueur), décrite
## avec respect : elle se déplace seule, avec assurance mais prudemment ; elle laisse
## descendre les voyageurs, avance en balayant le sol devant elle avec sa canne, repère le
## bord de la porte avec la canne puis monte. Le conducteur doit attendre qu'elle soit
## montée avant de fermer les portes (sinon : faute au bilan et rappel du PCC).
## Bonnes pratiques : docs/ligne6/recherche_pieton.md (Unadev, Fédération des Aveugles de
## France, INCA). Sans nœud : testable. L'agent est un Dictionary de VoyageursQuai.

const VITESSE := 0.45 # m/s : marche prudente à la canne (estimé)
const ATTENTE_DESCENTE := 2.5 # s : elle laisse d'abord descendre les voyageurs
const DUREE_REPERAGE := 2.0 # s : la canne trouve le bord de la porte et la lacune
const DUREE_MONTEE := 2.5 # s pour franchir la porte
const BALAYAGE_HZ := 0.9 # allers-retours de canne par seconde (un par pas, environ)
const BALAYAGE_ANGLE := 0.45 # rad de part et d'autre (≈ largeur des épaules)

var agent: Dictionary = {}
var etat := "attend" # attend, avance, reperage, montee, a_bord, recule
var voiture := 0
var fautes := 0
var _avant_depart := ATTENTE_DESCENTE
var _reperage := 0.0
var temps := 0.0


func avancer(dt: float) -> void:
	temps += dt
	if etat == "avance" and _avant_depart > 0.0:
		_avant_depart -= dt


## Elle part vers la porte seulement après la descente des voyageurs.
func peut_partir() -> bool:
	return etat == "attend" or etat == "recule"


func depart_vers_porte(p_voiture: int) -> void:
	etat = "avance"
	voiture = p_voiture
	_avant_depart = ATTENTE_DESCENTE
	_reperage = 0.0
	agent["attente"] = ATTENTE_DESCENTE


## Devant la porte : vrai quand la canne a trouvé le bord de la porte (DUREE_REPERAGE s).
func porte_trouvee(dt: float) -> bool:
	etat = "reperage"
	_reperage += dt
	if _reperage >= DUREE_REPERAGE:
		etat = "montee"
		return true
	return false


func sur_montee() -> void:
	etat = "a_bord"


func sur_fermeture_trop_tot() -> void:
	fautes += 1
	etat = "recule"


func est_montee() -> bool:
	return etat == "a_bord"


## Angle de la canne (rad, autour de la verticale, 0 = droit devant) : balayage en arc
## devant les pieds pendant la marche, immobile pointe au sol à l'arrêt.
func angle_canne() -> float:
	if etat == "avance" or etat == "reperage" or bool(agent.get("marche", false)):
		return sin(temps * TAU * BALAYAGE_HZ) * BALAYAGE_ANGLE
	return 0.0
