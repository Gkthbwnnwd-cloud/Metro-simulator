class_name DispositionConduite
extends RefCounted
## Disposition de l'écran de conduite, calculable sans affichage (testée par
## tests/unit/test_charte_conduite.gd). Toutes les mesures sont en points (1 unité = 1 pt).
## Paysage : bandeau fin en haut, manipulateur compact sur le côté, rangée fine en bas ;
## le centre de l'écran reste libre. Gaucher : tout est en miroir.
## Chaque commande a une zone de toucher ≥ 44 × 44 pt, même si son dessin est plus petit.

const TOUCHER_MIN := 44.0
const ESPACE := 8.0 # espace minimal entre deux zones de toucher
const MARGE := 4.0
const NB_CRANS := 8 # 7 crans du manipulateur + Urgence
## Mots écrits sous les icônes de la rangée du bas, et étiquettes complètes.
const BOUTONS: Array[Dictionary] = [
	{"id": "portes", "mot": "Portes", "em": 3.05},
	{"id": "urgence", "mot": "Urgence", "em": 3.86},
	{"id": "aide", "mot": "Aide", "em": 2.17},
	{"id": "repeter", "mot": "Répéter", "em": 3.70},
	{"id": "vue", "mot": "Vue dégagée", "em": 6.15},
	{"id": "menu", "mot": "Menu", "em": 2.55},
]
## Copie de Reglages.ECHELLES_INTERFACE (le calcul ne dépend d'aucun autoload).
const ECHELLES := {"tres_petite": 0.8, "petite": 1.0, "moyenne": 1.25, "grande": 1.5}
## Rectangle central toujours libre (fractions de la largeur et de la hauteur).
const CENTRE := Rect2(0.25, 0.15, 0.5, 0.65)


static func echelle(reglages: Dictionary) -> float:
	if reglages.has("echelle"):
		return float(reglages["echelle"])
	return float(ECHELLES.get(str(reglages.get("taille_interface", "petite")), 1.0))


static func rect_central(taille: Vector2) -> Rect2:
	return Rect2(taille * CENTRE.position, taille * CENTRE.size)


## Tailles de police (pt) pour une échelle donnée ; jamais moins de 12 pt (20 pour la vitesse).
static func polices(k: float, hb: float) -> Dictionary:
	return {
		"vitesse": maxi(20, roundi(hb * 0.8)),
		"petite": maxi(12, roundi(hb * 0.42)),
		"station": maxi(12, roundi(hb * 0.5)),
		"station_grand": maxi(14, roundi(hb * 0.78)),
		"cran": maxi(12, roundi(6.0 + 7.0 * k)),
		"mot": maxi(12, roundi(6.0 + 6.0 * k)),
		"sous_titre": maxi(12, roundi(6.0 + 6.0 * k)),
		"mot_grand": maxi(14, roundi(hb * 0.78)),
		"loupe": roundi(84.0 * k),
	}


## Calcule tous les rectangles (coordonnées de l'écran).
## reglages : "echelle" (ou "taille_interface"), "main", "mode_commande", "sous_titres".
static func calculer(taille: Vector2, reglages: Dictionary) -> Dictionary:
	var k := echelle(reglages)
	var gaucher := str(reglages.get("main", "droite")) == "gauche"
	var simple := str(reglages.get("mode_commande", "complet")) == "simple"
	var sous := bool(reglages.get("sous_titres", false))
	var paysage := taille.x >= taille.y
	var W := taille.x
	var H := taille.y
	var m := MARGE
	var g := ESPACE
	var hb := minf(roundf(16.0 + 12.0 * k), floorf(0.10 * H)) if paysage else roundf(16.0 + 12.0 * k)
	var p := polices(k, hb)
	var d := {"paysage": paysage, "echelle": k, "gaucher": gaucher, "simple": simple, "polices": p, "hb": hb}
	# --- Manipulateur (colonne sur le côté droit, dessin compact) ---
	var fc: int = p["cran"]
	var wp := maxf(52.0, roundf(4.1 * fc))
	var colw := minf(floorf((0.12 if paysage else 0.2) * W), maxf(56.0, wp + 12.0))
	var pas := (H - 2.0 * m) / NB_CRANS if paysage else maxf(TOUCHER_MIN + 2.0, minf(52.0, (H * 0.5) / NB_CRANS))
	var manip := Rect2(W - m - colw, H - m - pas * NB_CRANS, colw, pas * NB_CRANS)
	var hp := minf(pas - 12.0, roundf(fc * 1.3))
	var crans: Array[Rect2] = []
	for i in NB_CRANS:
		var cy := manip.position.y + pas * (i + 0.5)
		crans.append(Rect2(manip.get_center().x - wp * 0.5, cy - hp * 0.5, wp, hp))
	d["manip"] = manip
	d["crans"] = crans
	# Mode simple : Avancer (haut) et Freiner (bas) à la place du manipulateur.
	var hz := (manip.size.y - g) * 0.5
	var t_av := Rect2(manip.position, Vector2(colw, hz))
	var t_fr := Rect2(manip.position + Vector2(0, hz + g), Vector2(colw, hz))
	var hd := minf(hz - 8.0, roundf(wp * 1.1))
	d["avancer"] = t_av
	d["freiner"] = t_fr
	d["avancer_dessin"] = Rect2(t_av.get_center() - Vector2(wp, hd) * 0.5, Vector2(wp, hd))
	d["freiner_dessin"] = Rect2(t_fr.get_center() - Vector2(wp, hd) * 0.5, Vector2(wp, hd))
	# --- Bandeau du haut ---
	var xr := manip.position.x - g # bord droit de la zone libre pour la rangée du bas
	var xb := xr if paysage else W - m # bord droit du bandeau (en portrait, le manipulateur est en bas)
	var fv: int = p["vitesse"]
	var fpt: int = p["petite"]
	var fst: int = p["station"]
	var wl := roundf(fv * 1.2 + fpt * 2.6 + hb + 10.0)
	var pause_t := Rect2(xb - TOUCHER_MIN, 0, TOUCHER_MIN, maxf(TOUCHER_MIN, hb))
	d["pause"] = pause_t
	d["pause_dessin"] = Rect2(xb - hb, 0, hb, hb)
	d["bandeau_vitesse"] = Rect2(m, 0, wl, hb)
	var station := Rect2()
	var hband := hb
	if paysage:
		var demi := minf(W * 0.5 - (m + wl + g), pause_t.position.x - g - W * 0.5)
		demi = minf(demi, minf(0.35 * W, fst * 23.0 + 12.0) * 0.5)
		station = Rect2(W * 0.5 - demi, 0, 2.0 * demi, hb)
	else:
		# Portrait : la station passe sur une deuxième ligne, sur toute la largeur.
		station = Rect2(m, hb + 2.0, W - 2.0 * m, hb)
		hband = 2.0 * hb + 2.0
	d["bandeau_station"] = station
	var fin_bandeau := pause_t.position.x - g
	d["bandeau"] = Rect2(m, 0, fin_bandeau - m, maxf(TOUCHER_MIN, hband))
	# Ligne fine des sous-titres, sous le bandeau, hors du rectangle central.
	var y_st := hband + 2.0
	var h_st := float(p["sous_titre"]) + 6.0
	if paysage:
		h_st = minf(h_st, floorf(H * CENTRE.position.y) - y_st - 1.0)
	var l_st := minf(0.6 * W, xr - m)
	d["sous_titres"] = Rect2(W * 0.5 - l_st * 0.5, y_st, l_st, h_st) if sous else Rect2()
	# --- Rangée du bas (6 petits boutons) ---
	var fw: int = p["mot"]
	var ih := maxf(12.0, roundf(4.0 + 10.0 * k))
	var ht := ih + roundf(fw * 1.15) + 4.0
	var wt := maxf(52.0, roundf(fw * 4.2))
	var th := maxf(TOUCHER_MIN, ht)
	var par_ligne := BOUTONS.size() if paysage else 3
	var nb_lignes := ceili(float(BOUTONS.size()) / par_ligne)
	var sw := (xr - m + g) / par_ligne
	var boutons: Array[Rect2] = []
	var dessins_b: Array[Rect2] = []
	for i in BOUTONS.size():
		var ligne := floori(float(i) / par_ligne)
		var col := i % par_ligne
		var y := H - m - th - (nb_lignes - 1 - ligne) * (th + g)
		var t := Rect2(m + col * sw, y, sw - g, th)
		var em: float = BOUTONS[i]["em"]
		var w_i := minf(t.size.x, maxf(wt, ceilf(fw * em + 6.0)))
		boutons.append(t)
		dessins_b.append(Rect2(t.get_center().x - w_i * 0.5, t.end.y - ht, w_i, ht))
	d["boutons"] = boutons
	d["boutons_dessin"] = dessins_b
	d["icone"] = ih
	# --- Panneau Menu (temporaire, avec bouton Fermer) : colonne au-dessus du bouton Menu ---
	var x_menu := maxf(W * (CENTRE.position.x + CENTRE.size.x) + 4.0, xr - 120.0) if paysage else m
	var w_menu := maxf(TOUCHER_MIN * 2.0, xr - x_menu) if paysage else minf(160.0, xr - m)
	var h_menu := maxf(52.0, ih + roundf(fw * 1.15) + 16.0)
	var menu: Array[Rect2] = []
	var y_menu := boutons[0].position.y - g
	for i in 3:
		menu.append(Rect2(x_menu, y_menu - (3 - i) * (h_menu + g), w_menu, h_menu))
	d["menu"] = menu
	# Loupe : vitesse, limite et distance en très gros (3 s, seule exception au centre libre).
	d["loupe"] = Rect2(W * 0.1, H * 0.12, W * 0.8, H * 0.76)
	if gaucher:
		_miroir(d, W)
	d["dessins"] = _dessins(d, simple, sous)
	d["touchers"] = _touchers(d, simple)
	return d


## Rectangles dessinés en permanence (ce qui cache la vue de cabine).
static func _dessins(d: Dictionary, simple: bool, sous: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	for cle in ["bandeau_vitesse", "bandeau_station", "pause_dessin"]:
		var rc: Rect2 = d[cle]
		r.append(rc)
	if simple:
		var av: Rect2 = d["avancer_dessin"]
		var fr: Rect2 = d["freiner_dessin"]
		r.append(av)
		r.append(fr)
	else:
		var crans: Array[Rect2] = d["crans"]
		r.append_array(crans)
	var b: Array[Rect2] = d["boutons_dessin"]
	r.append_array(b)
	if sous:
		var st: Rect2 = d["sous_titres"]
		r.append(st)
	return r


## Zones de toucher des commandes (le manipulateur compte comme une seule zone).
static func _touchers(d: Dictionary, simple: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	var cles: Array = ["pause", "avancer", "freiner"] if simple else ["pause", "manip"]
	for cle in cles:
		var rc: Rect2 = d[cle]
		r.append(rc)
	var b: Array[Rect2] = d["boutons"]
	r.append_array(b)
	return r


## Gaucher : symétrie gauche-droite de tous les rectangles.
static func _miroir(d: Dictionary, W: float) -> void:
	for cle in d.keys():
		var v: Variant = d[cle]
		if v is Rect2:
			var rv: Rect2 = v
			d[cle] = _sym(rv, W)
		elif v is Array:
			var a: Array = v
			for i in a.size():
				if a[i] is Rect2:
					var ra: Rect2 = a[i]
					a[i] = _sym(ra, W)


static func _sym(r: Rect2, W: float) -> Rect2:
	if r.size == Vector2.ZERO:
		return r
	return Rect2(W - r.position.x - r.size.x, r.position.y, r.size.x, r.size.y)


## Part de l'écran laissée libre (0 à 1). Les dessins ne se recouvrent pas : la somme suffit.
static func part_libre(d: Dictionary, taille: Vector2) -> float:
	var surface := 0.0
	var dessins: Array[Rect2] = d["dessins"]
	for r in dessins:
		surface += r.get_area()
	return 1.0 - surface / (taille.x * taille.y)
