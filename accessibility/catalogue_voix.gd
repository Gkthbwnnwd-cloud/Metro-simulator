class_name CatalogueVoix
extends RefCounted
## Catalogue des voix pré-enregistrées (data/voix/catalogue.json, fabriqué par
## tools/voix/generer_voix.py) : id → texte, voix, effet, priorité, clé, durée.
## Donne aussi la table texte → id : une phrase dite par le jeu qui existe en clip
## est jouée en voix enregistrée au lieu de la synthèse de l'appareil.

const CHEMIN := "res://data/voix/catalogue.json"
const DOSSIER := "res://audio/voix/"
## En cas de texte identique, la voix la plus utile au conducteur l'emporte.
const ORDRE_VOIX := ["guidage", "annonce", "pcc", "pcc2", "pcc_cri"]

var messages: Dictionary = {}
var _par_texte: Dictionary = {}


func _init(chemin: String = CHEMIN) -> void:
	if not FileAccess.file_exists(chemin):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("messages")) != TYPE_DICTIONARY:
		push_warning("CatalogueVoix : catalogue illisible " + chemin)
		return
	messages = d["messages"]
	var ids := messages.keys()
	ids.sort()
	for id in ids:
		var t := normaliser(str(messages[id]["texte"]))
		if not _par_texte.has(t) or _rang(id) < _rang(_par_texte[t]):
			_par_texte[t] = id


## Forme de comparaison : sans espaces ni ponctuation finale, en minuscules.
static func normaliser(texte: String) -> String:
	var t := texte.strip_edges().to_lower()
	while t.length() > 0 and ".!?:; ".contains(t[t.length() - 1]):
		t = t.substr(0, t.length() - 1)
	return t


func contient(id: String) -> bool:
	return messages.has(id)


## Id du clip qui dit exactement `texte`, ou "" s'il n'y en a pas.
func id_pour(texte: String) -> String:
	return _par_texte.get(normaliser(texte), "")


func texte(id: String) -> String:
	return str(messages.get(id, {}).get("texte", ""))


func duree(id: String) -> float:
	return float(messages.get(id, {}).get("duree_s", 0.0))


func priorite(id: String) -> int:
	return int(messages.get(id, {}).get("priorite", 1))


func cle(id: String) -> String:
	return str(messages.get(id, {}).get("cle", ""))


func chemin_clip(id: String) -> String:
	return DOSSIER + id + ".ogg"


func _rang(id: String) -> int:
	var r := ORDRE_VOIX.find(str(messages[id].get("voix", "")))
	return r if r >= 0 else ORDRE_VOIX.size()
