class_name DispositionConduite
extends RefCounted
## Disposition de l'écran de conduite, calculable sans affichage (testée par
## tests/unit/test_charte_conduite.gd). Toutes les mesures sont en points (1 unité = 1 pt).
## Paysage : manette À GAUCHE par défaut (réglage main = gauche : à droite, tout en miroir),
## style « simulateur » (plaque dans la partie basse) ou « grande » (pleine hauteur), voir
## DispositionManette ; bandeau fin en haut ; rangée fine de boutons en bas, avec le petit
## tableau de bord (voyants, horloge, retard) près de la manette, sans la chevaucher.
## Le centre de l'écran reste libre. Chaque commande a une zone de toucher ≥ 44 × 44 pt.
## Le calcul est fait « manette à droite », puis retourné en miroir quand elle va à gauche.

const TOUCHER_MIN := 44.0
const ESPACE := 8.0 # espace minimal entre deux zones de toucher
const MARGE := 4.0
const NB_CRANS := DispositionManette.NB_CRANS
const ESPACE_URGENCE := DispositionManette.ESPACE_URGENCE
## Rangée du bas (ordre de « manette à droite » : le premier est au bord opposé à la manette).
## Manette à gauche : Portes tout à droite, puis Radio (appel du PCC, ou « Bien reçu »).
const BOUTONS: Array[Dictionary] = [
	{"id": "portes", "mot": "Portes", "em": 3.05},
	{"id": "bien_recu", "mot": "Radio", "em": 3.3}, # « Bien reçu » : dessiné plus large, le temps de la réponse
	{"id": "urgence", "mot": "Urgence", "em": 3.86},
	{"id": "aide", "mot": "Aide", "em": 2.17},
	{"id": "repeter", "mot": "Répéter", "em": 3.70},
	{"id": "camera", "mot": "Caméra", "em": 3.6},
	{"id": "menu", "mot": "Menu", "em": 2.55},
]
const NB_MENU := 5 # Phares, Klaxon, Vue dégagée, Loupe, Fermer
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


## Calcule tous les rectangles (coordonnées de l'écran). reglages : "echelle" (ou
## "taille_interface"), "main", "mode_commande", "sous_titres", "bien_recu" (bouton affiché), "manette_style".
static func calculer(taille: Vector2, reglages: Dictionary) -> Dictionary:
	var k := echelle(reglages)
	var gaucher := str(reglages.get("main", "droite")) == "gauche"
	var simple := str(reglages.get("mode_commande", "complet")) == "simple"
	var paysage := taille.x >= taille.y
	var W := taille.x
	var H := taille.y
	var m := MARGE
	var g := ESPACE
	var hb := minf(roundf(16.0 + 12.0 * k), floorf(0.10 * H)) if paysage else roundf(16.0 + 12.0 * k)
	var p := polices(k, hb)
	var d := {"paysage": paysage, "echelle": k, "gaucher": gaucher, "manette_a_gauche": not gaucher,
		"simple": simple, "polices": p, "hb": hb}
	DispositionManette.calculer(d, W, H, k, str(reglages.get("manette_style", "simulateur")))
	var colonne: Rect2 = d["colonne"] # manette et son libellé
	# --- Bandeau du haut : Pause au bord opposé, vitesse contre la manette ---
	var xr := colonne.position.x - g # bord de la zone libre, côté manette
	# La manette « simulateur » commence sous le bandeau : la vitesse va alors au bord.
	var xb := xr if paysage and colonne.position.y < TOUCHER_MIN + g else W - m
	var fv: int = p["vitesse"]
	var fpt: int = p["petite"]
	var fst: int = p["station"]
	var wl := roundf(hb * 1.6 + fv * 1.2 + fpt * 2.6 + hb + 14.0) # tachymètre, chiffres, limite
	var pause_t := Rect2(m, 0, TOUCHER_MIN, maxf(TOUCHER_MIN, hb))
	d["pause"] = pause_t
	d["pause_dessin"] = Rect2(m, 0, hb, hb)
	d["bandeau_vitesse"] = Rect2(xb - wl, 0, wl, hb)
	var station := Rect2()
	var hband := hb
	if paysage:
		var demi := minf(W * 0.5 - (pause_t.end.x + g), xb - wl - g - W * 0.5)
		demi = minf(demi, minf(0.28 * W, fst * 23.0 + 12.0) * 0.5)
		station = Rect2(W * 0.5 - demi, 0, 2.0 * demi, hb)
	else:
		# Portrait : la station passe sur une deuxième ligne, sur toute la largeur.
		station = Rect2(m, hb + 2.0, W - 2.0 * m, hb)
		hband = 2.0 * hb + 2.0
	d["bandeau_station"] = station
	d["bandeau"] = Rect2(pause_t.end.x + g, 0, xb - pause_t.end.x - g, maxf(TOUCHER_MIN, hband))
	# Ligne fine des sous-titres, sous le bandeau, hors du rectangle central.
	var y_st := hband + 2.0
	var h_st := float(p["sous_titre"]) + 6.0
	if paysage:
		h_st = minf(h_st, floorf(H * CENTRE.position.y) - y_st - 1.0)
	var l_st := minf(0.6 * W, xr - m)
	var sous := bool(reglages.get("sous_titres", false))
	d["sous_titres"] = Rect2(W * 0.5 - l_st * 0.5, y_st, l_st, h_st) if sous else Rect2()
	_rangee(d, H, xr, maxf(TOUCHER_MIN, hband))
	# Loupe : vitesse, limite et distance en très gros (3 s, seule exception au centre libre).
	d["loupe"] = Rect2(W * 0.1, H * 0.12, W * 0.8, H * 0.76)
	if not gaucher:
		_miroir(d, W)
	d["dessins"] = _dessins(d, simple, sous, bool(reglages.get("bien_recu", false)))
	d["touchers"] = _touchers(d, simple)
	return d


## Rangée du bas, petit tableau de bord contre la manette, panneau Menu au-dessus de Menu.
static func _rangee(d: Dictionary, H: float, xr: float, h_bandeau: float) -> void:
	var paysage: bool = d["paysage"]
	var p: Dictionary = d["polices"]
	var k: float = d["echelle"]
	var m := MARGE
	var g := ESPACE
	var fw: int = p["mot"]
	var ih := maxf(12.0, roundf(4.0 + 10.0 * k))
	var ht := ih + roundf(fw * 1.15) + 4.0
	var wt := maxf(48.0, roundf(fw * 4.0))
	var th := maxf(TOUCHER_MIN, ht)
	var par_ligne := BOUTONS.size() if paysage else 4
	var nb_lignes := ceili(float(BOUTONS.size()) / par_ligne)
	# Tableau de bord : 5 voyants sur une ligne, horloge et retard dessous.
	var sv := maxf(16.0, fw + 4.0)
	var hc := minf(th, sv + roundf(fw * 1.2) + 6.0)
	var wc := maxf(5.0 * (sv + 3.0) + 3.0, roundf(fw * 6.5))
	var y_haut_rangee := H - m - th - (nb_lignes - 1) * (th + g)
	var cadran := Rect2(xr - wc, H - m - hc, wc, hc)
	var x_fin := cadran.position.x - g
	if not paysage:
		cadran.position.y = y_haut_rangee - g - hc
		x_fin = xr
	d["tableau"] = cadran
	var sw := (x_fin - m + g) / par_ligne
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
	# Panneau Menu (temporaire, avec Fermer) : colonne au-dessus du bouton Menu.
	var bm: Rect2 = boutons[BOUTONS.size() - 1]
	var w_menu := maxf(110.0, bm.size.x)
	var x_menu := clampf(bm.get_center().x - w_menu * 0.5, m, xr - w_menu)
	var y_bas := (y_haut_rangee if paysage else cadran.position.y) - g
	var y_haut := h_bandeau + g
	var h_menu := minf(maxf(52.0, ih + roundf(fw * 1.15) + 16.0), (y_bas - y_haut) / NB_MENU - g)
	var menu: Array[Rect2] = []
	for i in NB_MENU:
		menu.append(Rect2(x_menu, y_bas - (NB_MENU - i) * (h_menu + g), w_menu, h_menu))
	d["menu"] = menu


## Rectangles dessinés en permanence (ce qui cache la vue de cabine).
static func _dessins(d: Dictionary, simple: bool, sous: bool, _bien_recu: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	var cles: Array = ["bandeau_vitesse", "bandeau_station", "pause_dessin", "tableau"]
	cles.append_array(["avancer_dessin", "freiner_dessin"] if simple else d["dessins_manette"])
	if sous:
		cles.append("sous_titres")
	for cle in cles:
		var rc: Rect2 = d[cle]
		r.append(rc)
	var b: Array[Rect2] = d["boutons_dessin"]
	for i in b.size():
		r.append(b[i]) # Radio toujours visible (« bien_recu » ne change que son mot)
	return r


## Zones de toucher des commandes (la manette compte comme une seule zone glissée).
static func _touchers(d: Dictionary, simple: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	var cles: Array = ["pause", "avancer", "freiner"] if simple else ["pause", "manip"]
	for cle in cles:
		var rc: Rect2 = d[cle]
		r.append(rc)
	var b: Array[Rect2] = d["boutons"]
	r.append_array(b)
	return r


## Manette à gauche : symétrie gauche-droite de tous les rectangles.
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


## Part de l'écran laissée libre (0 à 1). Seule la poignée recouvre un autre dessin (la
## barre) : on retire les recouvrements deux à deux.
static func part_libre(d: Dictionary, taille: Vector2) -> float:
	var surface := 0.0
	var dessins: Array[Rect2] = d["dessins"]
	for i in dessins.size():
		surface += dessins[i].get_area()
		for j in range(i + 1, dessins.size()):
			surface -= dessins[i].intersection(dessins[j]).get_area()
	return 1.0 - surface / (taille.x * taille.y)
