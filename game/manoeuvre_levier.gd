class_name ManoeuvreLevier
extends RefCounted
## Manœuvre d'une aiguille à la main, sur place (procédure de secours, sans affichage,
## testable). Voir docs/ligne6/recherche_aiguilles.md : en service normal, les aiguilles
## motorisées sont commandées à distance (PCC, poste) ; la manœuvre à la main n'est faite
## que sur autorisation, aiguille passée en commande locale, voie protégée.
##
## Étapes, une par appui sur le gros bouton « Manœuvrer l'aiguille » (game/manoeuvre_ecran.gd) :
##   autorisation → (PCC, quelques secondes) → deverrouiller → manoeuvrer (lames, DUREE_MAIN s)
##   → verrouiller → rendre → (PCC) → fini.
## Condition de sécurité : courant de traction coupé (le levier est au bord de la voie).
## Chaque étape est dite à la voix (une seule voix à la fois, file des priorités) et a son son :
## « radio_bip », « verrou_aiguille », « levier_aiguille », « lames_aiguille ».

signal dire(texte: String, priorite: int, cle: String)
signal son(nom: String)
signal etape_changee(etape: String)

const DELAI_PCC := 3.0 # s entre la demande radio et la réponse du PCC
const PRIO_PCC := 2
const PRIO_GUIDAGE := 1
const MOTS := {
	"autorisation": "Demander au PCC", "attente_pcc": "Patientez", "deverrouiller": "Retirer le verrou",
	"manoeuvrer": "Manœuvrer le levier", "mouvement": "Patientez", "verrouiller": "Poser le verrou",
	"rendre": "Rendre au PCC", "attente_rendu": "Patientez", "fini": "Aiguille en position"}

var aiguilles: Aiguilles
var id := "" # aiguille manœuvrée
var attendue := "" # position demandée par le PCC pour l'itinéraire ("" : au choix du conducteur)
var etape := "autorisation"
var courant_coupe: Callable # () → bool ; absent : courant considéré coupé
var _delai := 0.0


func _init(p_aiguilles: Aiguilles, p_id: String, p_attendue: String = "") -> void:
	aiguilles = p_aiguilles
	id = p_id
	attendue = p_attendue
	var a := aiguilles.aiguille(id)
	if not a.is_empty() and str(a["commande"]) == "locale":
		etape = "deverrouiller" if bool(a["verrouillee"]) else "manoeuvrer"


func mot() -> String:
	return str(MOTS.get(etape, "Manœuvrer l'aiguille"))


## Phrase complète du bouton (VoiceOver, appui long).
func libelle() -> String:
	return "Manœuvrer l'aiguille %s : %s" % [id, mot().to_lower()]


func position() -> String:
	return str(aiguilles.aiguille(id).get("position", "normale"))


## Phrase d'état du voyant du boîtier (aucune information seulement visuelle).
func phrase_voyant() -> String:
	var a := aiguilles.aiguille(id)
	if a.is_empty():
		return ""
	if Aiguilles.en_mouvement(a):
		return "Voyant rouge clignotant : lames en mouvement."
	if not bool(a["verrouillee"]):
		return "Voyant rouge : aiguille déverrouillée, en position %s." % Aiguilles.nom_position(str(a["position"]))
	if str(a["commande"]) == "locale":
		return "Voyant orange : commande locale, aiguille verrouillée en position %s." % Aiguilles.nom_position(str(a["position"]))
	return "Voyant blanc : aiguille contrôlée en position %s." % Aiguilles.nom_position(str(a["position"]))


func _coupe() -> bool:
	return not courant_coupe.is_valid() or bool(courant_coupe.call())


## Appui sur le gros bouton : l'étape en cours.
func action() -> void:
	var a := aiguilles.aiguille(id)
	if a.is_empty():
		return
	match etape:
		"autorisation":
			son.emit("radio_bip")
			if not _coupe():
				dire.emit("PCC, ici le conducteur, au levier de l'aiguille %s. Je demande à la manœuvrer à la main." % id, PRIO_PCC, "radio")
				dire.emit("PCC : négatif. Le courant traction n'est pas coupé : remontez en sécurité et demandez d'abord la coupure du courant.", PRIO_PCC, "radio")
				return
			if Aiguilles.en_mouvement(a):
				dire.emit("Attendez : les lames bougent encore.", PRIO_GUIDAGE, "levier")
				return
			dire.emit("PCC, ici le conducteur, au levier de l'aiguille %s, courant coupé. Je demande la commande locale pour la manœuvrer à la main." % id, PRIO_PCC, "radio")
			_aller("attente_pcc")
			_delai = DELAI_PCC
		"deverrouiller":
			if aiguilles.deverrouiller(id):
				son.emit("verrou_aiguille")
				dire.emit("Vous retirez le verrou et la cale. Les lames sont libres. Touchez Manœuvrer le levier.", PRIO_GUIDAGE, "levier")
				_aller("manoeuvrer")
		"manoeuvrer":
			if aiguilles.manoeuvrer_main(id):
				son.emit("levier_aiguille")
				son.emit("lames_aiguille")
				var vers := Aiguilles.nom_position(str(aiguilles.aiguille(id)["cible"]))
				dire.emit("Vous tirez le levier. Les lames glissent vers la position %s." % vers, PRIO_GUIDAGE, "levier")
				_aller("mouvement")
		"verrouiller":
			if aiguilles.verrouiller(id):
				son.emit("verrou_aiguille")
				dire.emit("Verrou posé, aiguille calée en position %s. Touchez Rendre au PCC." % Aiguilles.nom_position(position()), PRIO_GUIDAGE, "levier")
				_aller("rendre")
		"rendre":
			son.emit("radio_bip")
			dire.emit("PCC, ici le conducteur : aiguille %s manœuvrée à la main, en position %s, verrouillée. Je vous rends la commande." % [id, Aiguilles.nom_position(position())], PRIO_PCC, "radio")
			_aller("attente_rendu")
			_delai = DELAI_PCC * 0.7
		"attente_pcc", "mouvement", "attente_rendu":
			dire.emit("Patientez.", PRIO_GUIDAGE, "levier")
		"fini":
			dire.emit("%s Remontez dans la cabine." % phrase_voyant(), PRIO_GUIDAGE, "levier")


func avancer(dt: float) -> void:
	match etape:
		"attente_pcc":
			_delai -= dt
			if _delai <= 0.0:
				if aiguilles.passer_en_local(id):
					var suite := (" Mettez-la en position %s." % Aiguilles.nom_position(attendue)) if attendue != "" else ""
					son.emit("radio_bip")
					dire.emit("PCC : bien reçu. Je vous donne la commande locale de l'aiguille %s. Les signaux qui la protègent sont fermés.%s" % [id, suite], PRIO_PCC, "radio")
					_aller("deverrouiller")
				else:
					_delai = 0.5
		"mouvement":
			var a := aiguilles.aiguille(id)
			if not Aiguilles.en_mouvement(a):
				son.emit("verrou_aiguille")
				var p := Aiguilles.nom_position(str(a["position"]))
				if attendue != "" and str(a["position"]) != attendue:
					dire.emit("Lames en position %s. Attention : le PCC attend la position %s. Touchez de nouveau Manœuvrer le levier." % [p, Aiguilles.nom_position(attendue)], PRIO_GUIDAGE, "levier")
					_aller("manoeuvrer")
				else:
					dire.emit("Lames en position %s, bien appliquées contre le rail. Touchez Poser le verrou." % p, PRIO_GUIDAGE, "levier")
					_aller("verrouiller")
		"attente_rendu":
			_delai -= dt
			if _delai <= 0.0 and aiguilles.rendre_au_pcc(id):
				son.emit("radio_bip")
				dire.emit("PCC : bien reçu. Aiguille %s contrôlée en position %s. Remontez dans la cabine, puis rétablissez le courant." % [id, Aiguilles.nom_position(position())], PRIO_PCC, "radio")
				_aller("fini")


func termine() -> bool:
	return etape == "fini"


func _aller(e: String) -> void:
	etape = e
	etape_changee.emit(e)
