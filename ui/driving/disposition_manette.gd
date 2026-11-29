class_name DispositionManette
extends RefCounted
## Disposition de la manette traction / freinage (appelée par DispositionConduite, calcul
## « manette à droite » avant le miroir). Deux styles (réglage « manette_style ») :
## - "simulateur" (défaut, paysage) : plaque métallique verticale dans la partie basse
##   (fente centrée à 9 % de la largeur, de 38 % à 90 % de la hauteur), poignée en T ;
##   zone de toucher globale ≥ 64 pt de large qui déborde de la plaque ;
## - "grande" : barre pleine hauteur, colonne ≤ 14 % de la largeur.
## Chaque cran a une zone de maintien (hystérésis) ≥ 44 pt : le cran ne change que si le
## doigt dépasse nettement sa frontière.

const NB_CRANS := 10 # T4…T1, N, F1…F4 et Urgence (voir Manipulateur.CRANS)
const ESPACE_URGENCE := 6.0 # le cran Urgence est à part, sous Freinage 4
const LARGEUR_MAX := 0.14 # style « grande » : largeur maximale (part de l'écran, paysage)
const TOUCHER_SIMULATEUR := 64.0 # style « simulateur » : largeur minimale de la zone de toucher
const MARGE_ECRAN := 4.0
const HYSTERESIS := 0.35 # marge minimale au-delà de la frontière (part d'un cran)


static func calculer(d: Dictionary, W: float, H: float, k: float, style: String) -> void:
	var paysage: bool = d["paysage"]
	var p: Dictionary = d["polices"]
	var fc: int = p["cran"]
	var wlab := roundf(fc * 2.3) + 6.0
	var hl := roundf(fc * 1.3) + 4.0
	var simulateur := style != "grande" and paysage
	d["style_manette"] = "simulateur" if simulateur else "grande"
	var manip := Rect2()
	var course := Rect2() # course de la poignée (de T4 à Urgence)
	var poignee := Vector2()
	var x_lib := 0.0
	if simulateur:
		var plaque := Rect2(W * 0.88, H * 0.38, W * 0.05, H * 0.52)
		var w_poi := W * 0.095
		var x_poi := W * 0.86
		poignee = Vector2(w_poi, maxf(16.0, roundf(H * 0.05)))
		manip = Rect2(x_poi - 6.0, plaque.position.y - 8.0, w_poi + 12.0, plaque.size.y + 16.0)
		if manip.size.x < TOUCHER_SIMULATEUR:
			manip = manip.grow_individual((TOUCHER_SIMULATEUR - manip.size.x) * 0.5, 0, (TOUCHER_SIMULATEUR - manip.size.x) * 0.5, 0)
		manip.size.x = minf(manip.size.x, W - MARGE_ECRAN - manip.position.x)
		course = Rect2(plaque.get_center().x - 6.0, plaque.position.y + 8.0, 12.0, plaque.size.y - 16.0)
		x_lib = manip.position.x - 2.0 - wlab
		d["plaque"] = plaque
		d["barre"] = course
		d["dessins_manette"] = ["plaque", "poignee", "libelle"]
		d["colonne"] = manip.merge(Rect2(x_lib, manip.position.y, wlab, manip.size.y))
	else:
		var wbar := maxf(18.0, roundf(12.0 + 6.0 * k)) # barre fine : la vue reste dégagée
		var wpoi := wbar + 22.0 # poignée plus large que la barre, bien visible
		var colw := minf(floorf((LARGEUR_MAX if paysage else 0.2) * W), maxf(88.0, wpoi + wlab + 14.0))
		var hm := (H - 2.0 * MARGE_ECRAN) if paysage else 40.0 * NB_CRANS + ESPACE_URGENCE
		manip = Rect2(W - MARGE_ECRAN - colw, H - MARGE_ECRAN - hm, colw, hm)
		var x_poi := manip.end.x - 4.0 - wpoi
		course = Rect2(x_poi + 11.0, manip.position.y, wbar, hm)
		poignee = Vector2(wpoi, minf((hm - ESPACE_URGENCE) / NB_CRANS - 4.0, roundf(18.0 + 8.0 * k)))
		x_lib = x_poi - 4.0 - wlab
		d["plaque"] = Rect2()
		d["barre"] = course
		d["dessins_manette"] = ["barre", "poignee", "libelle"]
		d["colonne"] = manip
	_crans(d, course, H)
	var bandes: Array[Rect2] = d["crans"]
	var y_n := bandes[Manipulateur.NEUTRE].get_center().y
	d["manip"] = manip
	d["poignee"] = Rect2(course.get_center().x - poignee.x * 0.5, y_n - poignee.y * 0.5, poignee.x, poignee.y)
	d["libelle"] = Rect2(x_lib, y_n - hl * 0.5, wlab, hl)
	_simple(d, manip, fc)


## Une bande par cran le long de la course, zones de maintien (hystérésis) et seuil d'urgence.
static func _crans(d: Dictionary, course: Rect2, H: float) -> void:
	var pas := (course.size.y - ESPACE_URGENCE) / NB_CRANS
	var marge := maxf(HYSTERESIS * pas, (44.0 - pas) * 0.5 + 0.5)
	var bandes: Array[Rect2] = []
	var captures: Array[Rect2] = []
	var x := course.position.x
	for i in NB_CRANS:
		var y := course.position.y + pas * i + (ESPACE_URGENCE if i == NB_CRANS - 1 else 0.0)
		var bande := Rect2(x, y, course.size.x, pas)
		bandes.append(bande)
		# Aux deux bouts, la zone va jusqu'au bord de l'écran (le doigt peut déborder).
		var haut := 0.0 if i == 0 else bande.position.y - marge
		var bas := H if i == NB_CRANS - 1 else bande.end.y + marge
		captures.append(Rect2(x, haut, course.size.x, bas - haut))
	d["crans"] = bandes
	d["captures"] = captures
	d["pas_cran"] = pas
	# Urgence protégée : il faut descendre au moins jusqu'au milieu de son cran.
	d["seuil_urgence"] = bandes[NB_CRANS - 1].get_center().y


## Mode simple : Avancer (haut) et Freiner (bas) à la place de la manette.
static func _simple(d: Dictionary, manip: Rect2, fc: int) -> void:
	var g := 8.0
	var hz := (manip.size.y - g) * 0.5
	var t_av := Rect2(manip.position, Vector2(manip.size.x, hz))
	var t_fr := Rect2(manip.position + Vector2(0, hz + g), Vector2(manip.size.x, hz))
	var wd := minf(manip.size.x - 8.0, maxf(52.0, roundf(4.1 * fc)))
	var hd := minf(hz - 8.0, roundf(wd * 1.1))
	d["avancer"] = t_av
	d["freiner"] = t_fr
	d["avancer_dessin"] = Rect2(t_av.get_center() - Vector2(wd, hd) * 0.5, Vector2(wd, hd))
	d["freiner_dessin"] = Rect2(t_fr.get_center() - Vector2(wd, hd) * 0.5, Vector2(wd, hd))
