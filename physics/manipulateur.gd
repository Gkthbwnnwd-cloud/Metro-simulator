class_name Manipulateur
extends RefCounted
## Manipulateur combiné traction / freinage à crans, inspiré de celui de la MP89CC.
## Index 0 = Traction 4 (en haut, pleine puissance) … 4 = Neutre … 8 = Freinage 4,
## puis 9 = Urgence, cran à part tout en bas (protégé côté interface : il faut aller
## franchement au bout de la manette).
## Doigt retiré : retour au neutre (règle de la charte d'accessibilité).

signal cran_change(index: int, libelle: String)

const CRANS: Array[Dictionary] = [
	{"code": "T4", "libelle": "Traction 4", "court": "T4", "traction": 1.0, "frein": 0.0},
	{"code": "T3", "libelle": "Traction 3", "court": "T3", "traction": 0.66, "frein": 0.0},
	{"code": "T2", "libelle": "Traction 2", "court": "T2", "traction": 0.5, "frein": 0.0},
	{"code": "T1", "libelle": "Traction 1", "court": "T1", "traction": 0.33, "frein": 0.0},
	{"code": "N", "libelle": "Neutre", "court": "N", "traction": 0.0, "frein": 0.0},
	{"code": "F1", "libelle": "Freinage 1", "court": "F1", "traction": 0.0, "frein": 0.25},
	{"code": "F2", "libelle": "Freinage 2", "court": "F2", "traction": 0.0, "frein": 0.6},
	{"code": "F3", "libelle": "Freinage 3", "court": "F3", "traction": 0.0, "frein": 0.8},
	{"code": "F4", "libelle": "Freinage 4", "court": "F4", "traction": 0.0, "frein": 1.0},
	{"code": "U", "libelle": "Urgence", "court": "URG", "traction": 0.0, "frein": 1.0, "urgence": true},
]
const NEUTRE := 4
const URGENCE := 9
const DERNIER_FREIN := 8 # Freinage 4 : dernier cran avant l'urgence

var index := NEUTRE


## Index d'un cran d'après son code (« T3 », « N », « F2 », « U ») ; -1 s'il n'existe pas.
static func index_de(code: String) -> int:
	for i in CRANS.size():
		if CRANS[i]["code"] == code:
			return i
	return -1


func cran() -> Dictionary:
	return CRANS[index]


func traction() -> float:
	return CRANS[index]["traction"]


func frein() -> float:
	return CRANS[index]["frein"]


func est_neutre() -> bool:
	return index == NEUTRE


func est_urgence() -> bool:
	return index == URGENCE


## Place le manipulateur sur un cran. Renvoie vrai si le cran a changé.
func placer(nouvel_index: int) -> bool:
	nouvel_index = clampi(nouvel_index, 0, CRANS.size() - 1)
	if nouvel_index == index:
		return false
	index = nouvel_index
	cran_change.emit(index, CRANS[index]["libelle"])
	return true


## Le doigt a quitté le manipulateur : retour au neutre.
func relacher() -> bool:
	return placer(NEUTRE)


## Mode simple : bouton « Avancer » tenu = Traction 3, « Freiner » tenu = Freinage 2.
func avancer_simple() -> bool:
	return placer(1)


func freiner_simple() -> bool:
	return placer(6)
