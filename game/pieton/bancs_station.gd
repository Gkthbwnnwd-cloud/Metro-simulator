class_name BancsStation
extends RefCounted
## Places assises des quais pour le piéton (mêmes positions que les sièges dessinés par
## world/station/mobilier_station.gd : un groupe tous les 15 m, à 3,75 m du milieu du quai,
## contre le piédroit des quais latéraux, dos à dos au milieu d'un quai central ; aucun
## siège devant un accès). Sans nœud : testable.

const ESPACE := MobilierStation.ESPACE_SIEGES
const DISTANCE_ASSEOIR := 1.4 # m : assez près pour s'asseoir
const HAUTEUR_YEUX_ASSIS := 1.2


## Groupes de sièges de la station sous pk : [{"pk", "x", "face"}] ; face = côté x (+1 / -1)
## vers lequel on regarde une fois assis (la voie).
static func sieges(geo: GeometriePieton, pk: float) -> Array:
	var z := geo.plan.zone_a(pk)
	var liste: Array = []
	if z.is_empty():
		return liste
	var central: bool = bool(z["central"])
	var pk0 := float(z["pk"])
	var demi := float(z["demi_quai"]) - 9.0
	var st := StyleStation.de_zone(geo.ligne.id, z)
	var historique: bool = bool(st.get("historique", true))
	var a := SectionStation.demi_largeur(z, geo.ligne.entraxe)
	var k := ceili(-demi / ESPACE)
	while float(k) * ESPACE <= demi:
		var p := pk0 + 3.75 + float(k) * ESPACE
		k += 1
		if not historique and AccesStation.pres_d_un_acces(z, st, p, 3.0):
			continue
		for s in [-1.0, 1.0]:
			var sg: float = s
			var x := sg * (0.45 if central else a - 0.4)
			# On s'assoit un peu devant le siège, tourné vers la voie.
			var face := sg if central else -sg
			liste.append({"pk": p, "x": x + face * 0.35, "face": int(face)})
	return liste


## Siège le plus proche du piéton : {"pk", "x", "face", "distance"} ou {}.
static func plus_proche(c: ControleurPieton) -> Dictionary:
	var meilleur := {}
	for e in sieges(c.geo, c.pk):
		var d: Dictionary = e
		var dist := Vector2(float(d["pk"]) - c.pk, float(d["x"]) - c.x).length()
		if meilleur.is_empty() or dist < float(meilleur["distance"]):
			meilleur = d.duplicate()
			meilleur["distance"] = dist
	return meilleur
