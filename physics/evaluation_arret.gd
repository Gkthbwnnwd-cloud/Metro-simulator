class_name EvaluationArret
extends RefCounted
## Note la précision d'un arrêt en station par rapport au repère d'arrêt.
## Écart positif : le train a dépassé le repère ; négatif : il est avant.

const TOLERANCE_INDULGENTE := 5.0
const TOLERANCE_STRICTE := 2.5


static func tolerance(notation: String) -> float:
	return TOLERANCE_STRICTE if notation == "stricte" else TOLERANCE_INDULGENTE


## Renvoie {"note": 0..100, "mention": String, "ouverture_possible": bool}.
static func evaluer(ecart_m: float, notation: String) -> Dictionary:
	var e := absf(ecart_m)
	var tol := tolerance(notation)
	var mention := "Hors repère"
	if e <= 0.5:
		mention = "Arrêt parfait"
	elif e <= 1.5:
		mention = "Très bon arrêt"
	elif e <= 3.0:
		mention = "Bon arrêt"
	elif e <= tol:
		mention = "Arrêt acceptable"
	var note := int(round(clampf(100.0 - maxf(e - 0.5, 0.0) * 15.0, 0.0, 100.0)))
	return {"note": note, "mention": mention, "ouverture_possible": e <= tol}


## Phrase simple pour la voix, ex. « Arrêt parfait, 30 centimètres après le repère. »
static func phrase(ecart_m: float, mention: String) -> String:
	var e := absf(ecart_m)
	if e < 0.1:
		return mention + ", pile sur le repère."
	var ou := "après" if ecart_m > 0.0 else "avant"
	return "%s, %s %s le repère." % [mention, distance_parlee(e), ou]


## « 30 centimètres », « 1 mètre », « 2,5 mètres ».
static func distance_parlee(e: float) -> String:
	if e < 0.95:
		return "%d centimètres" % int(round(e * 100.0))
	var arrondi := snappedf(e, 0.5)
	var texte := str(arrondi).replace(".", ",").trim_suffix(",0")
	return texte + (" mètre" if arrondi < 1.5 else " mètres")
