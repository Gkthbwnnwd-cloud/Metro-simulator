class_name PanneauInfos
extends Control
## Informations de conduite en très gros, en haut de la vue :
## vitesse, limite, prochaine station et distance, côté du quai, temps d'arrêt.

var vitesse := 0
var limite := 70
var survitesse := false
var station := ""
var distance := -1
var cote := "droite"
var ligne_etat := "" # ex. « Départ dans 8 s », « Portes ouvertes »


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func mettre_a_jour(d: Dictionary) -> void:
	vitesse = d.get("vitesse", 0)
	limite = d.get("limite", 70)
	survitesse = d.get("survitesse", false)
	station = d.get("station", "")
	distance = d.get("distance", -1)
	cote = d.get("cote", "droite")
	ligne_etat = d.get("etat", "")
	queue_redraw()


func _draw() -> void:
	var S := StyleConduite
	# Bloc vitesse : rouge plein en cas de survitesse.
	var bloc_v := Rect2(0, 0, 150, 100)
	draw_rect(bloc_v, S.ROUGE_FONCE if survitesse else S.NOIR)
	draw_rect(bloc_v.grow(-2), S.ROUGE if survitesse else S.BLANC, false, S.CONTOUR)
	S.texte_centre(self, Rect2(0, 2, 150, 70), str(vitesse), S.taille(S.TEXTE_VITESSE), S.BLANC)
	S.texte_centre(self, Rect2(0, 66, 150, 30), "km/h", S.taille(22), S.JAUNE)
	# Limite : disque blanc à bord rouge épais.
	var c := Vector2(150 + 16 + 50, 50)
	draw_circle(c, 50, S.BLANC)
	draw_arc(c, 45, 0, TAU, 40, S.ROUGE, 10)
	S.texte_centre(self, Rect2(c.x - 40, c.y - 32, 80, 50), str(limite), S.taille(40), S.NOIR)
	S.texte_centre(self, Rect2(c.x - 40, c.y + 12, 80, 22), "limite", S.taille(16), S.NOIR)
	# Prochaine station, distance, côté du quai.
	# En vertical (écran étroit), la station passe sur une deuxième ligne.
	var x := 150.0 + 16.0 + 100.0 + 16.0
	var y := 0.0
	if size.x - x < 200.0:
		x = 0.0
		y = 116.0
	var largeur := size.x - x
	if station != "":
		var fond := Rect2(x, y, largeur, 100)
		draw_rect(fond, S.NOIR)
		draw_rect(fond.grow(-2), S.BLANC, false, S.CONTOUR)
		S.texte_centre(self, Rect2(x, y + 4, largeur, 34), station, S.taille(26), S.JAUNE)
		var bas := ligne_etat
		if bas == "" and distance >= 0:
			bas = "%d m · quai à %s" % [distance, cote]
		S.texte_centre(self, Rect2(x, y + 40, largeur, 56), bas, S.taille(28), S.BLANC)
