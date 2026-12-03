class_name ControleVitesse
extends RefCounted
## Comparaison de la vitesse à la limite en vigueur : INFORMATION SEULEMENT (bandeau en
## rouge, rappel vocal « Limite … »). Conduite libre : aucun freinage automatique ; les
## dépassements sont des fautes comptées dans le bilan (core/consequences.gd).

enum Niveau { OK, ALERTE }

const MARGE_ALERTE_KMH := 3.0

var niveau: int = Niveau.OK


## Renvoie le niveau pour une vitesse et une limite (km/h).
func evaluer(vitesse_kmh: float, limite_kmh: float) -> int:
	niveau = Niveau.ALERTE if vitesse_kmh > limite_kmh + MARGE_ALERTE_KMH else Niveau.OK
	return niveau
