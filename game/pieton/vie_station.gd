class_name VieStation
extends RefCounted
## Vie de la station autour du piéton (sans nœud : testable) :
## - Infos : horloge et « prochains passages » des deux sens (comme les écrans du quai),
##   d'après les rames réelles du trafic qui approchent ;
## - annonces de quai (textes originaux, jamais les voix de la RATP) de temps en temps ;
## - courant d'air poussé par une rame qui arrive (0..1, pour le son du souffle).

signal annonce(texte: String)

const VITESSE_MOYENNE := 7.5 # m/s arrêts compris, pour estimer l'attente (estimé)
const DISTANCE_SOUFFLE := 300.0 # m : le souffle d'air se sent avant la rame
const ECART_ANNONCES := 75.0 # s entre deux annonces de quai
const ANNONCES := [
	"Mesdames et messieurs, pour votre sécurité, ne vous approchez pas de la bordure du quai.",
	"Mesdames et messieurs, merci de ne pas gêner la fermeture des portes : ne les retenez pas.",
	"Attention : des voleurs à la tire peuvent agir dans cette station. Surveillez vos affaires.",
	"Mesdames et messieurs, laissez descendre les voyageurs avant de monter.",
	"Il est interdit de descendre sur les voies. En cas de chute d'un objet, adressez-vous à un agent.",
]

var _attente_annonce := ECART_ANNONCES * 0.4
var _i_annonce := 0


## « 12 h 05 »
static func heure_parlee(heure_s: float) -> String:
	var t := int(fposmod(heure_s, 86400.0))
	return "%d h %02d" % [t / 3600, (t / 60) % 60]


## Nom du terminus vers lequel roule une rame du sens s.
static func destination(ligne: LineData, s: int) -> String:
	if ligne.stations.is_empty():
		return ""
	var premiere: Dictionary = ligne.stations[0]
	var derniere: Dictionary = ligne.stations[0]
	for st in ligne.stations:
		if float(st["pk"]) < float(premiere["pk"]):
			premiere = st
		if float(st["pk"]) > float(derniere["pk"]):
			derniere = st
	return str((derniere if s > 0 else premiere).get("nom", ""))


## Attente estimée (s) de la prochaine rame du sens s à la station de pk `pk_station`,
## d'après les rames qui approchent ; INF si aucune n'approche.
static func attente(rames: Array, s: int, pk_station: float) -> float:
	var mini := INF
	for e in rames:
		var r: Dictionary = e
		if int(r.get("sens", 1)) != s:
			continue
		var d := (pk_station - float(r["pk_tete"])) * float(s)
		if d >= -5.0:
			mini = minf(mini, maxf(d, 0.0) / VITESSE_MOYENNE)
	return mini


## Phrase des écrans du quai : heure + prochains passages dans les deux sens.
static func phrase_infos(ligne: LineData, heure_s: float, rames: Array, pk_station: float, nom_station: String, intervalle_s: float) -> String:
	var t := "Il est %s." % heure_parlee(heure_s)
	if nom_station != "":
		t += " Écrans du quai de %s :" % nom_station
	for s in [1, -1]:
		var a := attente(rames, s, pk_station)
		var mots := ""
		if a == INF:
			mots = "environ %d minutes" % maxi(1, roundi(intervalle_s / 60.0))
		elif a < 45.0:
			mots = "à l'approche"
		else:
			mots = "%d minute%s" % [roundi(a / 60.0), "s" if roundi(a / 60.0) > 1 else ""]
		t += " vers %s, %s ;" % [destination(ligne, s), mots]
	return t.trim_suffix(";") + "."


## Souffle (0..1) d'une rame qui approche ou passe à côté du piéton.
static func souffle(rames: Array, pk: float) -> float:
	var v := 0.0
	for e in rames:
		var r: Dictionary = e
		var s := int(r.get("sens", 1))
		var d := (pk - float(r["pk_tete"])) * float(s) # > 0 : la rame arrive
		var vit := float(r.get("vitesse", 0.0))
		if d > -float(r.get("longueur", 75.4)) and d < DISTANCE_SOUFFLE and vit > 1.0:
			var proche := 1.0 - clampf(d, 0.0, DISTANCE_SOUFFLE) / DISTANCE_SOUFFLE
			v = maxf(v, proche * proche * clampf(vit / 12.0, 0.0, 1.0))
	return v


## Annonces de quai, une de temps en temps (seulement sur un quai).
func avancer(dt: float, sur_quai: bool) -> void:
	if not sur_quai:
		return
	_attente_annonce -= dt
	if _attente_annonce <= 0.0:
		_attente_annonce = ECART_ANNONCES
		annonce.emit(ANNONCES[_i_annonce % ANNONCES.size()])
		_i_annonce += 1
