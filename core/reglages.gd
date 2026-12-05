extends Node
## Autoload « Reglages » : réglages du joueur (voir docs/contrats/pont_web.md).

signal change(valeurs: Dictionary)

const DEFAUTS := {
	"main": "droite",
	"mode_commande": "complet",
	"manette_style": "simulateur", # "simulateur" (plaque en bas à gauche) ou "grande" (pleine hauteur)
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
	"taille_interface": "petite",
	"transparence_panneaux": "legere",
	"sous_titres": false,
	"qualite_graphique": "auto",
	"taille_menus": "normale",
	"volume_moteurs": 1.0,
	"volume_roulement": 1.0,
	"volume_ambiance": 1.0,
	"volume_voix": 1.0,
	"volume_reperes": 1.0,
	# Sous-couches du son (0.0..1.5, 1.0 = normal), multipliées par la couche mère
	# (docs/contrats/audio.md) : joints et courbes ⊂ roulement, freins ⊂ moteurs/roulement,
	# vent et rames croisées ⊂ ambiance.
	"volume_joints": 1.0,
	"volume_courbes": 1.0,
	"volume_vent": 1.0,
	"volume_freins": 1.0,
	"volume_rames_croisees": 1.0,
	"voiceover_conduite": false,
	"source_voix": "jeu", # une seule voix : "jeu", "voiceover" (la page fait lire VoiceOver) ou "aucune"
	"baisser_sons_voix": true,
	"radio_frequence": "normale", # radio PCC : "rare", "normale", "frequente" (à documenter dans pont_web.md)
	"retournement_nation": "changement_cabine", # terminus Nation : "changement_cabine" ou "boucle" (core/terminus.gd)
	"danger_voie": "facile", # à pied : "facile" (avertissement, confirmation) ou "realiste" (voie sous tension = accident)
	# Difficulté choisie dans le menu (« facile » ou « realiste ») : la page règle en même temps
	# danger_voie et notation (facile = facile + indulgente, realiste = realiste + stricte).
	"difficulte": "facile",
	# À pied : sensibilité de la vue au doigt (0.5..2.0, 1.0 = normal ; game/pieton, EcranPieton).
	"sensibilite_vue": 1.0,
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


## La manette est TOUJOURS à gauche (décision du joueur du 04/12/2026) : le réglage « main »
## reste enregistré mais ne déplace plus rien. Gardé pour les appelants (boutons à pied…).
func gaucher() -> bool:
	return false


func mode_simple() -> bool:
	return valeurs["mode_commande"] == "simple"


const ECHELLES_INTERFACE := {"tres_petite": 0.8, "petite": 1.0, "moyenne": 1.25, "grande": 1.5}
const OPACITES := {"opaque": 1.0, "legere": 0.8, "moyenne": 0.6, "forte": 0.4}


## Facteur d'agrandissement de l'écran de conduite (réglage « Taille de l'interface »).
func echelle_texte() -> float:
	return float(ECHELLES_INTERFACE.get(valeurs["taille_interface"], 1.0))


## Opacité du fond des panneaux (réglage « Transparence des panneaux »).
func opacite_panneaux() -> float:
	return float(OPACITES.get(valeurs["transparence_panneaux"], 0.8))
