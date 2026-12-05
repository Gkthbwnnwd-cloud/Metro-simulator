class_name ReglesPieton
extends RefCounted
## Règles pour sortir de la cabine et phrases de guidage (docs/contrats/pieton.md).

const RECUL_SORTIE := 2.0 # m vers l'arrière de la rame quand on pose le pied dehors
const DISTANCE_PORTE := 1.6 # m : assez près de la porte de cabine pour entrer
const DISTANCE_PROPOSITION := 3.0 # m : « Entrer en cabine » proposé


## "" si le conducteur peut sortir ; sinon ce qu'il manque, en une phrase simple.
static func raison_refus(s: SessionConduite) -> String:
	if s == null:
		return "Aucun trajet en cours."
	if s.bloquee():
		return "Attendez : le jeu est en pause ou une explication est affichée."
	if not s.dyn.est_arrete():
		return "Pour sortir de la cabine, arrêtez d'abord complètement le train."
	if not s.manip.est_neutre():
		return "Pour sortir, mettez d'abord le manipulateur au neutre."
	if not s.dyn.frein_maintien:
		return "Pour sortir, attendez que le frein de maintien soit serré, manipulateur au neutre."
	if s.portes.en_mouvement():
		return "Pour sortir, attendez la fin du mouvement des portes."
	if not s.portes.fermees():
		return "Pour sortir, fermez d'abord les portes voyageurs : on ne quitte pas la cabine portes ouvertes."
	return ""


## Côté x (+1 / -1) des portes ouvertes de la rame, 0 si elles ne sont pas ouvertes.
static func cote_ouvert(s: SessionConduite) -> int:
	if not s.portes.ouvertes():
		return 0
	return EmpriseRame.cote_x(s.portes.cote, s.trajet.sens)


## Où poser le pied en sortant : {"pk", "x", "voie" (bool)} ou {} (refus : pas de quai et
## courant non coupé). Le côté quai est préféré ; regard vers l'arrière de la rame.
static func point_sortie(geo: GeometriePieton, courant_coupe: bool) -> Dictionary:
	var r := geo.rame
	for c in [r.cote_ouvert if r.cote_ouvert != 0 else 1, -1 if r.cote_ouvert == 0 else -r.cote_ouvert]:
		var porte := r.porte_cabine(true, int(c))
		var pk := porte.x - float(r.sens) * RECUL_SORTIE
		var x := r.x_voie(r.sens, pk) + float(c) * (EmpriseRame.DEMI_CAISSE + 0.45)
		if str(geo.sol(pk, x)["type"]) != "voie":
			return {"pk": pk, "x": x, "voie": false}
	if courant_coupe:
		var cote := r.sens # côté extérieur (opposé à l'autre voie)
		var pk2 := r.porte_cabine(true, cote).x - float(r.sens) * RECUL_SORTIE
		return {"pk": pk2, "x": r.x_voie(r.sens, pk2) + float(cote) * (EmpriseRame.DEMI_CAISSE + 0.45), "voie": true}
	return {}


## Porte de cabine la plus proche du piéton : {"avant", "pk", "x", "distance"}.
static func porte_proche(c: ControleurPieton) -> Dictionary:
	var r := c.geo.rame
	var meilleure := {}
	for avant in [true, false]:
		var cibles: Array[Vector2] = []
		if c.dans_rame:
			cibles.append(r.porte_cabine_interieure(avant))
		else:
			cibles.append(r.porte_cabine(avant, 1))
			cibles.append(r.porte_cabine(avant, -1))
		for p in cibles:
			var d: float = c.relatif(p.x, p.y)["distance"]
			if meilleure.is_empty() or d < float(meilleure["distance"]):
				meilleure = {"avant": avant, "pk": p.x, "x": p.y, "distance": d}
	return meilleure


## « La cabine est à 3 mètres derrière vous, à gauche. »
static func phrase_cabine(c: ControleurPieton) -> String:
	var r := c.geo.rame
	var p := r.porte_cabine_interieure(true) if c.dans_rame else r.porte_cabine(true, _cote_pieton(c))
	var rel := c.relatif(p.x, p.y)
	var d := maxi(1, roundi(float(rel["distance"])))
	return "La cabine est à %d %s %s." % [d, "mètre" if d == 1 else "mètres", direction(float(rel["angle"]))]


## Côté x de la rame où se trouve le piéton.
static func _cote_pieton(c: ControleurPieton) -> int:
	return 1 if c.geo.rame.ecart_rame(c.pk, c.x) >= 0.0 else -1


## Angle (rad, 0 devant, > 0 à droite) → mots.
static func direction(angle: float) -> String:
	var a := rad_to_deg(angle)
	if absf(a) <= 25.0:
		return "devant vous"
	if absf(a) >= 155.0:
		return "derrière vous"
	var cote := "à droite" if a > 0.0 else "à gauche"
	if absf(a) < 65.0:
		return "devant vous, " + cote
	if absf(a) > 115.0:
		return "derrière vous, " + cote
	return cote


## « Vous êtes sur le quai de Bercy. » / « dans la voiture 3 » / « sur la voie ».
static func phrase_lieu(c: ControleurPieton) -> String:
	var z := c.geo.plan.zone_a(c.pk)
	var nom := str((z.get("station", {}) as Dictionary).get("nom", "")) if not z.is_empty() else ""
	match c.lieu:
		"rame":
			return "Vous êtes dans la voiture %d." % c.geo.rame.voiture(c.pk)
		"voie":
			return "Vous êtes sur la voie."
		"escalier":
			return "Vous êtes dans l'escalier."
	return "Vous êtes sur le quai" + (" de " + nom if nom != "" else "") + "."


## Bouton Aide à pied : où l'on est, où est la cabine, ce qu'il faut éviter.
static func phrase_aide(c: ControleurPieton, courant_coupe: bool) -> String:
	var t := phrase_lieu(c) + " " + phrase_cabine(c)
	if c.lieu == "voie":
		t += " Vous êtes sur la voie : remontez sur le quai en poussant vers lui."
	elif not courant_coupe:
		t += " Ne descendez pas sur la voie : le courant n'est pas coupé."
	return t + " Touchez Retour cabine pour revenir au poste de conduite."
