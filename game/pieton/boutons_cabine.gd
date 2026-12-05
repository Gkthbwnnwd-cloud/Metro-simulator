class_name BoutonsCabine
extends RefCounted
## Deux petits boutons ajoutés à l'écran de conduite (sans modifier ui/driving/ecran_conduite.gd) :
## « Sortir de la cabine » (visible à l'arrêt) et « Courant » (Rétablir / Couper le courant,
## visible quand il sert). Au bord opposé à la manette, à mi-hauteur : hors du centre libre,
## loin du bandeau et de la rangée du bas. Zones de toucher ≥ 44 × 44 pt.

const LARGEUR := 64.0
const HAUTEUR := 52.0
const MARGE := 8.0

var ecran: Control
var sortir := BoutonCompact.new("Sortir de la cabine", "retour", false, "Sortir")
var courant := BoutonCompact.new("Couper le courant", "urgence", false, "Courant")
## Vrai quand le carré rouge de l'agent Commandes fait sortir : notre bouton Sortir est caché.
var sortir_externe := false


func _init(p_ecran: Control) -> void:
	ecran = p_ecran
	courant.couleur_contour = StyleConduite.ROUGE
	sortir.visible = false
	courant.visible = false
	if ecran == null:
		return
	var parent: Node = ecran.get("panneaux") if "panneaux" in ecran else ecran
	for b in [sortir, courant]:
		parent.add_child(b)
		b.explique.connect(_expliquer)
	var routeur: Variant = ecran.get("routeur")
	if routeur is RouteurTactile:
		(routeur as RouteurTactile).widgets.append(sortir)
		(routeur as RouteurTactile).widgets.append(courant)
	disposer()


func disposer() -> void:
	if ecran == null or not ecran.is_inside_tree():
		return
	var t := ecran.get_viewport_rect().size
	var k := Reglages.echelle_texte()
	var w := maxf(LARGEUR, roundf(LARGEUR * k))
	var h := maxf(HAUTEUR, roundf(HAUTEUR * k))
	var x := t.x - MARGE - w if not Reglages.gaucher() else MARGE
	var y := roundf(t.y * 0.36)
	sortir.position = Vector2(x, y)
	sortir.size = Vector2(w, h)
	courant.position = Vector2(x, y + h + MARGE)
	courant.size = Vector2(w, h)
	# Écran avec la colonne de droite (Portes, Aiguille, carré rouge Sortir) : « Courant » se
	# place à gauche du carré rouge, à la même hauteur, sans chevaucher ni empiéter sur le centre.
	var d: Variant = ecran.get("disposition") if "disposition" in ecran else null
	if d is Dictionary and (d as Dictionary).has("sortir"):
		var carre: Rect2 = d["sortir"]
		var centre := DispositionConduite.rect_central(t)
		var xc := carre.position.x - DispositionConduite.ESPACE - w
		courant.position = Vector2(maxf(xc, floorf(centre.end.x) + 1.0), carre.position.y + carre.size.y - h)
		courant.size = Vector2(minf(w, carre.position.x - DispositionConduite.ESPACE - courant.position.x), h)
	for b in [sortir, courant]:
		b.taille_mot = maxi(12, roundi(6.0 + 6.0 * k))
		b.opacite = Reglages.opacite_panneaux()


func regler(montrer_sortir: bool, mot_courant: String) -> void:
	sortir.visible = montrer_sortir and not sortir_externe
	courant.visible = mot_courant != ""
	if mot_courant != "" and courant.libelle != mot_courant:
		courant.libelle = mot_courant
		StyleConduite.nommer(courant, mot_courant)
		courant.queue_redraw()


## En cabine, à chaque image : Sortir à l'arrêt ; Courant s'il est coupé (Rétablir) ou si
## l'arrêt n'est pas le long d'un quai (Couper : seule façon de descendre).
func mettre_a_jour(s: SessionConduite, geo: GeometriePieton, ct: CourantTraction) -> void:
	var arret := s.dyn.est_arrete() and not s.bloquee()
	var mot := "Rétablir le courant" if ct.coupe or ct.en_attente() else ""
	if arret and mot == "" and ReglesPieton.point_sortie(geo, false).is_empty():
		mot = "Couper le courant"
	regler(arret, mot)


func liberer() -> void:
	var routeur: Variant = ecran.get("routeur") if is_instance_valid(ecran) else null
	if routeur is RouteurTactile:
		(routeur as RouteurTactile).widgets.erase(sortir)
		(routeur as RouteurTactile).widgets.erase(courant)
	for b in [sortir, courant]:
		if is_instance_valid(b):
			b.queue_free()


func _expliquer(libelle: String) -> void:
	Voix.dire(libelle, 1, "explique")
