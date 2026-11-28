class_name ManipulateurTactile
extends Control
## Manipulateur compact : colonne de 8 crans (Trac. 3, 2, 1, Neutre, Frein 1, 2, 3, Urgence).
## Le Control couvre toute la colonne (zone de toucher : un cran ≥ 44 pt de haut) ;
## chaque cran est dessiné en petit, séparé des autres par un espace. On fait glisser le doigt.
## Doigt levé = neutre. Le cran Urgence déclenche le freinage d'urgence.

signal cran_demande(index: int)
signal urgence_demandee
signal relache

const URGENCE := 7
const NB := 8

var index := Manipulateur.NEUTRE
var urgence_active := false # freinage d'urgence en cours (cran Urgence en rouge)
var crans_dessin: Array[Rect2] = [] # coordonnées locales, un par cran
var taille_police := 12
var opacite := 0.8
var _doigt := false
var _sur_urgence := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleConduite.nommer(self, "Manipulateur")


func pas() -> float:
	return size.y / NB


func cran_a(pos: Vector2) -> int:
	return clampi(int(pos.y / pas()), 0, NB - 1)


func _aller(i: int) -> void:
	if i == URGENCE:
		if not _sur_urgence:
			_sur_urgence = true
			urgence_demandee.emit()
			queue_redraw()
		return
	if _sur_urgence:
		_sur_urgence = false
		queue_redraw()
	cran_demande.emit(i)


func toucher_debut(pos: Vector2) -> void:
	_doigt = true
	_aller(cran_a(pos))
	queue_redraw()


func toucher_glisse(pos: Vector2) -> void:
	_aller(cran_a(pos))


func toucher_fin(_pos: Vector2, _dedans: bool) -> void:
	_doigt = false
	_sur_urgence = false
	relache.emit()
	queue_redraw()


func afficher(p_index: int, p_urgence: bool) -> void:
	if p_index != index or p_urgence != urgence_active:
		index = p_index
		urgence_active = p_urgence
		queue_redraw()


static func libelle_court(i: int) -> String:
	if i == URGENCE:
		return "Urgence"
	var c: Dictionary = Manipulateur.CRANS[i]
	return str(c["libelle"]).replace("Traction", "Trac.").replace("Freinage", "Frein")


func _draw() -> void:
	var S := StyleConduite
	for i in mini(NB, crans_dessin.size()):
		var r := crans_dessin[i]
		var actif := (i == URGENCE and _sur_urgence) or (i == index and not _sur_urgence)
		var fond := S.fond(opacite)
		var bord := S.BLANC
		if i == URGENCE:
			bord = S.ROUGE
			if urgence_active:
				fond = S.ROUGE_FONCE
		else:
			var c: Dictionary = Manipulateur.CRANS[i]
			var frein: float = c["frein"]
			var traction: float = c["traction"]
			if frein > 0.0:
				bord = S.ROUGE
			elif traction > 0.0:
				bord = S.VERT
		if actif:
			fond = S.JAUNE
		draw_rect(r, fond)
		# Cran actif : surligné jaune avec un cadre blanc épais, bien visible.
		draw_rect(r.grow(-1.0), S.BLANC if actif else bord, false, 3.0 if actif else S.CONTOUR_FIN)
		var couleur := S.NOIR if actif else S.BLANC
		S.texte_centre(self, r, libelle_court(i), taille_police, couleur, 0 if actif else S.CONTOUR_TEXTE)
