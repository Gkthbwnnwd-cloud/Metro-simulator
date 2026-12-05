class_name Foule
extends RefCounted
## Affluence des quais selon la station, l'heure et le jour (docs/ligne6/recherche_pieton.md).
## Sans nœud : testable.
## - Fréquentation : ordre de grandeur du trafic annuel entrant (millions de voyageurs,
##   chiffres RATP 2019 repris par Wikipédia, ARRONDIS ET ESTIMÉS : le fichier RATP n'a pas pu
##   être téléchargé ici) + bonus des correspondances (Nation, Place d'Italie, Denfert…).
## - Profil horaire : pointe du matin (8 h – 9 h) et du soir (17 h 30 – 19 h) en semaine,
##   creux la nuit ; samedi et dimanche plus plats, plus tardifs (ESTIMÉ, forme usuelle).

## Poids relatif de chaque station (1 = station moyenne de la ligne 6).
const POIDS := {
	"nation": 3.0, "picpus": 0.7, "bel_air": 0.45, "daumesnil": 1.4, "dugommier": 0.6,
	"bercy": 1.8, "quai_de_la_gare": 1.0, "chevaleret": 0.7, "nationale": 0.75,
	"place_d_italie": 2.6, "corvisart": 0.8, "glaciere": 0.9, "saint_jacques": 0.6,
	"denfert_rochereau": 2.2,
}
const MAX_ATTENTE := 45 # voyageurs au plus sur un quai, devant une rame (affichage borné)
const DEBIT_PORTE := 1.1 # s par voyageur et par porte (montée ou descente)
const PORTES_PAR_COTE := 15 # MP89CC 5 voitures × 3 portes


## Profil horaire 0..1 (1 = heure de pointe d'un jour de semaine). jour : 0 = lundi … 6 = dimanche.
static func profil(heure_h: float, jour: int) -> float:
	var h := fposmod(heure_h, 24.0)
	if h < 5.5: # nuit : derniers voyageurs jusqu'à 1 h 15, puis service fermé
		return 0.05 if h < 1.25 else 0.0
	if jour >= 5: # week-end : pas de pointe, un plateau l'après-midi
		return clampf(0.15 + 0.4 * _bosse(h, 15.5, 5.0) + 0.15 * _bosse(h, 21.0, 2.0), 0.05, 0.6)
	var p := 0.12 + 0.88 * _bosse(h, 8.5, 1.1) + 0.85 * _bosse(h, 18.2, 1.3) + 0.25 * _bosse(h, 12.8, 1.5)
	if jour == 4 and h > 20.0: # vendredi soir : sorties
		p += 0.1
	return clampf(p, 0.05, 1.0)


static func _bosse(h: float, centre: float, largeur: float) -> float:
	return exp(-pow((h - centre) / largeur, 2.0))


## Affluence 0..1 sur un quai de la station à cette heure.
static func affluence(station_id: String, heure_h: float, jour: int) -> float:
	return clampf(profil(heure_h, jour) * float(POIDS.get(station_id, 1.0)) / 1.2, 0.0, 1.0)


## Voyageurs qui attendent la prochaine rame sur un quai.
static func en_attente(station_id: String, heure_h: float, jour: int) -> int:
	return clampi(roundi(2.0 + affluence(station_id, heure_h, jour) * float(MAX_ATTENTE - 2)), 0, MAX_ATTENTE)


## Voyageurs qui descendent d'une rame : plus aux grandes stations et aux terminus.
static func descendants(station_id: String, heure_h: float, jour: int, terminus: bool) -> int:
	if terminus:
		return clampi(roundi(10.0 + 60.0 * profil(heure_h, jour)), 4, 70)
	return clampi(roundi(1.0 + affluence(station_id, heure_h, jour) * 30.0), 0, 35)


## Temps d'échange (s) : descente puis montée, réparties sur les portes, + marge de fermeture.
static func temps_echange(montants: int, descendus: int) -> float:
	var par_porte := ceilf(float(montants + descendus) / float(PORTES_PAR_COTE))
	return 6.0 + par_porte * DEBIT_PORTE * 3.0


## Jour de la semaine (0 = lundi) : celui du système (le jeu n'a pas de calendrier).
static func jour_actuel() -> int:
	var d := Time.get_date_dict_from_system()
	return (int(d.get("weekday", 1)) + 6) % 7
