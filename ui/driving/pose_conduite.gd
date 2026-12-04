class_name PoseConduite
extends RefCounted
## Applique une disposition calculée (DispositionConduite.calculer) aux widgets de
## l'écran de conduite : chaque Control couvre sa zone de toucher, son dessin est un
## rectangle local plus petit.


static func appliquer(e: EcranConduite, d: Dictionary, opacite: float) -> void:
	var p: Dictionary = d["polices"]
	var simple: bool = d["simple"]
	var taille_mot: int = p["mot"]
	var taille_cran: int = p["cran"]
	# Bandeau du haut.
	var r_bandeau: Rect2 = d["bandeau"]
	_placer(e.bandeau, r_bandeau)
	var r_vitesse: Rect2 = d["bandeau_vitesse"]
	var r_station: Rect2 = d["bandeau_station"]
	e.bandeau.zone_vitesse = _local(r_vitesse, r_bandeau)
	e.bandeau.zone_station = _local(r_station, r_bandeau)
	e.bandeau.polices = p
	e.bandeau.opacite = opacite
	var r_pause: Rect2 = d["pause"]
	var r_pause_d: Rect2 = d["pause_dessin"]
	_bouton(e.b_pause, r_pause, r_pause_d, taille_mot, opacite)
	# Sous-titres (ligne fine, si le réglage est activé).
	var r_st: Rect2 = d["sous_titres"]
	_placer(e.sous_titres, r_st)
	e.sous_titres.actif = r_st.has_area()
	e.sous_titres.taille_police = p["sous_titre"]
	e.sous_titres.opacite = opacite
	if not e.sous_titres.actif:
		e.sous_titres.effacer()
	# Grande manette ou boutons Avancer / Freiner (mode simple).
	var r_manip: Rect2 = d["manip"]
	_placer(e.manip, r_manip)
	var bandes_ecran: Array = d["crans"]
	var captures_ecran: Array = d["captures"]
	e.manip.bandes = _locaux(bandes_ecran, r_manip)
	e.manip.captures = _locaux(captures_ecran, r_manip)
	var r_barre: Rect2 = d["barre"]
	var r_poignee: Rect2 = d["poignee"]
	var r_libelle: Rect2 = d["libelle"]
	e.manip.barre = _local(r_barre, r_manip)
	var r_plaque: Rect2 = d["plaque"]
	e.manip.plaque = _local(r_plaque, r_manip) if r_plaque.has_area() else Rect2()
	e.manip.style = str(d["style_manette"])
	e.manip.taille_poignee = r_poignee.size
	e.manip.zone_libelle = _local(r_libelle, r_manip)
	e.manip.seuil_urgence = float(d["seuil_urgence"]) - r_manip.position.y
	e.manip.taille_police = taille_cran
	e.manip.opacite = opacite
	if e.manip.visible == simple:
		e.routeur.tout_relacher() # changement de mode : aucun doigt ne reste accroché
	e.manip.visible = not simple
	var r_av: Rect2 = d["avancer"]
	var r_av_d: Rect2 = d["avancer_dessin"]
	var r_fr: Rect2 = d["freiner"]
	var r_fr_d: Rect2 = d["freiner_dessin"]
	_bouton(e.b_avancer, r_av, r_av_d, taille_cran, opacite)
	_bouton(e.b_freiner, r_fr, r_fr_d, taille_cran, opacite)
	e.b_avancer.visible = simple
	e.b_freiner.visible = simple
	# Rangée du bas.
	var touches: Array = d["boutons"]
	var dessins: Array = d["boutons_dessin"]
	var rangee := e.rangee()
	for i in rangee.size():
		var rt: Rect2 = touches[i]
		var rd: Rect2 = dessins[i]
		_bouton(rangee[i], rt, rd, taille_mot, opacite)
	# Gros boutons de couleur : zone de toucher, dessin un peu plus petit, mot plus grand.
	var gros := e.gros_boutons()
	var taille_gros: int = p["gros"]
	for id in gros.keys():
		var rg: Rect2 = d[id]
		_bouton(gros[id], rg, DispositionConduite.dessin_gros(str(id), rg), taille_gros, opacite)
	# Petit tableau de bord (voyants, horloge, retard), contre la manette.
	var r_tab: Rect2 = d["tableau"]
	_placer(e.tableau, r_tab)
	e.tableau.taille_police = taille_mot
	e.tableau.opacite = opacite
	# Panneau Menu, loupe, fenêtre d'erreur.
	var menu: Array = d["menu"]
	e.commandes.disposer(menu, taille_mot, opacite)
	var r_loupe: Rect2 = d["loupe"]
	_placer(e.loupe, r_loupe)
	e.loupe.polices = p
	e.dialogue.position = Vector2.ZERO
	e.dialogue.size = e.size
	for c in e.panneaux.get_children():
		if c is CanvasItem:
			(c as CanvasItem).queue_redraw()
	e.loupe.queue_redraw()


static func _placer(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


static func _local(r: Rect2, parent: Rect2) -> Rect2:
	return Rect2(r.position - parent.position, r.size)


static func _locaux(rects: Array, parent: Rect2) -> Array[Rect2]:
	var r: Array[Rect2] = []
	for rc in rects:
		var rr: Rect2 = rc
		r.append(_local(rr, parent))
	return r


static func _bouton(b: BoutonCompact, toucher: Rect2, dessin: Rect2, taille_mot: int, opacite: float) -> void:
	_placer(b, toucher)
	b.zone_dessin = _local(dessin, toucher)
	b.taille_mot = taille_mot
	b.opacite = opacite
	b.queue_redraw()
