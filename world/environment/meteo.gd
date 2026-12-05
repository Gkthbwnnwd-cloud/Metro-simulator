class_name MeteoMonde
extends RefCounted
## Heure, ciel et météo de l'air libre (ligne 6). Calcule la position du soleil à Paris
## selon l'heure du jeu, les couleurs du ciel et de la lumière, la brume, la nuit, la
## pluie et la neige, puis règle les paramètres de tous les matériaux inscrits (shader
## commun du monde, façades, eau, verre, ciel). Voir docs/contrats/monde.md.
##
## météo ∈ {"soleil", "nuageux", "pluie", "neige", "nuit"} ; la nuit vient d'elle-même avec
## l'heure ; « nuit » force une nuit claire (23 h si l'heure donnée est de jour).

const METEOS: Array[String] = ["soleil", "nuageux", "pluie", "neige", "nuit"]
const LATITUDE := 48.85
const DECLINAISON := 6.0 # degrés : printemps (jour de 6 h à 20 h)
const MIDI_SOLAIRE := 13.0 # h (heure légale, Paris)
const HEURE_DEFAUT := 14.0 * 3600.0
const ADHERENCES := {"soleil": 1.0, "nuageux": 1.0, "nuit": 1.0, "pluie": 0.7, "neige": 0.5}

static var _materiaux: Array[ShaderMaterial] = []
static var _derniers := {}

var heure_s := HEURE_DEFAUT
var meteo := "soleil"
var parametres := {}


## Inscrit un matériau : il reçoit tout de suite les derniers réglages, puis les suivants.
static func inscrire(mat: ShaderMaterial) -> void:
	if mat == null or _materiaux.has(mat):
		return
	_materiaux.append(mat)
	for cle in _derniers:
		mat.set_shader_parameter(StringName(cle), _derniers[cle])


static func regler_parametre(cle: String, valeur: Variant) -> void:
	_derniers[cle] = valeur
	for mat in _materiaux:
		mat.set_shader_parameter(StringName(cle), valeur)


func regler(p_heure_s: float, p_meteo: String) -> void:
	heure_s = fposmod(p_heure_s, 86400.0)
	meteo = p_meteo if p_meteo in METEOS else "soleil"
	parametres = calculer(heure_s, meteo)
	for cle in parametres:
		if str(cle).begins_with("_"):
			continue
		regler_parametre(str(cle), parametres[cle])


## Adhérence rail-roue à l'air libre : 1,0 sec, 0,7 pluie, 0,5 neige.
func adherence() -> float:
	return float(ADHERENCES.get(meteo, 1.0))


func nuit() -> float:
	return float(parametres.get("nuit", 0.0))


func pluie() -> float:
	return float(parametres.get("_pluie", 0.0))


func neige() -> float:
	return float(parametres.get("_neige", 0.0))


## Direction vers le soleil (x = est, y = haut, z = -nord) à l'heure donnée (s).
static func direction_soleil(h_s: float) -> Vector3:
	var ha := deg_to_rad((h_s / 3600.0 - MIDI_SOLAIRE) * 15.0)
	var phi := deg_to_rad(LATITUDE)
	var dec := deg_to_rad(DECLINAISON)
	var est := -cos(dec) * sin(ha)
	var nord := cos(phi) * sin(dec) - sin(phi) * cos(dec) * cos(ha)
	var haut := sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(ha)
	return Vector3(est, haut, -nord).normalized()


## Tous les paramètres (noms des uniformes des shaders ; « _x » : internes).
static func calculer(h_s: float, p_meteo: String) -> Dictionary:
	var h := h_s
	if p_meteo == "nuit" and direction_soleil(h).y > -0.1:
		h = 23.0 * 3600.0
	var sd := direction_soleil(h)
	var e := sd.y
	var jour := smoothstep(-0.14, 0.1, e)
	var chaud := 1.0 - smoothstep(0.03, 0.4, e)
	var intensite := smoothstep(-0.04, 0.16, e) * 1.05
	var c_soleil := Color(1.0, 0.95, 0.87).lerp(Color(1.0, 0.55, 0.3), chaud)
	var zenith := Color(0.012, 0.018, 0.04).lerp(Color(0.28, 0.45, 0.74), jour)
	var horizon := Color(0.05, 0.05, 0.07).lerp(Color(0.72, 0.79, 0.9), jour)
	horizon = horizon.lerp(Color(0.95, 0.6, 0.4), chaud * jour * 0.6)
	# Nuit en ville : ciel orangé de Paris (halo urbain) et éclairage public des boulevards
	# (LED blanc chaud ≈ 3000 K, 10 à 30 lux au sol) renvoyé par la chaussée : viaduc, voie et
	# murs restent lisibles sans phares (avant : 0,035 / 0,06, structures noires la nuit).
	var ambiant := Color(0.075, 0.072, 0.075).lerp(Color(0.4, 0.48, 0.6), jour)
	var renvoi := Color(0.13, 0.1, 0.065).lerp(Color(0.2, 0.19, 0.17), jour)
	var brume := 0.0013
	var nuages := 0.22
	var k_soleil := 1.0
	var mouille := 0.0
	var pluie := 0.0
	var neige := 0.0
	var neige_sol := 0.0
	var gris := Color(0.58, 0.6, 0.63)
	match p_meteo:
		"nuageux":
			k_soleil = 0.3
			nuages = 0.8
			brume = 0.0022
		"pluie":
			k_soleil = 0.12
			nuages = 1.0
			brume = 0.0045
			mouille = 1.0
			pluie = 1.0
			gris = Color(0.44, 0.47, 0.5)
		"neige":
			k_soleil = 0.2
			nuages = 1.0
			brume = 0.005
			neige = 1.0
			neige_sol = 0.85
			gris = Color(0.72, 0.74, 0.77)
	var couvert := clampf((nuages - 0.3) / 0.7, 0.0, 1.0)
	var lum := 0.06 + 0.94 * jour
	zenith = zenith.lerp(gris * lum, couvert)
	horizon = horizon.lerp(gris * lum * 1.08, couvert)
	ambiant = ambiant.lerp(gris * lum * 0.95, couvert * 0.8)
	var nuit := 1.0 - jour
	return {
		"soleil_dir": sd,
		"soleil_couleur": _v(c_soleil) * intensite * k_soleil,
		"ciel_couleur": _v(ambiant),
		"sol_couleur": _v(renvoi),
		"brume_couleur": _v(horizon),
		"brume_densite": brume,
		"nuit": nuit,
		"mouille": mouille,
		"neige_sol": neige_sol,
		"ciel_zenith": _v(zenith),
		"ciel_horizon": _v(horizon),
		"ciel_sol": _v(horizon * 0.8 + renvoi * 0.4),
		"nuages": nuages,
		"nuages_couleur": _v(Color(0.96, 0.96, 0.98).lerp(gris, couvert * 0.7) * lum)
				+ _v(c_soleil) * intensite * k_soleil * 0.15,
		"etoiles": nuit * (1.0 - couvert),
		"_pluie": pluie,
		"_neige": neige,
	}


static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)
