class_name ControleVitesse
extends RefCounted
## Contrôle de vitesse : compare la vitesse à la limite en vigueur.
## Toujours actif, même en mode simple (règle de sécurité de la charte).
## - ALERTE : dépassement léger → avertissement sonore et vocal ;
## - URGENCE : dépassement franc → freinage d'urgence automatique.
## Les marges laissent le temps de réagir à la voix (environ 3 s en traction 2).

enum Niveau { OK, ALERTE, URGENCE }

const MARGE_ALERTE_KMH := 3.0
const MARGE_URGENCE_KMH := 10.0

var niveau: int = Niveau.OK


## Renvoie le niveau pour une vitesse et une limite (km/h).
func evaluer(vitesse_kmh: float, limite_kmh: float) -> int:
	if vitesse_kmh > limite_kmh + MARGE_URGENCE_KMH:
		niveau = Niveau.URGENCE
	elif vitesse_kmh > limite_kmh + MARGE_ALERTE_KMH:
		niveau = Niveau.ALERTE
	else:
		niveau = Niveau.OK
	return niveau
