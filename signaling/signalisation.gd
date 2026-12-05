class_name Signalisation
extends RefCounted
## Cantons et signaux lumineux de la ligne (block automatique simplifié), sans affichage.
##
## Découpage (voir docs/contrats/trafic.md) : sur chaque voie, une borne au signal de sortie
## de chaque station (bout du quai + MARGE_SIGNAL, même position que les signaux du monde,
## world/morceaux/plan_ligne.gd) ; chaque interstation (d'une sortie à la suivante) est
## coupée en n cantons égaux, n = plafond(longueur / 300 m) (2 ou 3 sur la ligne 6, soit
## 150 à 300 m chacun ; 1 seul si l'interstation fait moins de 300 m). Un canton de plus
## couvre chaque extrémité de la ligne (zone d'arrivée et de départ des rames du jeu).
##
## Un signal à l'entrée de chaque canton (sauf aux extrémités de la ligne) :
## - ARRET (rouge, carré, « ARRÊT ») : canton occupé (ou fermé par un scénario) ;
## - AVERTISSEMENT (jaune, triangle, « AVERTISSEMENT ») : le canton suivant est occupé ;
## - VOIE_LIBRE (vert, rond, « VOIE LIBRE »).
## Charte : chaque état = couleur + forme + mot ; aucun feu clignotant (pas de vert
## clignotant ; tout clignotement d'affichage reste sous CLIGNOTEMENT_MAX_HZ).
##
## Coordonnée « le long » du sens : a = pk × sens (croissante dans le sens de marche).

signal aspect_change(id_signal: String, etat: int)

enum Etat { ARRET, AVERTISSEMENT, VOIE_LIBRE }

const MARGE_SIGNAL := 14.0 # m après le bout du quai (= PlanLigne.MARGE_SIGNAL)
const CANTON_MAX := 300.0
const CANTON_MIN := 150.0
const CLIGNOTEMENT_MAX_HZ := 3.0
const ASPECTS := {
	Etat.ARRET: {"nom": "arret", "couleur": "rouge", "forme": "carre", "mot": "ARRÊT"},
	Etat.AVERTISSEMENT: {"nom": "avertissement", "couleur": "jaune", "forme": "triangle", "mot": "AVERTISSEMENT"},
	Etat.VOIE_LIBRE: {"nom": "voie_libre", "couleur": "vert", "forme": "rond", "mot": "VOIE LIBRE"},
}

var ligne: LineData
## {id, sens, voie, entree (pk), sortie (pk), longueur, occupants: Array[String], ferme: bool, signal: int}
var cantons: Array[Dictionary] = []
## {id, pk, sens, voie, canton (indice), etat (Etat), station (id ou "")}
var signaux: Array[Dictionary] = []
var _ordre: Dictionary = {1: [], -1: []} # indices de cantons dans le sens de marche
## Signaux fermés que le PCC autorise le joueur à franchir (panne, marche à vue) : id → vrai.
var autorisations: Dictionary = {}


static func creer(p_ligne: LineData) -> Signalisation:
	var s := Signalisation.new()
	s.ligne = p_ligne
	for sens in [1, -1]:
		s._construire_sens(int(sens))
	s._calculer_aspects(false)
	return s


func _construire_sens(sens: int) -> void:
	var longueur := ligne.longueur()
	var bornes: Array = [] # [pk, station]
	for st in ligne.stations:
		var demi := float(st.get("longueur_quai_m", 76.0)) * 0.5
		var pk := float(st["pk"]) + float(sens) * (demi + MARGE_SIGNAL)
		if pk > 1.0 and pk < longueur - 1.0:
			bornes.append([pk, str(st.get("id", ""))])
	bornes.sort_custom(func(x, y): return float(x[0]) * sens < float(y[0]) * sens)
	var debut := 0.0 if sens > 0 else longueur
	var fin := longueur if sens > 0 else 0.0
	var coupures: Array = [[debut, ""]]
	for i in bornes.size():
		if i > 0:
			var a := float(bornes[i - 1][0])
			var b := float(bornes[i][0])
			var n := maxi(1, ceili(absf(b - a) / CANTON_MAX - 0.001))
			for k in range(1, n):
				coupures.append([lerpf(a, b, float(k) / n), ""])
		coupures.append(bornes[i])
	coupures.append([fin, ""])
	for i in coupures.size() - 1:
		var e := float(coupures[i][0])
		var so := float(coupures[i + 1][0])
		if absf(so - e) < 1.0:
			continue
		var idx := cantons.size()
		var c := {"id": "C%d_%d" % [1 if sens > 0 else 2, (_ordre[sens] as Array).size() + 1],
			"sens": sens, "voie": 1 if sens > 0 else 2, "entree": e, "sortie": so,
			"longueur": absf(so - e), "occupants": [], "ferme": false, "signal": -1}
		if i > 0:
			c["signal"] = signaux.size()
			signaux.append({"id": "S%d_%d" % [c["voie"], signaux.size() + 1], "pk": e, "sens": sens,
				"voie": c["voie"], "canton": idx, "etat": Etat.VOIE_LIBRE, "station": str(coupures[i][1])})
		cantons.append(c)
		(_ordre[sens] as Array).append(idx)


# ---------- Occupation et aspects ----------

## occupants : [{id, sens, pk_tete, longueur}] (joueur et rames du jeu). Recalcule les feux.
func occuper(occupants: Array) -> void:
	for c in cantons:
		(c["occupants"] as Array).clear()
	for o in occupants:
		var sens := int(o["sens"])
		var a_tete := float(o["pk_tete"]) * sens
		var a_queue := a_tete - float(o.get("longueur", 75.0))
		for i in _ordre[sens]:
			var c: Dictionary = cantons[i]
			var ae := float(c["entree"]) * sens
			var a_s := float(c["sortie"]) * sens
			if a_tete >= ae and a_queue < a_s:
				(c["occupants"] as Array).append(str(o["id"]))
	_calculer_aspects(true)


func _calculer_aspects(avec_signal: bool) -> void:
	for sens in [1, -1]:
		var ordre: Array = _ordre[sens]
		for k in ordre.size():
			var c: Dictionary = cantons[ordre[k]]
			if int(c["signal"]) < 0:
				continue
			var etat := Etat.VOIE_LIBRE
			if canton_ferme(ordre[k]):
				etat = Etat.ARRET
			elif k + 1 < ordre.size() and canton_ferme(ordre[k + 1]):
				etat = Etat.AVERTISSEMENT
			var sig: Dictionary = signaux[int(c["signal"])]
			if int(sig["etat"]) != etat:
				sig["etat"] = etat
				if avec_signal:
					aspect_change.emit(str(sig["id"]), etat)


## Vrai si le canton est occupé ou fermé par un scénario (panne, travaux).
func canton_ferme(indice: int) -> bool:
	var c: Dictionary = cantons[indice]
	return bool(c["ferme"]) or not (c["occupants"] as Array).is_empty()


## Ferme (ou rouvre) un canton : son signal d'entrée reste rouge (scénario, panne).
func fermer_canton(indice: int, oui: bool = true) -> void:
	cantons[indice]["ferme"] = oui
	_calculer_aspects(true)


# ---------- Requêtes ----------

## Indice du canton contenant pk sur la voie du sens donné (-1 hors ligne).
func canton_a(sens: int, pk: float) -> int:
	var a := pk * sens
	for i in _ordre[sens]:
		var c: Dictionary = cantons[i]
		if a >= float(c["entree"]) * sens and a < float(c["sortie"]) * sens:
			return i
	return -1


## Premier signal strictement devant la tête (copie + « distance » en m), ou {}.
func prochain_signal(sens: int, pk_tete: float) -> Dictionary:
	var a := pk_tete * sens
	var meilleur: Dictionary = {}
	for sig in signaux:
		if int(sig["sens"]) != sens:
			continue
		var d := float(sig["pk"]) * sens - a
		if d > 0.0 and (meilleur.is_empty() or d < float(meilleur["distance"])):
			meilleur = sig.duplicate()
			meilleur["distance"] = d
	return meilleur


## Premier signal fermé (ARRET) devant la tête dans `horizon` m (copie + distance), ou {}.
func signal_ferme_devant(sens: int, pk_tete: float, horizon: float) -> Dictionary:
	var a := pk_tete * sens
	var meilleur: Dictionary = {}
	for sig in signaux:
		if int(sig["sens"]) != sens or int(sig["etat"]) != Etat.ARRET:
			continue
		var d := float(sig["pk"]) * sens - a
		if d > 0.0 and d <= horizon and (meilleur.is_empty() or d < float(meilleur["distance"])):
			meilleur = sig.duplicate()
			meilleur["distance"] = d
	return meilleur


## Signaux franchis par une tête passée de pk_avant à pk_apres (dans le sens de marche).
func signaux_franchis(sens: int, pk_avant: float, pk_apres: float) -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	var a0 := pk_avant * sens
	var a1 := pk_apres * sens
	for sig in signaux:
		if int(sig["sens"]) == sens:
			var a := float(sig["pk"]) * sens
			if a > a0 and a <= a1:
				liste.append(sig)
	return liste


## Le PCC autorise le joueur à franchir ce signal fermé (une fois) : pas de faute.
func autoriser_franchissement(id_signal: String) -> void:
	autorisations[id_signal] = true


## Vrai (et l'autorisation est consommée) si le franchissement de ce signal était autorisé.
func consommer_autorisation(id_signal: String) -> bool:
	if autorisations.has(id_signal):
		autorisations.erase(id_signal)
		return true
	return false


func signal_par_id(id_signal: String) -> Dictionary:
	for sig in signaux:
		if sig["id"] == id_signal:
			return sig
	return {}


## Pour l'affichage (monde 3D, tableau de bord, télémétrie) :
## [{id, pk, sens, voie, etat ("arret"…), couleur, forme, mot, station}].
func liste_affichage() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for sig in signaux:
		var asp: Dictionary = ASPECTS[int(sig["etat"])]
		liste.append({"id": sig["id"], "pk": sig["pk"], "sens": sig["sens"], "voie": sig["voie"],
			"etat": asp["nom"], "couleur": asp["couleur"], "forme": asp["forme"], "mot": asp["mot"],
			"station": sig["station"]})
	return liste
