class_name PauseTerminus
extends RefCounted
## Pause au terminus (temps de battement) : temps affiché et dit, activités à pied (café au
## distributeur du local du personnel, collègues, cahier de bord, toilettes du personnel,
## pause repas), rappel radio du PCC une minute avant le départ, puis sonnerie de départ.
## SIMPLIFIÉ : le local du personnel n'est pas dessiné ; chaque activité est racontée (voix,
## bruit) et fait avancer l'horloge du jeu de sa durée réelle, sans attendre en vrai.
## Sans nœud : testable.

signal parle(texte: String)
signal radio(texte: String)
signal bruit(nom: String) # "cafe", "chasse_eau", "sonnerie_depart"

## Activités : [titre, durée (s), bruit, texte]
const ACTIVITES := {
	"cafe": ["Café au distributeur", 150.0, "cafe", "Vous glissez une pièce dans le distributeur du local du personnel. La machine ronronne : un café serré, bien chaud."],
	"collegues": ["Parler aux collègues", 180.0, "", ""],
	"cahier": ["Cahier de bord", 90.0, "", "Vous notez dans le cahier de bord l'heure d'arrivée, le numéro du train et « rien à signaler ». Vous signez."],
	"toilettes": ["Toilettes du personnel", 150.0, "chasse_eau", "Vous passez aux toilettes du personnel, au bout du quai, derrière la porte « Réservé au personnel »."],
	"repas": ["Pause repas", 1500.0, "", "Pause repas réglementaire : un collègue de relève prend votre train pendant ce temps. Vous mangez au local du personnel, puis vous reprenez le service."],
}
const PAROLES_COLLEGUES := [
	"Un collègue vous salue : « Salut ! Ça roule ? Il y avait du monde à Place d'Italie tout à l'heure. »",
	"Une collègue du poste de manœuvre : « Bonjour ! Le PCC annonce un léger retard vers Nation, rien de grave. »",
	"Un collègue en fin de service : « Je rentre, bonne fin de service ! Attention, ça glisse sur le viaduc quand il pleut. »",
	"Une collègue : « Tu as vu ? La nouvelle rame est passée ce matin. On attend toujours les nouvelles portes palières. »",
]
const BATTEMENT_MIN := 180.0
const BATTEMENT_MAX := 480.0
const RAPPEL_AVANT := 60.0

var actif := false
var restant := 0.0 # s de pause avant l'heure de départ
var depart_s := 0.0 # heure de départ prévue (heure du jeu, s)
var _rappel_dit := false
var _sonnerie := false
var _i_collegue := 0
var activites_faites: Array[String] = []


## Battement selon l'intervalle entre deux trains à cette heure (ESTIMÉ : 1,5 intervalle,
## entre 3 et 8 minutes).
static func battement(intervalle_s: float) -> float:
	return clampf(intervalle_s * 1.5, BATTEMENT_MIN, BATTEMENT_MAX)


func commencer(heure_s: float, intervalle_s: float) -> void:
	actif = true
	restant = battement(intervalle_s)
	depart_s = heure_s + restant
	_rappel_dit = false
	_sonnerie = false
	activites_faites.clear()
	parle.emit("Pause au terminus : %s. Départ prévu à %s." % [RetardPieton.duree_parlee(restant), VieStation.heure_parlee(depart_s)])


func arreter() -> void:
	actif = false


func avancer(dt: float) -> void:
	if not actif:
		return
	restant -= dt
	if restant <= RAPPEL_AVANT and not _rappel_dit:
		_rappel_dit = true
		radio.emit("Train 6 12, ici le PCC. Départ dans une minute. Prenez place en cabine.")
	if restant <= 0.0 and not _sonnerie:
		_sonnerie = true
		bruit.emit("sonnerie_depart")
		parle.emit("Sonnerie de départ : c'est l'heure.")


## Fait une activité : avance l'horloge (retour : secondes écoulées) et la raconte.
func faire(id: String) -> float:
	if not ACTIVITES.has(id):
		return 0.0
	var a: Array = ACTIVITES[id]
	var duree: float = a[1]
	var texte: String = a[3]
	if id == "collegues":
		texte = PAROLES_COLLEGUES[_i_collegue % PAROLES_COLLEGUES.size()]
		_i_collegue += 1
	if str(a[2]) != "":
		bruit.emit(str(a[2]))
	activites_faites.append(id)
	if id == "repas":
		# La relève couvre le repas : la pause ne s'use pas.
		parle.emit(texte)
		return duree
	parle.emit(texte + " " + texte_restant(restant - duree))
	return duree


## Le temps passe (après une activité) : la pause diminue d'autant.
func passer(duree: float, est_repas: bool = false) -> void:
	if est_repas:
		depart_s += duree
		return
	restant -= duree


static func texte_restant(r: float) -> String:
	if r <= 0.0:
		return "Vous êtes en retard de %s sur le départ." % RetardPieton.duree_parlee(-r)
	return "Il reste %s de pause." % RetardPieton.duree_parlee(r)


## Libellé court pour le bandeau : « Pause : 3 min 20 s ».
func bandeau() -> String:
	if not actif:
		return ""
	if restant <= 0.0:
		return "Départ : c'est l'heure"
	return "Pause : %d min %02d s" % [int(restant) / 60, int(restant) % 60]
