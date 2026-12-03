class_name Aiguilles
extends RefCounted
## Aiguilles commandées par le PCC, sans affichage (contrat : docs/contrats/trafic.md).
## D'après le champ "aiguillages" de la ligne (data/lines/M6.json), sauf les aiguilles hors
## de l'axe du jeu (hors_axe) et les croisements. Chaque aiguille a un ou deux « points »
## (une pointe sur une voie ; une bretelle en a un sur chaque voie) :
##   {voie (1 ou 2), pk (pointe), pk_coeur, cote}.
## Positions : "normale" (voie principale, l'itinéraire de toutes les rames du jeu) ou
## "deviee" ; pendant une manœuvre (DUREE_MANOEUVRE s), « manoeuvre ».
## Cohérence signal ↔ aiguille : tant qu'une aiguille bouge ou n'est pas en position
## normale, le canton qui la contient est fermé (Signalisation.fermer_canton) : son signal
## d'entrée reste rouge. Rouvert dès qu'elle est revenue, contrôlée, en position normale.
## Voie 1 = sens +1, voie 2 = sens -1 (comme Signalisation).

signal position_changee(id_aiguille: String, position: String)

const DUREE_MANOEUVRE := 4.0
const LONGUEUR_LAMES := 10.0 # m de la pointe au cœur (simplifié)
const DISTANCE_DEVANT := 150.0 # m : « arrêté devant l'aiguille »

## {id, type, points: [{voie, pk, pk_coeur, cote}], position, cible, minuterie}
var liste: Array[Dictionary] = []
var signalisation: Signalisation
var _fermes: Dictionary = {} # indice de canton fermé par une aiguille → vrai


static func creer(brut: Array, p_signalisation: Signalisation = null) -> Aiguilles:
	var a := Aiguilles.new()
	a.signalisation = p_signalisation
	for e in brut:
		if typeof(e) != TYPE_DICTIONARY or bool((e as Dictionary).get("hors_axe", false)):
			continue
		var d: Dictionary = e
		var type := str(d.get("type", ""))
		var points: Array = []
		if type == "simple":
			var sens_pointe := -1.0 if str(d.get("pointe", "sens1")) == "sens2" else 1.0
			points.append(_point(int(d.get("voie", 1)), float(d["pk"]), sens_pointe, str(d.get("cote", "droite"))))
		elif type == "bretelle":
			var p1 := float(d.get("pk_voie1", d["pk"]))
			var p2 := float(d.get("pk_voie2", d["pk"]))
			var dir := signf(p2 - p1) if p2 != p1 else 1.0
			points.append(_point(1, p1, dir, "gauche"))
			points.append(_point(2, p2, -dir, "droite"))
		else:
			continue
		a.liste.append({"id": "A%d" % (a.liste.size() + 1), "type": type, "points": points,
			"pk": float(d["pk"]), "position": "normale", "cible": "normale", "minuterie": 0.0})
	return a


## Lit "aiguillages" dans data/lines/<id>.json (LineData ne le transporte pas).
static func depuis_ligne(ligne: LineData, p_signalisation: Signalisation = null) -> Aiguilles:
	var chemin := "res://data/lines/%s.json" % ligne.id
	var brut: Array = []
	if ligne.id != "" and FileAccess.file_exists(chemin):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		if typeof(d) == TYPE_DICTIONARY and typeof((d as Dictionary).get("aiguillages")) == TYPE_ARRAY:
			brut = d["aiguillages"]
	return creer(brut, p_signalisation)


static func _point(voie: int, pk: float, sens_pointe: float, cote: String) -> Dictionary:
	return {"voie": voie, "pk": pk, "pk_coeur": pk + sens_pointe * LONGUEUR_LAMES, "cote": cote}


static func voie_du_sens(sens: int) -> int:
	return 1 if sens > 0 else 2


func aiguille(id_aiguille: String) -> Dictionary:
	for a in liste:
		if a["id"] == id_aiguille:
			return a
	return {}


## Contrôlée en position normale (seul itinéraire des rames du jeu).
static func bien_placee(a: Dictionary) -> bool:
	return str(a["position"]) == "normale" and float(a["minuterie"]) <= 0.0


## Première aiguille dont un point est devant la tête, sur la voie du sens, à moins de
## `horizon` m (copie + "distance" jusqu'au point le plus proche), ou {}.
func aiguille_devant(sens: int, pk_tete: float, horizon: float = DISTANCE_DEVANT) -> Dictionary:
	var meilleur: Dictionary = {}
	for a in liste:
		for p in a["points"]:
			if int(p["voie"]) != voie_du_sens(sens):
				continue
			var d := (minf(float(p["pk"]) * sens, float(p["pk_coeur"]) * sens)) - pk_tete * sens
			if d > 0.0 and d <= horizon and (meilleur.is_empty() or d < float(meilleur["distance"])):
				meilleur = a.duplicate()
				meilleur["distance"] = d
	return meilleur


## Demande au PCC de mettre l'aiguille en `position`. Refusée si le train roule.
## Renvoie {ok, texte} (texte à dire au joueur, voix du PCC).
func demander(id_aiguille: String, position: String, train_arrete: bool) -> Dictionary:
	var a := aiguille(id_aiguille)
	if a.is_empty():
		return {"ok": false, "texte": "Aucune aiguille devant vous."}
	if not train_arrete:
		return {"ok": false, "texte": "PCC : demande refusée. Arrêtez d'abord le train devant l'aiguille."}
	if float(a["minuterie"]) > 0.0:
		return {"ok": false, "texte": "PCC : l'aiguille %s est déjà en manœuvre, patientez." % a["id"]}
	if str(a["position"]) == position:
		return {"ok": false, "texte": "PCC : l'aiguille %s est déjà en position %s, contrôlée." % [a["id"], nom_position(position)]}
	a["cible"] = position
	a["minuterie"] = DUREE_MANOEUVRE
	position_changee.emit(str(a["id"]), "manoeuvre")
	_maj_signaux()
	return {"ok": true, "texte": "PCC : bien reçu, je manœuvre l'aiguille %s en position %s. Attendez le signal." % [a["id"], nom_position(position)]}


## Scénario (exploitation, terminus) : met l'aiguille en `position` sans délai.
func forcer(id_aiguille: String, position: String) -> void:
	var a := aiguille(id_aiguille)
	if a.is_empty():
		return
	a["position"] = position
	a["cible"] = position
	a["minuterie"] = 0.0
	position_changee.emit(str(a["id"]), position)
	_maj_signaux()


static func nom_position(position: String) -> String:
	return "déviée" if position == "deviee" else position


func avancer(dt: float) -> void:
	for a in liste:
		var m := float(a["minuterie"])
		if m <= 0.0:
			continue
		m -= dt
		a["minuterie"] = maxf(m, 0.0)
		if m <= 0.0:
			a["position"] = a["cible"]
			position_changee.emit(str(a["id"]), str(a["position"]))
			_maj_signaux()


## Points d'aiguille (pointe ou cœur) franchis par une tête passée de pk_avant à pk_apres
## sur la voie du sens : [{aiguille (copie), element: "pointe" | "coeur", bien_placee}].
func franchies(sens: int, pk_avant: float, pk_apres: float) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var a0 := pk_avant * sens
	var a1 := pk_apres * sens
	for a in liste:
		for p in a["points"]:
			if int(p["voie"]) != voie_du_sens(sens):
				continue
			for el in ["pointe", "coeur"]:
				var x := float(p["pk"] if el == "pointe" else p["pk_coeur"]) * sens
				if x > a0 and x <= a1:
					res.append({"aiguille": a.duplicate(), "element": el, "bien_placee": bien_placee(a)})
	return res


## Ferme le canton de chaque point d'une aiguille qui bouge ou est mal placée ; rouvre les
## cantons qu'elle avait fermés quand tout est revenu en ordre.
func _maj_signaux() -> void:
	if signalisation == null:
		return
	var a_fermer: Dictionary = {}
	for a in liste:
		if bien_placee(a) and float(a["minuterie"]) <= 0.0:
			continue
		for p in a["points"]:
			var sens := 1 if int(p["voie"]) == 1 else -1
			var i := signalisation.canton_a(sens, float(p["pk"]))
			if i >= 0:
				a_fermer[i] = true
	for i in a_fermer.keys():
		if not _fermes.has(i):
			signalisation.fermer_canton(int(i), true)
	for i in _fermes.keys():
		if not a_fermer.has(i):
			signalisation.fermer_canton(int(i), false)
	_fermes = a_fermer


## Pour l'affichage (monde 3D) : [{id, points, position, progression 0..1 vers la cible}].
func liste_affichage() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for a in liste:
		var m := float(a["minuterie"])
		var t := 1.0 - m / DUREE_MANOEUVRE if m > 0.0 else 1.0
		var depart := 1.0 if str(a["position"]) == "deviee" else 0.0
		var arrivee := 1.0 if str(a["cible"]) == "deviee" else 0.0
		res.append({"id": a["id"], "points": a["points"], "position": a["position"],
			"deviation": lerpf(depart, arrivee, t)})
	return res
