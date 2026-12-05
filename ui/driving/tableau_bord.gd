class_name TableauBord
extends Control
## Petit tableau de bord inspiré de la MP89CC, en bas contre la manette (hors du centre) :
## 6 voyants (lettre + couleur + forme pleine quand allumé), horloge (heure du jeu) et
## avance / retard (« +0:30 » = 30 s de retard). Le tachymètre à aiguille est dessiné dans
## le bandeau du haut, à côté des chiffres de la vitesse (dessiner_tachymetre).
## Ne capte aucun toucher.

const VITESSE_MAX := 80.0 # graduation du tachymètre (km/h)
const HEURE_DEPART := 6 * 3600 + 30 * 60 # heure du jeu par défaut au départ : 6 h 30
## Voyants : clé, lettre, nom complet, couleur allumée.
const VOYANTS: Array[Dictionary] = [
	{"cle": "portes", "lettre": "P", "nom": "Portes fermées", "couleur": Color(0.2, 0.95, 0.35)},
	{"cle": "maintien", "lettre": "M", "nom": "Frein de maintien", "couleur": Color(1.0, 0.824, 0.0)},
	{"cle": "urgence", "lettre": "U", "nom": "Urgence", "couleur": Color(0.45, 0.0, 0.0)},
	{"cle": "traction_coupee", "lettre": "T", "nom": "Traction coupée", "couleur": Color(1, 1, 1)},
	{"cle": "radio", "lettre": "R", "nom": "Radio", "couleur": Color(0.55, 0.8, 1.0)},
	{"cle": "aiguille", "lettre": "A", "nom": "Aiguille en position, itinéraire tracé", "couleur": Color(1.0, 0.824, 0.0)},
]
const ETEINT := Color(0.55, 0.55, 0.55)

var etats: Dictionary = {}
var heure_s := 0.0
var ecart_s: Variant = null # secondes de retard (> 0) ou d'avance (< 0) ; null = inconnu
var taille_police := 12
var opacite := 0.8


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleConduite.nommer(self, "Tableau de bord")


## Informations tirées de la session. radio : la radio attend une réponse ; aiguille :
## l'aiguille devant est en position et confirmée. heure_jeu_s et ecart_horaire_s sont lus
## sur la session s'ils existent.
static func infos(s: SessionConduite, radio: bool, aiguille: bool = false) -> Dictionary:
	var h: Variant = s.get("heure_jeu_s")
	if h == null:
		h = HEURE_DEPART + s.temps_total
	return {"portes": s.portes.fermees(), "maintien": s.dyn.frein_maintien and s.dyn.est_arrete(),
		"urgence": s.dyn.urgence, "traction_coupee": s.dyn.urgence or not s.dyn.traction_autorisee,
		"radio": radio, "aiguille": aiguille, "heure_s": float(h), "ecart_s": s.get("ecart_horaire_s")}


func mettre_a_jour(d: Dictionary) -> void:
	etats = d
	heure_s = float(d.get("heure_s", 0.0))
	ecart_s = d.get("ecart_s", null)
	queue_redraw()


static func texte_heure(secondes: float) -> String:
	var t := int(secondes) % 86400
	return "%02d:%02d" % [floori(t / 3600.0), floori(t / 60.0) % 60]


## « +0:30 » (retard), « -1:05 » (avance), « 0:00 » (à l'heure).
static func texte_ecart(secondes: float) -> String:
	var e := int(round(secondes))
	var signe: String = "+" if e > 0 else ("-" if e < 0 else "")
	e = absi(e)
	return "%s%d:%02d" % [signe, floori(e / 60.0), e % 60]


func _draw() -> void:
	var S := StyleConduite
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, S.fond(opacite))
	draw_rect(r.grow(-1.0), S.BLANC, false, S.CONTOUR_FIN)
	var sv := maxf(16.0, taille_police + 4.0)
	var x := 3.0
	for v in VOYANTS:
		var allume := bool(etats.get(v["cle"], false))
		var rv := Rect2(x, 3.0, sv, sv)
		var c: Color = v["couleur"]
		if allume:
			draw_rect(rv, c)
			draw_rect(rv.grow(-1.0), S.BLANC, false, S.CONTOUR_FIN)
		else:
			draw_rect(rv.grow(-1.0), ETEINT, false, S.CONTOUR_FIN)
		var lettre: Color = S.NOIR if allume and v["cle"] != "urgence" else (S.BLANC if allume else ETEINT)
		S.texte_centre(self, rv.grow(3.0), v["lettre"], taille_police, lettre)
		x += sv + 3.0
	var ligne := Rect2(3.0, sv + 4.0, size.x - 6.0, size.y - sv - 6.0)
	var texte := texte_heure(heure_s)
	var couleur := S.BLANC
	if ecart_s != null:
		var e := float(ecart_s)
		texte += "  " + texte_ecart(e)
		if e > 60.0:
			couleur = S.JAUNE
	S.texte_centre(self, ligne, texte, taille_police, couleur, S.CONTOUR_TEXTE)


## Tachymètre à aiguille (demi-cadran 0–80 km/h) : graduation tous les 10 km/h (plus longue
## tous les 20), zone et trait rouges à la limite, aiguille jaune épaisse.
static func dessiner_tachymetre(ci: CanvasItem, r: Rect2, vitesse: float, limite: float) -> void:
	var S := StyleConduite
	var rayon := minf(r.size.x * 0.5, r.size.y) - 3.0
	if rayon < 6.0:
		return
	var c := Vector2(r.get_center().x, r.end.y - 2.0)
	var a_lim := PI + PI * clampf(limite / VITESSE_MAX, 0.0, 1.0)
	ci.draw_arc(c, rayon, PI, a_lim, 24, S.BLANC, 2.0)
	ci.draw_arc(c, rayon, a_lim, TAU, 12, S.ROUGE, 4.0)
	for i in 9:
		var a := PI + PI * i / 8.0
		var u := Vector2.RIGHT.rotated(a)
		var grande := i % 2 == 0
		ci.draw_line(c + u * rayon * (0.62 if grande else 0.8), c + u * rayon, S.BLANC, 2.0 if grande else 1.0)
	var ul := Vector2.RIGHT.rotated(a_lim)
	ci.draw_line(c + ul * rayon * 0.55, c + ul * (rayon + 2.0), S.ROUGE, 3.0)
	var av := PI + PI * clampf(vitesse / VITESSE_MAX, 0.0, 1.0)
	ci.draw_line(c, c + Vector2.RIGHT.rotated(av) * (rayon - 2.0), S.NOIR, 6.0)
	ci.draw_line(c, c + Vector2.RIGHT.rotated(av) * (rayon - 2.0), S.JAUNE, 3.0)
	ci.draw_circle(c, 3.0, S.JAUNE)
