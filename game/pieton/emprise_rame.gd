class_name EmpriseRame
extends RefCounted
## Emprise de la rame du joueur pour le piéton (repère de ligne de GeometriePieton) :
## caisse, portes voyageurs, cabines avant et arrière, voitures.

const DEMI_CAISSE := RameExterieure.DEMI_LARGEUR # 1,2 m
const PAS_VOITURE := RameExterieure.PAS_VOITURE
const LONG_CAISSE := RameExterieure.LONG_CAISSE
const NB_VOITURES := RameExterieure.NB_VOITURES
const PORTES_Z: Array[float] = [-4.7, 0.0, 4.7] # milieux des portes dans une voiture
const DEMI_PORTE := 0.65
const LONG_CABINE := 2.2 # m de cabine à chaque bout de la rame
const DEMI_INTERIEUR := 1.08 # m : demi-largeur libre dans la salle

var plan: PlanLigne
var pk_tete := 0.0
var sens := 1
var longueur := 75.4
var cote_ouvert := 0 # côté des portes ouvertes en x (+1, -1) ; 0 = portes fermées
## Voie réellement suivie par la rame du joueur (contre-voie, voie déviée) : agent AIGUILLES,
## core/terminus_itineraire.gd ; null = voie du sens.
var itineraire: ItineraireVoie = null


func _init(p_plan: PlanLigne) -> void:
	plan = p_plan


func regler(p_pk_tete: float, p_sens: int, p_longueur: float, p_cote_ouvert: int) -> void:
	pk_tete = p_pk_tete
	sens = p_sens
	longueur = p_longueur
	cote_ouvert = p_cote_ouvert


## Côté x (+1 / -1) d'un côté « droite » / « gauche » pris dans le sens de marche.
static func cote_x(cote: String, p_sens: int) -> int:
	return (1 if cote == "droite" else -1) * p_sens


## Axe de la voie du sens s (+1 : voie 1, x > 0), écart du quai central compris.
func x_voie(s: int, pk: float) -> float:
	return float(s) * (plan.ligne.entraxe * 0.5 + plan.ecart(pk))


## Axe de la rame du joueur au pk (tient compte de l'itinéraire : contre-voie, voie déviée).
func x_rame(pk: float) -> float:
	if itineraire == null:
		return x_voie(sens, pk)
	return (plan.ligne.entraxe * 0.5 + itineraire.decalage(pk, plan.ecart(pk))) * float(sens)


func pk_queue() -> float:
	return pk_tete - float(sens) * longueur


## Abscisse « depuis la tête » (0 au nez, longueur à la queue) d'un pk.
func depuis_tete(pk: float) -> float:
	return (pk_tete - pk) * float(sens)


func le_long_de_la_rame(pk: float, marge: float = 0.0) -> bool:
	var u := depuis_tete(pk)
	return u >= -marge and u <= longueur + marge


## Écart latéral à l'axe de la rame du joueur.
func ecart_rame(pk: float, x: float) -> float:
	return x - x_rame(pk)


## Vrai si (pk, x) est dans l'emprise de la caisse (avec un rayon).
func dans_caisse(pk: float, x: float, rayon: float = 0.0) -> bool:
	return le_long_de_la_rame(pk, rayon) and absf(ecart_rame(pk, x)) < DEMI_CAISSE + rayon


## Vrai si pk est au droit d'une porte voyageurs (fenêtre de passage réduite du rayon).
func devant_porte(pk: float, rayon: float = 0.25) -> bool:
	var u := depuis_tete(pk)
	for i in NB_VOITURES:
		var c := float(i) * PAS_VOITURE + LONG_CAISSE * 0.5
		for z in PORTES_Z:
			if absf(u - (c + z)) <= DEMI_PORTE - rayon * 0.4:
				return true
	return false


## Numéro de voiture (1 = tête) sous un pk, 0 hors de la rame.
func voiture(pk: float) -> int:
	var u := depuis_tete(pk)
	if u < 0.0 or u > longueur:
		return 0
	return clampi(int(u / PAS_VOITURE) + 1, 1, NB_VOITURES)


## Porte de cabine (dehors) : tête (avant = vrai) ou queue, côté x donné. Renvoie Vector2(pk, x).
func porte_cabine(avant: bool, cote: int) -> Vector2:
	var u := 1.1 if avant else longueur - 1.1
	var pk := pk_tete - float(sens) * u
	return Vector2(pk, x_rame(pk) + float(cote) * (DEMI_CAISSE + 0.35))


## Porte de communication cabine → salle (dedans), à l'avant ou à l'arrière.
func porte_cabine_interieure(avant: bool) -> Vector2:
	var u := LONG_CABINE + 0.3 if avant else longueur - LONG_CABINE - 0.3
	var pk := pk_tete - float(sens) * u
	return Vector2(pk, x_rame(pk))
