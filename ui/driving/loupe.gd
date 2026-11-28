class_name Loupe
extends Control
## Loupe (appui long de 0,5 s sur le bandeau du haut) : vitesse, limite et distance en
## très gros pendant 3 s. Seule exception, avec les fenêtres d'erreur et le menu,
## au centre toujours libre. Ne capte aucun toucher.

const DUREE := 3.0

var polices: Dictionary = {}
var _infos: Dictionary = {}
var _temps := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func montrer(infos: Dictionary) -> void:
	_infos = infos
	_temps = DUREE
	visible = true
	queue_redraw()


func cacher() -> void:
	_temps = 0.0
	visible = false


func mettre_a_jour(infos: Dictionary) -> void:
	if visible:
		_infos = infos
		queue_redraw()


func _process(delta: float) -> void:
	if _temps > 0.0:
		_temps -= delta
		if _temps <= 0.0:
			cacher()


## Phrase dite à l'ouverture de la loupe.
static func phrase(infos: Dictionary) -> String:
	var v: int = int(infos.get("vitesse", 0))
	var lim: int = int(infos.get("limite", 0))
	var t := "%d kilomètres heure. Limite %d." % [v, lim]
	var st: String = str(infos.get("station", ""))
	var d: int = int(infos.get("distance", -1))
	var etat: String = str(infos.get("etat", ""))
	if st != "" and etat != "":
		t += " %s : %s." % [st, etat.replace(" s", " secondes")]
	elif st != "" and d >= 0:
		t += " %s dans %d mètres." % [st, d]
	return t


func _draw() -> void:
	var S := StyleConduite
	var r := Rect2(Vector2.ZERO, size)
	var survitesse: bool = bool(_infos.get("survitesse", false))
	draw_rect(r, S.ROUGE_FONCE if survitesse else S.NOIR)
	draw_rect(r.grow(-2.0), S.JAUNE, false, 4.0)
	var grand := int(polices.get("loupe", 84))
	var h1 := size.y * 0.5
	# Ligne 1 : vitesse en très gros.
	var v: int = int(_infos.get("vitesse", 0))
	S.texte_centre(self, Rect2(0, 8.0, size.x * 0.62, h1), str(v), grand, S.BLANC)
	S.texte_centre(self, Rect2(size.x * 0.5, 8.0, size.x * 0.22, h1), "km/h", int(grand * 0.4), S.JAUNE)
	# Limite : grand disque blanc à bord rouge.
	var rayon := minf(h1 * 0.45, size.x * 0.12)
	var c := Vector2(size.x * 0.86, 8.0 + h1 * 0.5)
	draw_circle(c, rayon, S.BLANC)
	draw_arc(c, rayon - 4.0, 0, TAU, 48, S.ROUGE, 8.0)
	var lim: int = int(_infos.get("limite", 0))
	S.texte_centre(self, Rect2(c.x - rayon * 0.7, c.y - rayon * 0.6, rayon * 1.4, rayon), str(lim), int(rayon * 0.9), S.NOIR)
	S.texte_centre(self, Rect2(c.x - rayon * 0.7, c.y + rayon * 0.3, rayon * 1.4, rayon * 0.4), "limite", maxi(12, int(rayon * 0.3)), S.NOIR)
	# Ligne 2 : prochaine station et distance.
	var st: String = str(_infos.get("station", ""))
	var d: int = int(_infos.get("distance", -1))
	var bas := st
	var etat: String = str(_infos.get("etat", ""))
	if st != "" and etat != "":
		bas = "%s : %s" % [st, etat] # à quai : « Départ dans 7 s », « Fermez les portes »…
	elif st != "" and d >= 0:
		bas = "%s : %d m" % [st, d]
	if bas != "":
		S.texte_centre(self, Rect2(0, 8.0 + h1, size.x, size.y - h1 - 16.0), bas, int(grand * 0.5), S.JAUNE)
