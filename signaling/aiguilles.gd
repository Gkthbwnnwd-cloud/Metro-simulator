class_name Aiguilles
extends RefCounted
## Aiguilles motorisées commandées par le PCC, sans affichage (contrat : docs/contrats/trafic.md).
## D'après le champ "aiguillages" de la ligne (data/lines/M6.json), sauf les aiguilles hors
## de l'axe du jeu (hors_axe) et les croisements. Chaque aiguille a un ou deux « points »
## (une pointe sur une voie ; une bretelle en a un sur chaque voie) :
##   {voie (1 ou 2), pk (pointe), pk_coeur, cote}.
## Positions : "normale" (voie principale, l'itinéraire de toutes les rames du jeu) ou
## "deviee" (voie déviée : autre voie pour une bretelle, voie de service ou raccordement
## pour une aiguille simple) ; pendant une manœuvre, « manoeuvre ».
## Cohérence signal ↔ aiguille : tant qu'une aiguille bouge, n'est pas contrôlée ou n'est
## pas en position normale, le canton qui la contient est fermé (Signalisation.fermer_canton) :
## son signal d'entrée reste rouge. Une position déviée contrôlée est un itinéraire tracé
## pour le joueur seul : le canton reste fermé pour les rames du trafic, le joueur passe sur
## autorisation du PCC (game/branchement_terminus.gd). Rouvert dès que l'aiguille est
## revenue, contrôlée, en position normale.
## Voie 1 = sens +1, voie 2 = sens -1 (comme Signalisation).
##
## Manœuvre à la main (procédure de secours, docs/ligne6/recherche_aiguilles.md) : le PCC
## passe l'aiguille en commande locale (passer_en_local), l'agent sur place retire le verrou
## (deverrouiller), manœuvre au levier (manoeuvrer_main, DUREE_MAIN s), remet le verrou
## (verrouiller), puis rend la commande au PCC (rendre_au_pcc). Pendant tout ce temps
## l'aiguille n'est pas contrôlée : son canton reste fermé.

signal position_changee(id_aiguille: String, position: String)

const DUREE_MANOEUVRE := 4.0 # s : moteur commandé par le PCC
const DUREE_MAIN := 6.0 # s de levier pour faire passer les lames d'une position à l'autre
const LONGUEUR_LAMES := 10.0 # m de la pointe au cœur (simplifié)
const DISTANCE_DEVANT := 150.0 # m : « arrêté devant l'aiguille »

## {id, type, points: [{voie, pk, pk_coeur, cote}], position, cible, minuterie, vers,
##  ligne_raccord, commande ("pcc" | "locale"), verrouillee, duree (manœuvre en cours)}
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
		var vers := "autre_voie" if type == "bretelle" else str(d.get("vers", "inconnu"))
		a.liste.append({"id": "A%d" % (a.liste.size() + 1), "type": type, "points": points,
			"pk": float(d["pk"]), "position": "normale", "cible": "normale", "minuterie": 0.0,
			"vers": vers, "ligne_raccord": str(d.get("ligne", "")), "commande": "pcc",
			"verrouillee": true, "duree": DUREE_MANOEUVRE})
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
	return str(a["position"]) == "normale" and controlee(a)


## Position contrôlée : lames immobiles, verrouillées, commande au PCC.
static func controlee(a: Dictionary) -> bool:
	return float(a["minuterie"]) <= 0.0 and bool(a.get("verrouillee", true)) \
			and str(a.get("commande", "pcc")) == "pcc"


## Lames en mouvement (moteur ou levier).
static func en_mouvement(a: Dictionary) -> bool:
	return float(a["minuterie"]) > 0.0


## Où mène la voie déviée, en mots (voix).
static func destination(a: Dictionary) -> String:
	match str(a.get("vers", "")):
		"autre_voie":
			return "l'autre voie"
		"voie_de_service":
			return "la voie de service"
		"raccord":
			var l := str(a.get("ligne_raccord", ""))
			return ("le raccordement avec la ligne %s" % l.trim_prefix("M")) if l != "" else "un raccordement"
	return "une voie de service"


## Nom parlé : « l'aiguille A6 » ou « la bretelle A6 ».
static func nom_parle(a: Dictionary) -> String:
	return ("la bretelle " if str(a.get("type", "")) == "bretelle" else "l'aiguille ") + str(a.get("id", ""))


## Première aiguille dont un point est devant la tête, sur la voie `voie` (0 : voie du sens),
## à moins de `horizon` m (copie + "distance" jusqu'au point le plus proche + "point"), ou {}.
func aiguille_devant(sens: int, pk_tete: float, horizon: float = DISTANCE_DEVANT, voie: int = 0) -> Dictionary:
	var meilleur: Dictionary = {}
	var v := voie if voie != 0 else voie_du_sens(sens)
	for a in liste:
		var pts: Array = a["points"]
		for i in pts.size():
			var p: Dictionary = pts[i]
			if int(p["voie"]) != v:
				continue
			var d := (minf(float(p["pk"]) * sens, float(p["pk_coeur"]) * sens)) - pk_tete * sens
			if d > 0.0 and d <= horizon and (meilleur.is_empty() or d < float(meilleur["distance"])):
				meilleur = a.duplicate()
				meilleur["distance"] = d
				meilleur["point"] = i
	return meilleur


## Demande au PCC de mettre l'aiguille en `position` (moteur). Refusée si le train roule.
## Renvoie {ok, texte} (texte à dire au joueur, voix du PCC).
func demander(id_aiguille: String, position: String, train_arrete: bool) -> Dictionary:
	var a := aiguille(id_aiguille)
	if a.is_empty():
		return {"ok": false, "texte": "Aucune aiguille devant vous."}
	if not train_arrete:
		return {"ok": false, "texte": "PCC : demande refusée. Arrêtez d'abord le train devant l'aiguille."}
	if str(a.get("commande", "pcc")) == "locale":
		return {"ok": false, "texte": "PCC : l'aiguille %s est en commande locale, manœuvre à la main en cours." % a["id"]}
	if float(a["minuterie"]) > 0.0:
		return {"ok": false, "texte": "PCC : l'aiguille %s est déjà en manœuvre, patientez." % a["id"]}
	if str(a["position"]) == position:
		return {"ok": false, "texte": "PCC : l'aiguille %s est déjà en position %s, contrôlée." % [a["id"], nom_position(position)]}
	a["cible"] = position
	a["minuterie"] = DUREE_MANOEUVRE
	a["duree"] = DUREE_MANOEUVRE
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
	a["commande"] = "pcc"
	a["verrouillee"] = true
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


# ---------- Manœuvre à la main (secours) ----------

## Le PCC donne la commande locale (autorisation de manœuvrer sur place). Vrai si fait.
func passer_en_local(id_aiguille: String) -> bool:
	var a := aiguille(id_aiguille)
	if a.is_empty() or en_mouvement(a):
		return false
	a["commande"] = "locale"
	_maj_signaux()
	return true


## Retire le verrou (calage) des lames : seulement en commande locale, lames immobiles.
func deverrouiller(id_aiguille: String) -> bool:
	var a := aiguille(id_aiguille)
	if a.is_empty() or str(a["commande"]) != "locale" or en_mouvement(a):
		return false
	a["verrouillee"] = false
	_maj_signaux()
	return true


## Coup de levier : les lames passent dans l'autre position en DUREE_MAIN s. Vrai si commencé.
func manoeuvrer_main(id_aiguille: String) -> bool:
	var a := aiguille(id_aiguille)
	if a.is_empty() or str(a["commande"]) != "locale" or bool(a["verrouillee"]) or en_mouvement(a):
		return false
	a["cible"] = "normale" if str(a["position"]) == "deviee" else "deviee"
	a["minuterie"] = DUREE_MAIN
	a["duree"] = DUREE_MAIN
	position_changee.emit(str(a["id"]), "manoeuvre")
	_maj_signaux()
	return true


## Remet le verrou : seulement lames immobiles, au bout de leur course.
func verrouiller(id_aiguille: String) -> bool:
	var a := aiguille(id_aiguille)
	if a.is_empty() or str(a["commande"]) != "locale" or en_mouvement(a):
		return false
	a["verrouillee"] = true
	_maj_signaux()
	return true


## Rend la commande au PCC (aiguille verrouillée) : la position est de nouveau contrôlée.
func rendre_au_pcc(id_aiguille: String) -> bool:
	var a := aiguille(id_aiguille)
	if a.is_empty() or not bool(a["verrouillee"]) or en_mouvement(a):
		return false
	a["commande"] = "pcc"
	position_changee.emit(str(a["id"]), str(a["position"]))
	_maj_signaux()
	return true


## Points d'aiguille (pointe ou cœur) franchis par une tête passée de pk_avant à pk_apres
## sur la voie `voie` (0 : voie du sens) : [{aiguille (copie), element: "pointe" | "coeur",
## bien_placee, point (indice), en_pointe (vrai : prise en pointe, la pointe vient d'abord ;
## faux : prise en talon), pk}], dans l'ordre de passage.
func franchies(sens: int, pk_avant: float, pk_apres: float, voie: int = 0) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var a0 := pk_avant * sens
	var a1 := pk_apres * sens
	var v := voie if voie != 0 else voie_du_sens(sens)
	for a in liste:
		var pts: Array = a["points"]
		for i in pts.size():
			var p: Dictionary = pts[i]
			if int(p["voie"]) != v:
				continue
			var en_pointe := (float(p["pk_coeur"]) - float(p["pk"])) * sens > 0.0
			for el in ["pointe", "coeur"]:
				var pk := float(p["pk"] if el == "pointe" else p["pk_coeur"])
				var x := pk * sens
				if x > a0 and x <= a1:
					res.append({"aiguille": a.duplicate(), "element": el, "bien_placee": bien_placee(a),
						"point": i, "en_pointe": en_pointe, "pk": pk})
	res.sort_custom(func(u: Dictionary, w: Dictionary) -> bool: return float(u["pk"]) * sens < float(w["pk"]) * sens)
	return res


## Ferme le canton de chaque point d'une aiguille qui bouge, n'est pas contrôlée ou n'est pas
## en position normale ; rouvre les cantons qu'elle avait fermés quand tout est revenu en ordre.
func _maj_signaux() -> void:
	if signalisation == null:
		return
	var a_fermer: Dictionary = {}
	for a in liste:
		if bien_placee(a):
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


## Pour l'affichage (monde 3D) : [{id, points, position, deviation 0..1, verrouillee, commande}].
func liste_affichage() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for a in liste:
		var m := float(a["minuterie"])
		var t := 1.0 - m / maxf(float(a.get("duree", DUREE_MANOEUVRE)), 0.01) if m > 0.0 else 1.0
		var depart := 1.0 if str(a["position"]) == "deviee" else 0.0
		var arrivee := 1.0 if str(a["cible"]) == "deviee" else 0.0
		res.append({"id": a["id"], "points": a["points"], "position": a["position"],
			"deviation": lerpf(depart, arrivee, t), "verrouillee": a["verrouillee"], "commande": a["commande"]})
	return res
