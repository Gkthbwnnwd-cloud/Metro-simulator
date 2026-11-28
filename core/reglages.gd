extends Node
## Autoload « Reglages » : réglages du joueur (voir docs/contrats/pont_web.md).

signal change(valeurs: Dictionary)

const DEFAUTS := {
	"main": "droite",
	"mode_commande": "complet",
	"luminosite_tunnel": 1.0,
	"puissance_phares": 1.0,
	"contour_trains": false,
	"formes_signaux": true,
	"debit_voix": 1.0,
	"taille_texte": "grand",
	"notation": "indulgente",
	"lecture_menus": "annonce",
	"economie_batterie": false,
	"secousses_camera": true,
}

var valeurs: Dictionary = DEFAUTS.duplicate()


func _ready() -> void:
	appliquer(WebBridge.lire_reglages())


func appliquer(d: Dictionary) -> void:
	for cle in d.keys():
		if DEFAUTS.has(cle):
			valeurs[cle] = d[cle]
	Voix.debit = float(valeurs["debit_voix"])
	WebBridge.ecrire_reglages(valeurs)
	change.emit(valeurs)


func get_val(cle: String) -> Variant:
	return valeurs.get(cle, DEFAUTS.get(cle))


func gaucher() -> bool:
	return valeurs["main"] == "gauche"


func mode_simple() -> bool:
	return valeurs["mode_commande"] == "simple"


## Facteur d'agrandissement des textes de conduite.
func echelle_texte() -> float:
	return 1.25 if valeurs["taille_texte"] == "tres_grand" else 1.0
