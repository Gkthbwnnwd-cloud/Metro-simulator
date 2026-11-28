class_name DecorsStation
extends RefCounted
## Variantes de décor des stations. Ce qui vient des données (longueur et côté des quais,
## terminus) est lu dans M1.json ; le reste est une SUPPOSITION plausible à faire
## confirmer par des photos (voir le rapport de l'agent Environnement 3D) :
## - « sieges » : "coques" (sièges individuels sur socle) ou "banc" (banc en bois) ;
## - « couleur_sieges », « frise » (teinte du bandeau de carreaux sous la voûte) ;
## - « sorties » : positions des accès, en fraction du demi-quai (-1 = début, +1 = fin,
##   dans le sens des PK croissants) et côté ("droite" : quai x > 0, "gauche", "deux") ;
## - « plans » : positions des cadres de plans ; « publicites » : cadres d'affiches par mur.

const DEFAUT := {
	"sieges": "coques",
	"couleur_sieges": Color(0.8, 0.35, 0.1, 0.0),
	"frise": Color(0.75, 0.72, 0.66, 0.25),
	"sorties": [[-0.85, "deux"], [0.55, "deux"]],
	"plans": [-0.5, 0.2],
	"publicites": true,
}


static func decor(station: Dictionary) -> Dictionary:
	var d: Dictionary = DEFAUT.duplicate(true)
	match str(station.get("id", "")):
		"chateau_de_vincennes":
			# Terminus (1934) : voûte elliptique carrelée classique, sièges coques orange,
			# accès supposés vers l'avant-gare (côté Bérault) et au milieu.
			d["couleur_sieges"] = Color(0.85, 0.4, 0.08, 0.0)
			d["frise"] = Color(0.9, 0.62, 0.3, 0.25)
			d["sorties"] = [[-0.8, "deux"], [0.1, "droite"]]
			d["plans"] = [-0.55, 0.35]
		"berault":
			# Bérault (1934) : banc en bois, frise verte, accès aux deux bouts.
			d["sieges"] = "banc"
			d["couleur_sieges"] = Color(0.6, 0.45, 0.3, 0.625)
			d["frise"] = Color(0.45, 0.62, 0.5, 0.25)
			d["sorties"] = [[-0.85, "deux"], [0.85, "deux"]]
			d["plans"] = [-0.45, 0.45]
		"saint_mande":
			# Saint-Mandé (1934, ex-Saint-Mandé – Tourelle) : sièges coques bleus, frise bleue.
			d["couleur_sieges"] = Color(0.15, 0.32, 0.65, 0.0)
			d["frise"] = Color(0.5, 0.62, 0.82, 0.25)
			d["sorties"] = [[-0.6, "deux"], [0.8, "gauche"]]
			d["plans"] = [-0.3, 0.5]
	return d


## Accès aux quais : d'abord les données (configuration.acces_quai, OSM), sinon le décor.
## Renvoie [[fraction du demi-quai (-0,9..0,9), "droite"/"gauche"], ...].
static func sorties(station: Dictionary, d: Dictionary) -> Array:
	var conf: Variant = station.get("configuration", {})
	var demi: float = float(station.get("longueur_quai_m", 90.0)) * 0.5
	var liste: Array = []
	if typeof(conf) == TYPE_DICTIONARY:
		var acces: Variant = (conf as Dictionary).get("acces_quai", [])
		if typeof(acces) == TYPE_ARRAY:
			for e in acces:
				if typeof(e) != TYPE_DICTIONARY:
					continue
				var ac: Dictionary = e
				var f: float = clampf(float(ac.get("distance_centre_m", 0.0)) / maxf(demi, 1.0), -0.9, 0.9)
				var cote: String = "gauche" if int(ac.get("voie", 1)) == 2 else "droite"
				var deja := false
				for x in liste:
					var xa: Array = x
					if str(xa[1]) == cote and absf(float(xa[0]) - f) < 0.15:
						deja = true
				if not deja:
					liste.append([f, cote])
	if liste.is_empty():
		liste = d["sorties"]
	return liste


## Nom du terminus vers lequel roule le train d'un sens (+1 : PK croissants).
static func direction(ligne: LineData, sens: float) -> String:
	if ligne.stations.is_empty():
		return ""
	var s: Dictionary = ligne.stations[ligne.stations.size() - 1] if sens > 0.0 else ligne.stations[0]
	return str(s.get("nom", ""))
