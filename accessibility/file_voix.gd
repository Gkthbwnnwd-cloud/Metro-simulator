class_name FileVoix
extends RefCounted
## File d'attente des messages parlés : une seule voix à la fois, par priorité.
## 0 sécurité > 1 guidage > 2 PCC > 3 annonces. Un message plus important coupe
## le message en cours. Un message de même « clé » remplace l'ancien (ex. les crans).
## Les messages trop vieux sont abandonnés (« 50 mètres » ne sert plus à rien après 3 s).

signal parler(id: int, texte: String, interrompre: bool)
signal couper

const CLES_REMPLACABLES := ["cran", "distance", "conseil", "survitesse", "portes", "arret"]
const DUREE_VIE := {"cran": 1.5, "distance": 2.5, "survitesse": 3.0, "limitation": 4.0}

var en_cours: Dictionary = {}
var attente: Array[Dictionary] = []
var dernier_texte := ""
var temps := 0.0
var _prochain_id := 1


func demander(texte: String, priorite: int, cle: String) -> void:
	var m := {"id": _prochain_id, "texte": texte, "priorite": priorite, "cle": cle,
		"expire": temps + DUREE_VIE.get(cle, 20.0), "debut": 0.0}
	_prochain_id += 1
	attente = attente.filter(func(x): return x["cle"] != cle or cle == "")
	if en_cours.is_empty():
		_dire(m, false)
	elif priorite < en_cours["priorite"] or (cle == en_cours["cle"] and cle in CLES_REMPLACABLES):
		_dire(m, true)
	else:
		attente.append(m)
		attente.sort_custom(func(a, b): return a["priorite"] < b["priorite"] or (a["priorite"] == b["priorite"] and a["id"] < b["id"]))


## La voix a fini de dire le message `id` (ou a échoué).
func fin(id: int) -> void:
	if en_cours.is_empty() or en_cours["id"] != id:
		return
	en_cours = {}
	_suivant()


## Chien de garde : si la fin n'est jamais signalée (bug connu d'iOS), on passe au suivant.
func avancer(dt: float) -> void:
	temps += dt
	if not en_cours.is_empty() and temps - en_cours["debut"] > duree_estimee(en_cours["texte"]) + 2.0:
		en_cours = {}
		_suivant()


func repeter() -> void:
	if dernier_texte != "":
		demander(dernier_texte, 1, "repeter")


func vider() -> void:
	attente.clear()
	if not en_cours.is_empty():
		en_cours = {}
		couper.emit()


static func duree_estimee(texte: String) -> float:
	return 0.6 + texte.length() / 13.0


func _suivant() -> void:
	while not attente.is_empty():
		var m: Dictionary = attente.pop_front()
		if m["expire"] >= temps:
			_dire(m, false)
			return


func _dire(m: Dictionary, interrompre: bool) -> void:
	m["debut"] = temps
	en_cours = m
	if m["cle"] != "cran" and m["cle"] != "distance":
		dernier_texte = m["texte"]
	parler.emit(m["id"], m["texte"], interrompre)
