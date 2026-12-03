class_name BoutonsContextuels
extends Control
## Boutons contextuels de l'écran de conduite (terminus, aiguilles) : deux gros boutons
## empilés, du côté opposé à la manette, hors du rectangle central (le centre reste libre).
## Ils n'apparaissent que lorsqu'une action est possible et ne bougent pas pendant qu'ils
## sont affichés. Charte : fond noir, contour épais (jaune pour l'action principale),
## icône + mot, zone de toucher ≥ 44 pt ; chaque apparition est annoncée par la voix
## (game/branchement_terminus.gd), un appui long redit le mot (comme les autres boutons).
##
## Utilisation : var b := BoutonsContextuels.new() ; b.attacher(ecran) ;
## b.montrer("terminus", "Changer de cabine", "terminer", "Terminer") ; b.action.connect(...)

signal action(id: String)

const LARGEUR := 0.21 # fraction de la largeur de l'écran
const HAUTEUR := 0.17 # fraction de la hauteur, par bouton
const HAUT := 0.24 # haut du premier bouton (fraction de la hauteur)
const MARGE := 0.015
const ESPACE := 10.0

var principal := GrosBouton.new("", "ok")
var secondaire := GrosBouton.new("", "retour")
var id_principal := ""
var id_secondaire := ""
var ecran: EcranConduite


func _init() -> void:
	name = "BoutonsContextuels"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	principal.couleur_contour = StyleConduite.JAUNE
	add_child(principal)
	add_child(secondaire)
	principal.active.connect(func() -> void: action.emit(id_principal))
	secondaire.active.connect(func() -> void: action.emit(id_secondaire))
	StyleConduite.nommer(principal, "Action")
	StyleConduite.nommer(secondaire, "Autre action")
	cacher()


## Ajoute les boutons à l'écran de conduite (au-dessus des autres widgets du routeur).
func attacher(p_ecran: EcranConduite) -> void:
	ecran = p_ecran
	ecran.panneaux.add_child(self)
	ecran.routeur.widgets.append(principal)
	ecran.routeur.widgets.append(secondaire)
	get_viewport().size_changed.connect(disposer)
	disposer()


## id_s vide : un seul bouton. Rien ne change si les boutons montrent déjà la même chose.
func montrer(id_p: String, libelle_p: String, id_s: String = "", libelle_s: String = "") -> void:
	id_principal = id_p
	id_secondaire = id_s
	principal.definir(libelle_p, "ok")
	secondaire.definir(libelle_s, "retour")
	StyleConduite.nommer(principal, libelle_p)
	StyleConduite.nommer(secondaire, libelle_s)
	principal.visible = id_p != ""
	secondaire.visible = id_s != ""
	visible = principal.visible or secondaire.visible


func cacher() -> void:
	montrer("", "")


func libelles() -> Array[String]:
	var l: Array[String] = []
	if principal.visible:
		l.append(principal.libelle)
	if secondaire.visible:
		l.append(secondaire.libelle)
	return l


## Côté opposé à la manette (réglage main), sous le bandeau, au-dessus de la rangée du bas.
func disposer() -> void:
	if not is_inside_tree():
		return
	var t := get_viewport_rect().size
	position = Vector2.ZERO
	size = t
	var k := 1.0
	var reg := get_node_or_null("/root/Reglages")
	if reg != null:
		k = float(reg.call("echelle_texte"))
	var w := maxf(t.x * LARGEUR, 120.0)
	var h := clampf(t.y * HAUTEUR * k, 56.0, t.y * 0.24)
	var a_gauche := reg != null and bool(reg.call("gaucher"))
	var x := t.x * MARGE if a_gauche else t.x * (1.0 - MARGE) - w
	var y := t.y * HAUT
	principal.position = Vector2(x, y)
	principal.size = Vector2(w, h)
	secondaire.position = Vector2(x, y + h + ESPACE)
	secondaire.size = Vector2(w, h)
