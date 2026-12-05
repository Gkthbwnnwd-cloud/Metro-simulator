class_name DispositionConduite
extends RefCounted
## Disposition de l'écran de conduite, calculable sans affichage (testée par
## tests/unit/test_charte_conduite.gd). Toutes les mesures sont en points (1 unité = 1 pt).
## Disposition définitive (décision du joueur du 04/12/2026, paysage iPhone 13) :
## - manette TOUJOURS À GAUCHE (le réglage « main » n'agit plus sur la conduite), style
##   « simulateur » (plaque dans la partie basse) ou « grande » (pleine hauteur), voir
##   DispositionManette ;
## - bouton BLEU « Radio » (rectangle) à côté de la manette, en bas ;
## - rond ROUGE « Urgence » au-dessus de la manette (bien séparé du carré rouge, de l'autre
##   côté de l'écran) ;
## - colonne de droite, de bas en haut : VERT « Portes », JAUNE « Aiguille », CARRÉ ROUGE
##   « Sortir » ; au-dessus, la place des boutons contextuels du terminus ;
## - bandeau fin en haut (vitesse à gauche, station au centre, Pause à droite) ;
## - rangée fine en bas, entre la Radio et la colonne : tableau de bord (voyants, heure,
##   retard) puis Aide, Répéter, Caméra, Menu.
## Le centre de l'écran reste libre. Chaque commande a une zone de toucher ≥ 44 × 44 pt.

const TOUCHER_MIN := 44.0
const ESPACE := 8.0 # espace minimal entre deux zones de toucher
const MARGE := 4.0
const NB_CRANS := DispositionManette.NB_CRANS
const ESPACE_URGENCE := DispositionManette.ESPACE_URGENCE
## Petits boutons de la rangée du bas (de gauche à droite).
const BOUTONS: Array[Dictionary] = [
	{"id": "aide", "mot": "Aide", "em": 2.17},
	{"id": "repeter", "mot": "Répéter", "em": 3.70},
	{"id": "camera", "mot": "Caméra", "em": 3.6},
	{"id": "menu", "mot": "Menu", "em": 2.55},
]
## Gros boutons de couleur : couleur + forme + mot (+ son joué par l'écran de conduite).
## « couleur » : nom de couleur de StyleConduite ; « forme » : rect, carre ou rond.
const GROS: Dictionary = {
	"radio": {"mot": "Radio", "couleur": "bleu", "forme": "rect", "icone": "radio"},
	"portes": {"mot": "Ouvrir", "couleur": "vert", "forme": "rect", "icone": "portes"},
	"aiguille": {"mot": "Aiguille", "couleur": "jaune", "forme": "rect", "icone": "aiguille"},
	"sortir": {"mot": "Sortir", "couleur": "rouge", "forme": "carre", "icone": "sortir"},
	"urgence": {"mot": "Urgence", "couleur": "rouge", "forme": "rond", "icone": "urgence"},
}
## Colonne de droite, de bas en haut.
const COLONNE_DROITE: Array[String] = ["portes", "aiguille", "sortir"]
const NB_MENU := 5 # Phares, Klaxon, Vue dégagée, Loupe, Fermer
const NB_CONTEXTE := 2 # boutons contextuels (terminus : changer de cabine, terminer)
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
		"gros": maxi(13, roundi(7.0 + 6.0 * k)),
		"sous_titre": maxi(12, roundi(6.0 + 6.0 * k)),
		"mot_grand": maxi(14, roundi(hb * 0.78)),
		"loupe": roundi(84.0 * k),
	}


## Taille des gros boutons de couleur (zone de toucher = dessin, ≥ 44 pt).
static func taille_gros(k: float) -> Vector2:
	return Vector2(maxf(60.0, roundf(48.0 + 12.0 * k)), maxf(52.0, roundf(42.0 + 10.0 * k)))


## Dessin d'un gros bouton dans sa zone de toucher (un peu plus petit : la vue reste dégagée).
static func dessin_gros(id: String, r: Rect2) -> Rect2:
	return r.grow(-4.0 if id == "urgence" else -2.0)


## Calcule tous les rectangles (coordonnées de l'écran). reglages : "echelle" (ou
## "taille_interface"), "mode_commande", "sous_titres", "manette_style" ; "main" est lu
## mais n'agit plus (manette toujours à gauche).
static func calculer(taille: Vector2, reglages: Dictionary) -> Dictionary:
	var k := echelle(reglages)
	var simple := str(reglages.get("mode_commande", "complet")) == "simple"
	var paysage := taille.x >= taille.y
	var W := taille.x
	var H := taille.y
	var m := MARGE
	var g := ESPACE
	var hb := minf(roundf(16.0 + 12.0 * k), floorf(0.10 * H)) if paysage else roundf(16.0 + 12.0 * k)
	var p := polices(k, hb)
	var d := {"paysage": paysage, "echelle": k, "gaucher": false, "manette_a_gauche": true,
		"simple": simple, "polices": p, "hb": hb}
	# Manette : calculée « à droite » par DispositionManette, puis retournée à gauche.
	DispositionManette.calculer(d, W, H, k, str(reglages.get("manette_style", "simulateur")))
	_miroir(d, W)
	var colonne: Rect2 = d["colonne"]
	var manip: Rect2 = d["manip"]
	# --- Bandeau du haut : vitesse à gauche, station au centre, Pause à droite ---
	var fv: int = p["vitesse"]
	var fpt: int = p["petite"]
	var fst: int = p["station"]
	var wl := roundf(hb * 1.6 + fv * 1.2 + fpt * 2.6 + hb + 14.0) # tachymètre, chiffres, limite
	# Manette « grande » (pleine hauteur) : la vitesse passe à droite de la manette.
	var xv := m if colonne.position.y >= TOUCHER_MIN + g else colonne.end.x + g
	var pause_t := Rect2(W - m - TOUCHER_MIN, 0, TOUCHER_MIN, maxf(TOUCHER_MIN, hb))
	d["pause"] = pause_t
	d["pause_dessin"] = Rect2(W - m - hb, 0, hb, hb)
	d["bandeau_vitesse"] = Rect2(xv, 0, wl, hb)
	var station := Rect2()
	var hband := hb
	if paysage:
		var demi := minf(W * 0.5 - (xv + wl + g), pause_t.position.x - g - W * 0.5)
		demi = minf(demi, minf(0.28 * W, fst * 23.0 + 12.0) * 0.5)
		station = Rect2(W * 0.5 - demi, 0, 2.0 * demi, hb)
	else:
		# Portrait : la station passe sur une deuxième ligne, sur toute la largeur.
		station = Rect2(m, hb + 2.0, W - 2.0 * m, hb)
		hband = 2.0 * hb + 2.0
	d["bandeau_station"] = station
	var h_bandeau := maxf(TOUCHER_MIN, hband)
	d["bandeau"] = Rect2(xv, 0, pause_t.position.x - g - xv, h_bandeau)
	# Ligne fine des sous-titres, sous le bandeau, hors du rectangle central.
	var y_st := hband + 2.0
	var h_st := float(p["sous_titre"]) + 6.0
	if paysage:
		h_st = minf(h_st, floorf(H * CENTRE.position.y) - y_st - 1.0)
	var l_st := minf(0.6 * W, W - 2.0 * (colonne.end.x + g))
	var sous := bool(reglages.get("sous_titres", false))
	d["sous_titres"] = Rect2(W * 0.5 - l_st * 0.5, y_st, l_st, h_st) if sous else Rect2()
	_gros_boutons(d, W, H, h_bandeau)
	_rangee(d, W, H, h_bandeau)
	# Loupe : vitesse, limite et distance en très gros (3 s, seule exception au centre libre).
	d["loupe"] = Rect2(W * 0.1, H * 0.12, W * 0.8, H * 0.76)
	d["dessins"] = _dessins(d, simple, sous)
	d["touchers"] = _touchers(d, simple)
	d["manip_toucher"] = manip
	return d


## Gros boutons de couleur : Radio (bleu) à côté de la manette, en bas ; Urgence (rond rouge)
## au-dessus de la manette ; colonne de droite Portes / Aiguille / Sortir ; contexte au-dessus.
static func _gros_boutons(d: Dictionary, W: float, H: float, h_bandeau: float) -> void:
	var k: float = d["echelle"]
	var paysage: bool = d["paysage"]
	var m := MARGE
	var g := ESPACE
	var tg := taille_gros(k)
	var colonne: Rect2 = d["colonne"]
	var manip: Rect2 = d["manip"]
	var centre := rect_central(Vector2(W, H)) if paysage else Rect2()
	# Radio : à droite de la manette, posée en bas.
	var radio := Rect2(colonne.end.x + g, H - m - tg.y, tg.x, tg.y)
	d["radio"] = radio
	# Urgence : rond, au-dessus de la manette « simulateur » ; sinon à droite de la manette, en haut.
	var su := maxf(60.0, roundf(50.0 + 10.0 * k))
	var urgence := Rect2()
	if str(d["style_manette"]) == "simulateur":
		su = minf(su, manip.position.y - g - (h_bandeau + g))
		urgence = Rect2(manip.get_center().x - su * 0.5, manip.position.y - g - su, su, su)
		urgence.position.x = maxf(m, urgence.position.x)
	else:
		var x0 := colonne.end.x + g
		var y0 := h_bandeau + g if paysage else colonne.position.y
		if paysage:
			su = minf(su, floorf(centre.position.x) - x0)
		urgence = Rect2(x0, y0, su, su)
	d["urgence"] = urgence
	# Colonne de droite, de bas en haut : Portes, Aiguille, Sortir (carré).
	var x_col := W - m - tg.x
	var y := H - m
	for id in COLONNE_DROITE:
		var h := tg.y if id != "sortir" else tg.x # le carré rouge est aussi haut que large
		y -= h
		d[id] = Rect2(x_col, y, tg.x, h)
		y -= g
	var haut_colonne := y + g
	# Boutons contextuels (terminus) : au-dessus de la colonne si la place suffit, sinon à
	# gauche de la colonne. Hors du centre, sous le bandeau.
	var hc := maxf(TOUCHER_MIN + 8.0, roundf(52.0 * k))
	var y_c := h_bandeau + g
	var contexte: Array[Rect2] = []
	var x_min := floorf(centre.end.x) + 1.0 if paysage else m
	var wc := minf(W - m - x_min, maxf(tg.x, roundf(150.0 * k)))
	if haut_colonne - g - y_c >= NB_CONTEXTE * hc + (NB_CONTEXTE - 1) * g:
		for i in NB_CONTEXTE:
			contexte.append(Rect2(W - m - wc, y_c + i * (hc + g), wc, hc))
	else:
		wc = minf(x_col - g - x_min, wc)
		for i in NB_CONTEXTE:
			contexte.append(Rect2(x_col - g - wc, y_c + i * (hc + g), wc, hc))
	d["contexte"] = contexte


## Rangée du bas, entre la Radio et la colonne de droite : tableau de bord puis petits
## boutons ; panneau Menu au-dessus du bouton Menu.
static func _rangee(d: Dictionary, W: float, H: float, h_bandeau: float) -> void:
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
	var radio: Rect2 = d["radio"]
	var portes: Rect2 = d["portes"]
	var x0 := radio.end.x + g
	var x1 := portes.position.x - g
	# Tableau de bord : 6 voyants sur une ligne, horloge et retard dessous.
	var sv := maxf(16.0, fw + 4.0)
	var hc := minf(th, sv + roundf(fw * 1.2) + 6.0)
	var wc := maxf(TableauBord.VOYANTS.size() * (sv + 3.0) + 3.0, roundf(fw * 6.5))
	var cadran := Rect2(x0, H - m - hc, wc, hc)
	var xb := cadran.end.x + g
	var par_ligne := BOUTONS.size()
	var min_slot := maxf(TOUCHER_MIN, wt) + g
	if not paysage or (x1 + g - xb) / par_ligne < min_slot:
		# Pas la place sur une ligne : le tableau monte au-dessus des boutons.
		xb = x0
		par_ligne = maxi(1, mini(BOUTONS.size(), floori((x1 + g - xb) / min_slot)))
	var nb_lignes := ceili(float(BOUTONS.size()) / par_ligne)
	var y_haut_rangee := H - m - th - (nb_lignes - 1) * (th + g)
	if xb == x0:
		cadran.position.y = y_haut_rangee - g - hc
	d["tableau"] = cadran
	var sw := (x1 + g - xb) / par_ligne
	var boutons: Array[Rect2] = []
	var dessins_b: Array[Rect2] = []
	for i in BOUTONS.size():
		var ligne := floori(float(i) / par_ligne)
		var col := i % par_ligne
		var y := H - m - th - (nb_lignes - 1 - ligne) * (th + g)
		var t := Rect2(xb + col * sw, y, sw - g, th)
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
	var x_menu := clampf(bm.get_center().x - w_menu * 0.5, m, x1 - w_menu)
	var y_bas := minf(y_haut_rangee, cadran.position.y) - g
	var y_haut := h_bandeau + g
	var h_menu := minf(maxf(52.0, ih + roundf(fw * 1.15) + 16.0), (y_bas - y_haut) / NB_MENU - g)
	var menu: Array[Rect2] = []
	for i in NB_MENU:
		menu.append(Rect2(x_menu, y_bas - (NB_MENU - i) * (h_menu + g), w_menu, h_menu))
	d["menu"] = menu


## Rectangles dessinés en permanence (ce qui cache la vue de cabine).
static func _dessins(d: Dictionary, simple: bool, sous: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	var cles: Array = ["bandeau_vitesse", "bandeau_station", "pause_dessin", "tableau"]
	cles.append_array(["avancer_dessin", "freiner_dessin"] if simple else d["dessins_manette"])
	if sous:
		cles.append("sous_titres")
	for cle in cles:
		var rc: Rect2 = d[cle]
		r.append(rc)
	for id in GROS.keys():
		var rg: Rect2 = d[id]
		r.append(dessin_gros(str(id), rg))
	var b: Array[Rect2] = d["boutons_dessin"]
	r.append_array(b)
	return r


## Zones de toucher des commandes (la manette compte comme une seule zone glissée).
## Les boutons contextuels (temporaires) sont comptés : ils ne doivent rien chevaucher.
static func _touchers(d: Dictionary, simple: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	var cles: Array = ["pause", "avancer", "freiner"] if simple else ["pause", "manip"]
	cles.append_array(GROS.keys())
	for cle in cles:
		var rc: Rect2 = d[cle]
		r.append(rc)
	var b: Array[Rect2] = d["boutons"]
	r.append_array(b)
	var c: Array[Rect2] = d["contexte"]
	r.append_array(c)
	return r


## Manette : symétrie gauche-droite des rectangles calculés « à droite ».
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
