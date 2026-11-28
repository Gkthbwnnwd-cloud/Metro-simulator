class_name BandeauHaut
extends Control
## Bandeau fin du haut, fond noir semi-transparent :
## tachymètre à aiguille + vitesse (« 25 km/h ») · limite dans un petit rond rouge · au centre « Bérault · 388 m · quai à droite ».
## À l'approche d'une station, le nom grossit (dans le bandeau, jamais au centre de l'écran).
## Appui long (0,5 s) : signal loupe_demandee. Un mot expliqué (appui long sur un bouton)
## s'affiche aussi ici, en grand, pendant 2 s.

signal loupe_demandee

const DUREE_APPROCHE := 7.0
const DUREE_MOT := 2.0

var vitesse := 0
var limite := 70
var survitesse := false
var station := ""
var distance := -1
var cote := "droite"
var etat := "" # ex. « Départ dans 8 s », « Fermez les portes », « URGENCE »
var opacite := 0.8
var polices: Dictionary = {}
var zone_vitesse := Rect2() # coordonnées locales
var zone_station := Rect2() # largeur maximale ; le dessin s'ajuste au texte
var _approche := 0.0
var _mot := ""
var _temps_mot := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleConduite.nommer(self, "Vitesse, limite et prochaine station")


## Informations affichées, tirées de la session.
static func infos(s: SessionConduite) -> Dictionary:
	var a: Dictionary = s.arrets.arret_vise()
	var texte_etat := ""
	if s.dyn.urgence:
		texte_etat = "URGENCE"
	elif s.portes.ouvertes():
		var dernier: bool = a.get("dernier", false)
		if dernier:
			texte_etat = "Fin du trajet"
		elif s.arrets.temps_arret_restant > 0.5:
			texte_etat = "Départ dans %d s" % int(ceil(s.arrets.temps_arret_restant))
		else:
			texte_etat = "Fermez les portes"
	elif s.portes.en_mouvement():
		texte_etat = "Portes " + str(Portes.NOMS[s.portes.etat])
	var d := s.arrets.distance_repere()
	return {"vitesse": int(round(s.vitesse_kmh())), "limite": int(s.limite_kmh()),
		"survitesse": s.controle.niveau != ControleVitesse.Niveau.OK,
		"station": str(a.get("nom", "")), "distance": int(maxf(d, 0.0)) if d < 5000.0 else -1,
		"cote": str(a.get("cote", "droite")), "etat": texte_etat}


func mettre_a_jour(d: Dictionary) -> void:
	vitesse = int(d.get("vitesse", 0))
	limite = int(d.get("limite", 70))
	survitesse = bool(d.get("survitesse", false))
	station = str(d.get("station", ""))
	distance = int(d.get("distance", -1))
	cote = str(d.get("cote", "droite"))
	etat = str(d.get("etat", ""))
	queue_redraw()


func approche_station(nom: String) -> void:
	station = nom
	_approche = DUREE_APPROCHE
	queue_redraw()


func montrer_mot(texte: String) -> void:
	_mot = texte
	_temps_mot = DUREE_MOT
	queue_redraw()


func _process(delta: float) -> void:
	if _approche > 0.0:
		_approche -= delta
	if _temps_mot > 0.0:
		_temps_mot -= delta
		if _temps_mot <= 0.0:
			queue_redraw()


func toucher_debut(_p: Vector2) -> void:
	pass


func toucher_glisse(_p: Vector2) -> void:
	pass


func toucher_fin(_p: Vector2, _d: bool) -> void:
	pass


func appui_long() -> bool:
	loupe_demandee.emit()
	return true


func _police(cle: String, defaut: int) -> int:
	return int(polices.get(cle, defaut))


## Texte du centre : « Bérault · 388 m · quai à droite » (ou l'état en cours).
func texte_centre() -> String:
	if station == "":
		return etat
	if etat != "":
		return station + " · " + etat
	if distance >= 0:
		return "%s · %d m · quai à %s" % [station, distance, cote]
	return "%s · quai à %s" % [station, cote]


func _draw() -> void:
	if zone_vitesse.has_area():
		_dessiner_vitesse()
	if zone_station.has_area():
		_dessiner_station()


func _dessiner_vitesse() -> void:
	var S := StyleConduite
	var r := zone_vitesse
	draw_rect(r, S.ROUGE_FONCE if survitesse else S.fond(opacite))
	draw_rect(r.grow(-1.0), S.ROUGE if survitesse else S.BLANC, false, S.CONTOUR_FIN)
	var fv := _police("vitesse", 20)
	var fp := _police("petite", 12)
	var p := S.police()
	# Tachymètre à aiguille (MP89CC), puis les chiffres.
	var wg := roundf(r.size.y * 1.6)
	TableauBord.dessiner_tachymetre(self, Rect2(r.position.x + 2.0, r.position.y + 2.0, wg, r.size.y - 2.0), vitesse, limite)
	var x := r.position.x + wg + 6.0
	var base := r.position.y + (r.size.y + p.get_ascent(fv) - p.get_descent(fv)) * 0.5
	var chiffres := str(vitesse)
	# Chiffres alignés à droite dans leur case : « km/h » ne bouge pas.
	var l_chiffres := S.largeur(chiffres, fv)
	var case_chiffres := maxf(fv * 1.2, l_chiffres)
	draw_string_outline(p, Vector2(x + case_chiffres - l_chiffres, base), chiffres, HORIZONTAL_ALIGNMENT_LEFT, -1, fv, S.CONTOUR_TEXTE, S.NOIR)
	draw_string(p, Vector2(x + case_chiffres - l_chiffres, base), chiffres, HORIZONTAL_ALIGNMENT_LEFT, -1, fv, S.BLANC)
	x += case_chiffres + 2.0
	draw_string_outline(p, Vector2(x, base), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, fp, S.CONTOUR_TEXTE, S.NOIR)
	draw_string(p, Vector2(x, base), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, fp, S.JAUNE)
	# Limite : petit disque blanc à bord rouge, chiffres noirs.
	var rayon := (r.size.y - 6.0) * 0.5
	var c := Vector2(r.end.x - 4.0 - rayon, r.get_center().y)
	draw_circle(c, rayon, S.BLANC)
	draw_arc(c, rayon - 1.5, 0, TAU, 32, S.ROUGE, 3.0)
	S.texte_centre(self, Rect2(c.x - rayon + 3.0, c.y - rayon, rayon * 2.0 - 6.0, rayon * 2.0), str(limite), fp, S.NOIR)


func _dessiner_station() -> void:
	var S := StyleConduite
	var zone := zone_station
	var urgence := etat == "URGENCE"
	var texte := texte_centre()
	var taille := _police("station", 13)
	var couleur := S.BLANC
	if _temps_mot > 0.0:
		# Mot d'un bouton (appui long), en grand.
		texte = _mot
		taille = _police("mot_grand", 20)
		couleur = S.JAUNE
	elif _approche > 0.0 and station != "":
		# Approche : le nom de la station grossit.
		texte = station if etat != "" or distance < 0 else "%s · %d m" % [station, distance]
		taille = _police("station_grand", 20)
		couleur = S.JAUNE
	elif urgence:
		couleur = S.JAUNE
	if texte == "":
		return
	var marge := 12.0
	if S.largeur(texte, taille) > zone.size.x - marge and texte == texte_centre() and distance >= 0 and etat == "":
		texte = "%s · %d m · %s" % [station, distance, cote] # forme courte
	var t := _taille_qui_tient(texte, taille, zone.size.x - marge)
	texte = S.ajuster(texte, zone.size.x - marge, t)
	var l := minf(zone.size.x, S.largeur(texte, t) + marge)
	var r := Rect2(zone.get_center().x - l * 0.5, zone.position.y, l, zone.size.y)
	draw_rect(r, S.fond(opacite))
	var bord := S.BLANC
	if urgence:
		bord = S.ROUGE
	elif _approche > 0.0 or _temps_mot > 0.0:
		bord = S.JAUNE
	draw_rect(r.grow(-1.0), bord, false, S.CONTOUR_FIN)
	S.texte_centre(self, r, texte, t, couleur, S.CONTOUR_TEXTE)


## Plus grande taille (≤ taille, ≥ 12) pour laquelle le texte tient dans la largeur.
func _taille_qui_tient(texte: String, taille: int, largeur_max: float) -> int:
	var t := taille
	while t > StyleConduite.TEXTE_MIN and StyleConduite.largeur(texte, t) > largeur_max:
		t -= 1
	return t
