class_name FileVoix
extends RefCounted
## File d'attente des messages parlés : une seule voix à la fois, par priorité.
## Valeurs de priorité : 0 sécurité, 1 guidage, 2 radio du PCC, 3 annonces. Ordre de passage
## (demande du joueur du 04/12/2026 : priorité à la radio et à la sécurité) :
## sécurité > radio du PCC > guidage > annonces (voir rang()). Un message plus important coupe
## le message en cours. Un message de même « clé » remplace l'ancien (ex. les crans).
## Les messages trop vieux sont abandonnés (« 50 mètres » ne sert plus à rien après 3 s).
## Un message peut porter des clips pré-enregistrés (« clips » : ids du catalogue) et leur
## durée réelle (« duree ») : le chien de garde attend alors la vraie fin du clip.
## Une seule voix (demande du joueur du 05/12/2026) : clips et synthèse passent par CETTE file ;
## le chien de garde ne passe au message suivant qu'après la fin la plus tardive possible du
## message en cours (pour la synthèse de la page : son propre délai de secours, voix.js), et le
## message suivant coupe toujours ce qui pourrait encore parler (accessibility/guide_vocal.gd).
## Aucun texte dit deux fois : un texte identique à celui qui est dit, en attente ou dit il y a
## moins de DEDOUBLONNAGE_S secondes est ignoré (sauf « Répéter » et les crans).

signal parler(id: int, texte: String, interrompre: bool)
signal couper

const CLES_REMPLACABLES := ["cran", "distance", "conseil", "survitesse", "portes", "arret"]
const DUREE_VIE := {"cran": 1.5, "distance": 2.5, "survitesse": 3.0, "limitation": 4.0}
const DEDOUBLONNAGE_S := 8.0
const CLES_SANS_DEDOUBLONNAGE := ["repeter", "cran"]
## Délai de secours de la synthèse de la page (web/src/voix.js) : 4 s + 95 ms par caractère.
const SECOURS_SYNTHESE_S := 4.0
const SECOURS_SYNTHESE_PAR_CARACTERE_S := 0.095

var en_cours: Dictionary = {}
var attente: Array[Dictionary] = []
var dernier_texte := ""
var dernier_clips: Array = []
var derniere_duree := 0.0
var temps := 0.0
var debit := 1.0 # débit de la synthèse (réglage debit_voix) : allonge le chien de garde
var _prochain_id := 1
var _dits_recemment: Dictionary = {} # texte → temps où il a commencé à être dit


func demander(texte: String, priorite: int, cle: String,
		clips: Array = [], duree: float = 0.0) -> void:
	var m := {"id": _prochain_id, "texte": texte, "priorite": priorite, "cle": cle,
		"expire": temps + DUREE_VIE.get(cle, 20.0), "debut": 0.0, "clips": clips, "duree": duree}
	_prochain_id += 1
	if deja_dit(texte, cle):
		return
	attente = attente.filter(func(x): return x["cle"] != cle or cle == "")
	if en_cours.is_empty():
		_dire(m, false)
	elif rang(priorite) < rang(int(en_cours["priorite"])) or (cle == en_cours["cle"] and cle in CLES_REMPLACABLES):
		_dire(m, true)
	else:
		attente.append(m)
		attente.sort_custom(func(a, b): return rang(a["priorite"]) < rang(b["priorite"]) or (a["priorite"] == b["priorite"] and a["id"] < b["id"]))


## Vrai si ce texte est en train d'être dit, attend déjà, ou a été dit il y a peu.
func deja_dit(texte: String, cle: String) -> bool:
	if cle in CLES_SANS_DEDOUBLONNAGE or texte.strip_edges() == "":
		return false
	if not en_cours.is_empty() and en_cours["texte"] == texte:
		return true
	for m in attente:
		if m["texte"] == texte:
			return true
	return _dits_recemment.has(texte) and temps - float(_dits_recemment[texte]) < DEDOUBLONNAGE_S


## Rang de passage d'une priorité (plus petit = passe avant) : sécurité, puis radio du PCC,
## puis guidage, puis annonces aux voyageurs.
static func rang(priorite: int) -> int:
	match priorite:
		0:
			return 0
		2:
			return 1
		1:
			return 2
	return maxi(3, priorite)


## La voix a fini de dire le message `id` (ou a échoué).
func fin(id: int) -> void:
	if en_cours.is_empty() or en_cours["id"] != id:
		return
	en_cours = {}
	_suivant()


## Chien de garde : si la fin n'est jamais signalée (bug connu d'iOS), on passe au suivant.
func avancer(dt: float) -> void:
	temps += dt
	if not en_cours.is_empty() and temps - en_cours["debut"] > duree_maximale(en_cours, debit):
		en_cours = {}
		_suivant()


func repeter() -> void:
	if dernier_texte != "":
		demander(dernier_texte, 1, "repeter", dernier_clips, derniere_duree)


func vider() -> void:
	attente.clear()
	if not en_cours.is_empty():
		en_cours = {}
		couper.emit()


static func duree_estimee(texte: String) -> float:
	return 0.6 + texte.length() / 13.0


## Durée réelle du clip si elle est connue, sinon estimation d'après le texte.
static func duree_message(m: Dictionary) -> float:
	var d := float(m.get("duree", 0.0))
	return d if d > 0.0 else duree_estimee(str(m.get("texte", "")))


## Durée au bout de laquelle le message est sûrement fini (chien de garde) : clip, sa durée
## réelle + 1 s ; synthèse, le délai de secours de la page (qui signale toujours la fin) + 1 s.
static func duree_maximale(m: Dictionary, p_debit: float = 1.0) -> float:
	if float(m.get("duree", 0.0)) > 0.0 and not (m.get("clips", []) as Array).is_empty():
		return float(m["duree"]) + 1.0
	var n := str(m.get("texte", "")).length()
	return maxf(SECOURS_SYNTHESE_S + n * SECOURS_SYNTHESE_PAR_CARACTERE_S / clampf(p_debit, 0.5, 2.0), duree_message(m) + 2.0) + 1.0


func _suivant() -> void:
	while not attente.is_empty():
		var m: Dictionary = attente.pop_front()
		if m["expire"] >= temps:
			_dire(m, false)
			return


func _dire(m: Dictionary, interrompre: bool) -> void:
	m["debut"] = temps
	en_cours = m
	_dits_recemment[m["texte"]] = temps
	if _dits_recemment.size() > 64:
		for t in _dits_recemment.keys():
			if temps - float(_dits_recemment[t]) >= DEDOUBLONNAGE_S:
				_dits_recemment.erase(t)
	if m["cle"] != "cran" and m["cle"] != "distance":
		dernier_texte = m["texte"]
		dernier_clips = m.get("clips", [])
		derniere_duree = float(m.get("duree", 0.0))
	parler.emit(m["id"], m["texte"], interrompre)
