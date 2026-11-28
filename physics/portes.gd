class_name Portes
extends RefCounted
## Portes de la rame : ouverture d'un côté, sonnerie, fermeture.
## La traction n'est autorisée que portes FERMEES (asservissement réel).

signal etat_change(etat: int, cote: String)

enum Etat { FERMEES, OUVERTURE, OUVERTES, SONNERIE, FERMETURE }

const NOMS := {
	Etat.FERMEES: "fermées", Etat.OUVERTURE: "en ouverture", Etat.OUVERTES: "ouvertes",
	Etat.SONNERIE: "sonnerie", Etat.FERMETURE: "en fermeture",
}

var etat: int = Etat.FERMEES
var cote := "droite" # côté ouvert, par rapport au sens de marche
var minuterie := 0.0
var duree_ouverture := 2.5
var duree_sonnerie := 2.0
var duree_fermeture := 2.5


func _init(spec: TrainSpec = null) -> void:
	if spec != null:
		duree_ouverture = spec.duree_ouverture_portes
		duree_sonnerie = spec.duree_sonnerie
		duree_fermeture = spec.duree_fermeture_portes


func fermees() -> bool:
	return etat == Etat.FERMEES


func ouvertes() -> bool:
	return etat == Etat.OUVERTES


func en_mouvement() -> bool:
	return etat == Etat.OUVERTURE or etat == Etat.SONNERIE or etat == Etat.FERMETURE


func ouvrir(p_cote: String) -> bool:
	if etat != Etat.FERMEES:
		return false
	cote = p_cote
	_changer(Etat.OUVERTURE, duree_ouverture)
	return true


func fermer() -> bool:
	if etat != Etat.OUVERTES:
		return false
	_changer(Etat.SONNERIE, duree_sonnerie)
	return true


func avancer(dt: float) -> void:
	if not en_mouvement():
		return
	minuterie -= dt
	if minuterie > 0.0:
		return
	match etat:
		Etat.OUVERTURE:
			_changer(Etat.OUVERTES, 0.0)
		Etat.SONNERIE:
			_changer(Etat.FERMETURE, duree_fermeture)
		Etat.FERMETURE:
			_changer(Etat.FERMEES, 0.0)


func _changer(nouvel: int, duree: float) -> void:
	etat = nouvel
	minuterie = duree
	etat_change.emit(etat, cote)


func vers_dict() -> Dictionary:
	return {"etat": etat, "cote": cote, "minuterie": minuterie}


func depuis_dict(d: Dictionary) -> void:
	etat = int(d.get("etat", Etat.FERMEES))
	cote = d.get("cote", "droite")
	minuterie = d.get("minuterie", 0.0)
