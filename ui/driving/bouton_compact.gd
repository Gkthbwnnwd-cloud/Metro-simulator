class_name BoutonCompact
extends Control
## Petit bouton de conduite : icône + mot en petit dessous, fond noir semi-transparent.
## Le Control couvre la zone de toucher (≥ 44 × 44 pt) ; le dessin (zone_dessin) peut être
## plus petit. Il s'active quand le doigt se lève sur la zone de toucher.
## Appui long (0,5 s, voir RouteurTactile) : signal « explique » (le mot est affiché en
## grand et dit) ; le bouton ne s'active alors pas au lever du doigt.
## Mode « maintenu » (Avancer, Freiner) : agit tant que le doigt reste posé.

signal active
signal maintenu(appuye: bool)
signal explique(libelle: String)
signal long # appui long, quand appui_long_action est vrai (ex. confirmer l'aiguille)

var libelle := "" # étiquette complète : accessibilité, appui long, voix
var mot := "" # mot écrit sous l'icône ("" : icône seule)
var icone := ""
var zone_dessin := Rect2() # en coordonnées locales ; vide = tout le Control
var taille_mot := 12
var opacite := 0.8
var couleur_contour := StyleConduite.BLANC
var elargi := false # dessiné sur toute la largeur de sa zone de toucher (mot temporaire plus long)
var couleur_fond := Color(0, 0, 0, 0) # fond propre (ex. rouge du bouton d'urgence) ; transparent = fond normal
var mode_maintenu := false
## Gros bouton de couleur (DispositionConduite.GROS) : forme "rect", "carre" ou "rond",
## fond plein (couleur_fond), contour épais, mot écrit dans couleur_texte.
var forme := ""
var couleur_texte := StyleConduite.BLANC
var inactif := false # action impossible maintenant : fond noir, contour de couleur (le toucher explique pourquoi)
var appui_long_action := false # appui long = action (signal « long ») au lieu de l'explication
var allume := false # état « actif » (ex. phares forts, menu ouvert) : fond jaune
var _appuye := false


func _init(p_libelle: String = "", p_icone: String = "", p_maintenu: bool = false, p_mot: String = "-") -> void:
	libelle = p_libelle
	icone = p_icone
	mode_maintenu = p_maintenu
	mot = p_libelle if p_mot == "-" else p_mot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleConduite.nommer(self, p_libelle)


func toucher_debut(_pos: Vector2) -> void:
	_appuye = true
	if mode_maintenu:
		maintenu.emit(true)
	queue_redraw()


func toucher_glisse(_pos: Vector2) -> void:
	pass


func toucher_fin(_pos: Vector2, dedans: bool) -> void:
	_appuye = false
	queue_redraw()
	if mode_maintenu:
		maintenu.emit(false)
	elif dedans:
		active.emit()


## Appelé par le routeur après 0,5 s d'appui. Renvoie vrai si l'appui long est pris en charge.
func appui_long() -> bool:
	if mode_maintenu:
		return false
	if appui_long_action:
		long.emit()
		return true
	explique.emit(libelle)
	return true


func allumer(oui: bool) -> void:
	if oui != allume:
		allume = oui
		queue_redraw()


func _draw() -> void:
	if forme != "":
		_dessiner_gros()
		return
	var r := zone_dessin if zone_dessin.has_area() else Rect2(Vector2.ZERO, size)
	if elargi:
		r = Rect2(0.0, r.position.y, size.x, r.size.y)
	var fond := StyleConduite.fond(opacite) if couleur_fond.a == 0.0 else couleur_fond
	var texte := StyleConduite.BLANC
	if allume or _appuye:
		fond = StyleConduite.JAUNE
		texte = StyleConduite.NOIR
	draw_rect(r, fond)
	var bord := StyleConduite.BLANC if _appuye else couleur_contour
	draw_rect(r.grow(-StyleConduite.CONTOUR_FIN * 0.5), bord, false, StyleConduite.CONTOUR_FIN)
	var h_mot := 0.0 if mot == "" else roundf(taille_mot * 1.15)
	var zone_icone := Rect2(r.position.x, r.position.y + 3.0, r.size.x, r.size.y - h_mot - 5.0)
	DessinIcones.dessiner(self, icone, zone_icone, texte)
	if mot != "":
		var zone_mot := Rect2(r.position.x, r.end.y - h_mot - 2.0, r.size.x, h_mot)
		var lisere := 0 if (allume or _appuye) else StyleConduite.CONTOUR_TEXTE
		StyleConduite.texte_centre(self, zone_mot, mot, taille_mot, texte, lisere)


## Gros bouton de couleur : forme pleine, contour épais, icône et mot.
func _dessiner_gros() -> void:
	var S := StyleConduite
	var r := zone_dessin if zone_dessin.has_area() else Rect2(Vector2.ZERO, size)
	var fond := couleur_fond
	var texte := couleur_texte
	var bord := couleur_contour
	if inactif:
		fond = S.fond(maxf(opacite, 0.8))
		texte = S.BLANC
	if allume or _appuye:
		fond = S.BLANC if couleur_fond == S.JAUNE else S.JAUNE
		texte = S.NOIR
		bord = S.NOIR if couleur_fond == S.JAUNE else S.BLANC
	var e := S.CONTOUR_GROS
	if forme == "rond":
		var c := r.get_center()
		var rayon := minf(r.size.x, r.size.y) * 0.5
		draw_circle(c, rayon, bord)
		draw_circle(c, rayon - e, fond)
		r = Rect2(c - Vector2(rayon, rayon) * 0.72, Vector2(rayon, rayon) * 1.44)
	else:
		draw_rect(r, fond)
		draw_rect(r.grow(-e * 0.5), bord, false, e)
		r = r.grow(-e)
	var h_mot := 0.0 if mot == "" else roundf(taille_mot * 1.15)
	var zone_icone := Rect2(r.position.x, r.position.y + 1.0, r.size.x, r.size.y - h_mot - 2.0)
	DessinIcones.dessiner(self, icone, zone_icone, texte)
	if mot != "":
		var zone_mot := Rect2(r.position.x, r.end.y - h_mot, r.size.x, h_mot)
		S.texte_centre(self, zone_mot, mot, taille_mot, texte)
