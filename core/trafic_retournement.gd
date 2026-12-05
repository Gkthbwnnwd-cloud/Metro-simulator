class_name Retournements
extends RefCounted
## Stations de la ligne 6 du jeu (Nation ⇄ Denfert-Rochereau) où une rame peut VRAIMENT
## faire demi-tour en cours de ligne (terminus partiel), d'après les aiguillages d'OSM
## repris dans data/lines/M6.json et Wikipédia « Ligne 6 du métro de Paris » (§ Raccordements).
## Voir docs/ligne6/recherche_trafic.md. Seules ces stations sont proposées par le jeu.
##
## - « avant_gare » : la communication est juste AVANT le quai (dans le sens d'arrivée) :
##   la rame s'arrête à quai, les voyageurs descendent, le conducteur change de cabine sur
##   place (core/terminus.gd), puis repart en sens inverse en franchissant la communication.
## - « arriere_gare » : la communication est APRÈS le quai : la rame vide continue jusqu'à
##   la dépasser (arrêt en tunnel), le conducteur change de cabine, puis la rame revient à
##   quai sur l'autre voie.
##
## Pas de retournement possible (dit franchement au joueur) : Picpus, Bel-Air, Daumesnil,
## Dugommier, Bercy, Quai de la Gare, Chevaleret, Nationale (aiguilles simples de
## raccordement seulement, pas de communication entre les deux voies), Glacière,
## Saint-Jacques et Denfert-Rochereau (aucune aiguille de la ligne 6 dans OSM à ±600 m).
## Nation est un vrai terminus (boucle) : pas besoin de terminus partiel.
## Place d'Italie vers Denfert : pas d'arrière-gare proposée, la communication suivante est
## collée au quai de Corvisart (la rame s'arrêterait dans la station).

const MARGE_DEGAGEMENT := 10.0 # m : la queue dégage la communication en arrière-gare

## id station → {sens d'arrivée (+1/-1) → [{manoeuvre, pk_aiguille, aiguille, texte}]}
const POSSIBLES := {
	"place_d_italie": {
		1: [{"manoeuvre": "avant_gare", "pk_aiguille": 4727.5, "aiguille": "bretelle de Place d'Italie",
				"texte": "changement de cabine à quai, puis départ par la bretelle avant la station"}],
		-1: [{"manoeuvre": "arriere_gare", "pk_aiguille": 4727.5, "aiguille": "bretelle de Place d'Italie",
				"texte": "la rame vide continue jusqu'à la bretelle après la station, puis revient à quai voie 1"}],
	},
	"corvisart": {
		1: [{"manoeuvre": "avant_gare", "pk_aiguille": 5178.2, "aiguille": "communication de Corvisart",
				"texte": "changement de cabine à quai, puis départ par la communication avant la station"}],
		-1: [{"manoeuvre": "arriere_gare", "pk_aiguille": 5178.2, "aiguille": "communication de Corvisart",
				"texte": "la rame vide continue jusqu'à la communication après la station, puis revient à quai voie 1"}],
	},
}
## Noms des stations sans retournement (texte franc du menu et de l'aide).
const SANS_RETOURNEMENT := ["Picpus", "Bel-Air", "Daumesnil", "Dugommier", "Bercy", "Quai de la Gare",
	"Chevaleret", "Nationale", "Glacière", "Saint-Jacques", "Denfert-Rochereau"]


## Manœuvres possibles à `id_station` pour une rame arrivant dans le sens `sens` ([] si aucune).
static func manoeuvres(id_station: String, sens: int) -> Array:
	var st: Dictionary = POSSIBLES.get(id_station, {})
	return st.get(sens, [])


static func possible(id_station: String, sens: int, manoeuvre: String = "") -> bool:
	for m in manoeuvres(id_station, sens):
		if manoeuvre == "" or str(m["manoeuvre"]) == manoeuvre:
			return true
	return false


## Indices des arrêts du trajet `t` (après l'arrêt `depuis`, avant le dernier) où un
## terminus partiel est possible, avec un trajet de retour dans `trajets` (data/trajets.json).
static func arrets_possibles(t: Trajet, depuis: int, trajets: Dictionary) -> Array[int]:
	var liste: Array[int] = []
	for i in range(depuis + 1, t.arrets.size() - 1):
		var id := str((t.arrets[i]["station"] as Dictionary).get("id", ""))
		if possible(id, t.sens) and retour_existe(trajets, t, id):
			liste.append(i)
	return liste


## Vrai s'il existe un trajet de la même ligne, dans l'autre sens, qui part de `id_station`.
static func retour_existe(trajets: Dictionary, t: Trajet, id_station: String) -> bool:
	for k in trajets.keys():
		var d: Dictionary = trajets[k]
		var st: Array = d.get("stations", [])
		if int(d.get("sens", 1)) == -t.sens and not st.is_empty() and str(st[0]) == id_station \
				and str(d.get("ligne", t.ligne.id)) == t.ligne.id:
			return true
	return false


## pk où la tête doit s'arrêter en arrière-gare : toute la rame au-delà de la communication.
static func pk_arret_arriere_gare(pk_aiguille: float, sens: int, longueur_train: float, demi_bretelle: float = 15.0) -> float:
	return pk_aiguille + float(sens) * (demi_bretelle + longueur_train + MARGE_DEGAGEMENT)
