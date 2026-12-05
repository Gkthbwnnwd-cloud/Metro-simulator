class_name ItineraireVoie
extends RefCounted
## Itinéraire réel de la rame du joueur sur les voies (sans affichage, testable) : sur quelle
## voie elle roule et où elle change de voie en passant sur une aiguille déviée.
##
## Le trajet (core/trajet.gd) est repéré par PK et par sens ; sans itinéraire, la rame roule
## toujours sur la voie de son sens (voie 1 en sens +1, voie 2 en sens -1). Avec lui :
## - « facteur » f(pk) : +1 sur la voie du sens, -1 sur l'autre voie (contre-voie, par
##   exemple au départ d'un quai après un changement de cabine), entre les deux sur la
##   diagonale d'une bretelle prise en position déviée ;
## - « écart » e(pk) (m, repère de la ligne, + à droite des PK croissants) : la rame quitte
##   la ligne par la voie déviée d'une aiguille simple (voie de service, raccordement).
## Trajet.transform() en tient compte : cabine, phares et rame vue à pied suivent la voie déviée.
##
## passage() applique les aiguilles franchies : prise en pointe d'une aiguille déviée →
## la rame emprunte la voie déviée ; prise en talon d'une aiguille mal placée → talonnage.
## Événements renvoyés (pour le son et les fautes, docs/contrats/trafic.md § Aiguilles) :
##   {id, element: "pointe" | "coeur", en_pointe, deviee, talonnee, non_controlee, pk, type, vers}.

const LONGUEUR_DEVIEE := 22.0 # = Aiguillages.LONGUEUR_DEVIEE (voie déviée dessinée)
const ECART_DEFAUT := 2.6 # m : écart de la voie déviée à son bout, sans plan (tests)

var sens := 1
var entraxe := 3.3
var f0 := 1.0
## {a, b (pk de début et de fin), f_a, f_b, e_a, e_b, id, type}
var segments: Array[Dictionary] = []
var _attendus: Array[Dictionary] = [] # événements à émettre quand la tête passe leur pk
var _en_cours: Dictionary = {} # id d'aiguille dont la voie déviée est en cours → pk de fin


static func creer(p_sens: int, p_entraxe: float, voie_depart: int = 0) -> ItineraireVoie:
	var it := ItineraireVoie.new()
	it.sens = p_sens
	it.entraxe = p_entraxe
	if voie_depart != 0 and voie_depart != Aiguilles.voie_du_sens(p_sens):
		it.f0 = -1.0
	return it


## Facteur de voie au pk (voir en tête).
func facteur(pk: float) -> float:
	var f := f0
	for s in segments:
		var a := float(s["a"]) * sens
		var b := float(s["b"]) * sens
		var x := pk * sens
		if x <= a:
			return f
		if x < b:
			return lerpf(float(s["f_a"]), float(s["f_b"]), (x - a) / (b - a))
		f = float(s["f_b"])
	return f


## Écart latéral de la voie de service au pk (0 : sur une voie principale).
func ecart(pk: float) -> float:
	var e := 0.0
	for s in segments:
		var a := float(s["a"]) * sens
		var b := float(s["b"]) * sens
		var x := pk * sens
		if x <= a:
			return e
		if x < b:
			return lerpf(float(s["e_a"]), float(s["e_b"]), (x - a) / (b - a))
		e = float(s["e_b"])
	return e


## Décalage latéral à passer à LineData.transform_voie (repère du sens), `dec` compris
## (écart du quai central, pas des secousses).
func decalage(pk: float, dec: float) -> float:
	return (entraxe * 0.5 + dec) * facteur(pk) - entraxe * 0.5 + ecart(pk) * float(sens)


## Voie (1 ou 2) sous la tête au pk.
func voie_a(pk: float) -> int:
	return 1 if facteur(pk) * float(sens) > 0.0 else 2


func contre_voie(pk: float) -> bool:
	return voie_a(pk) != Aiguilles.voie_du_sens(sens)


## Vrai si la tête a quitté la ligne par une voie de service (écart non nul).
func hors_ligne(pk: float) -> bool:
	return absf(ecart(pk)) > 0.01


## Mètres parcourus sur la voie de service au pk (0 si sur la ligne).
func parcouru_service(pk: float) -> float:
	for s in segments:
		if absf(float(s["e_b"])) > 0.01 and (pk - float(s["a"])) * sens > 0.0:
			return (pk - float(s["a"])) * sens
	return 0.0


## Longueur de la voie de service empruntée (0 si aucune).
func longueur_service() -> float:
	for s in segments:
		if absf(float(s["e_b"])) > 0.01:
			return absf(float(s["b"]) - float(s["a"]))
	return 0.0


## Applique les aiguilles franchies par la tête de pk_avant à pk_apres. `ecart_devie` :
## Callable(pk_fin, x0, vers) → écart de la voie déviée à son bout (Aiguillages.ecart_devie),
## facultatif. Renvoie les événements de passage, dans l'ordre.
func passage(aig: Aiguilles, pk_avant: float, pk_apres: float, ecart_devie: Callable = Callable()) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	if aig == null or pk_avant == pk_apres:
		return res
	# Points attendus sur la voie déviée (cœur, talon de l'autre bout de la bretelle).
	for e in _attendus.duplicate():
		var x := float(e["pk"]) * sens
		if x > pk_avant * sens and x <= pk_apres * sens:
			res.append(e)
			_attendus.erase(e)
	for id in _en_cours.keys():
		if (pk_apres - float(_en_cours[id])) * sens > 0.5:
			_en_cours.erase(id)
	if hors_ligne(pk_avant):
		return res
	for f in aig.franchies(sens, pk_avant, pk_apres, voie_a(pk_avant)):
		var a: Dictionary = f["aiguille"]
		var id := str(a["id"])
		if _en_cours.has(id):
			continue # bretelle en cours de traversée : ses points viennent par _attendus
		var evt := {"id": id, "element": f["element"], "en_pointe": f["en_pointe"], "deviee": false,
			"talonnee": false, "non_controlee": not Aiguilles.controlee(a), "pk": f["pk"],
			"type": a["type"], "vers": a.get("vers", ""), "position": a["position"]}
		var premier := (str(f["element"]) == "pointe") == bool(f["en_pointe"])
		if premier and bool(f["en_pointe"]):
			# Prise en pointe : la rame suit les lames.
			if str(a["position"]) == "deviee":
				evt["deviee"] = true
				_prendre_deviee(a, int(f["point"]), ecart_devie)
		elif premier:
			# Prise en talon depuis la voie principale : les lames doivent être en position normale.
			evt["talonnee"] = str(a["position"]) != "normale" or Aiguilles.en_mouvement(a)
		res.append(evt)
	return res


func _prendre_deviee(a: Dictionary, i_point: int, ecart_devie: Callable) -> void:
	var pts: Array = a["points"]
	var p: Dictionary = pts[i_point]
	var pk := float(p["pk"])
	var id := str(a["id"])
	var base := {"id": id, "en_pointe": true, "deviee": true, "talonnee": false, "non_controlee": false,
		"type": a["type"], "vers": a.get("vers", ""), "position": "deviee"}
	var f_a := facteur(pk)
	if str(a["type"]) == "bretelle" and pts.size() > 1:
		var autre: Dictionary = pts[1 - i_point]
		var pk_b := float(autre["pk"])
		segments.append({"a": pk, "b": pk_b, "f_a": f_a, "f_b": -f_a, "e_a": 0.0, "e_b": 0.0, "id": id, "type": "bretelle"})
		_en_cours[id] = pk_b
		var c := base.duplicate()
		c["element"] = "coeur"
		c["pk"] = lerpf(pk, pk_b, 0.5)
		_attendus.append(c)
		var t := base.duplicate()
		t["element"] = "pointe" # talon des lames de l'autre bout : choc de la pointe
		t["en_pointe"] = false
		t["pk"] = pk_b
		_attendus.append(t)
		return
	var pk_b := pk + float(sens) * LONGUEUR_DEVIEE
	# Côté de la voie déviée dans le repère de la ligne (comme Aiguillages.construire).
	var vers := 1.0 if str(p.get("cote", "droite")) == "droite" else -1.0
	var x0 := (1.0 if int(p["voie"]) == 1 else -1.0) * entraxe * 0.5
	var ec := float(ecart_devie.call(pk_b, x0, vers)) if ecart_devie.is_valid() else ECART_DEFAUT
	segments.append({"a": pk, "b": pk_b, "f_a": f_a, "f_b": f_a, "e_a": 0.0, "e_b": vers * ec, "id": id, "type": "simple"})
	_en_cours[id] = pk_b
	var c := base.duplicate()
	c["element"] = "coeur"
	c["pk"] = float(p["pk_coeur"])
	_attendus.append(c)


## Côté du quai (« droite » / « gauche », dans le sens de marche) d'une station pour une rame
## du sens `p_sens` sur la voie `voie` : à contre-voie, le quai de l'autre voie est de l'autre côté.
static func cote_quai(station: Dictionary, voie: int, p_sens: int) -> String:
	var cote := str(station.get("cote_quai_sens1" if voie == 1 else "cote_quai_sens2", "droite"))
	if voie == Aiguilles.voie_du_sens(p_sens):
		return cote
	return "gauche" if cote == "droite" else "droite"
