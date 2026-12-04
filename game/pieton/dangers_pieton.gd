class_name DangersPieton
extends RefCounted
## Dangers à pied (docs/contrats/pieton.md) — aucun mur invisible :
## - bord du quai : trop près (bande d'éveil) = bip d'alerte répété et voix ;
## - descendre sur la voie sans coupure du courant :
##   réglage danger_voie "facile" (défaut) : avertissement et confirmation Oui / Non ;
##   si le joueur insiste : électrocution évitée de justesse (alarme), il est remis sur le
##   quai et la radio crie ; "realiste" : barres de guidage sous tension = accident ;
## - une rame qui arrive sur la voie où l'on se trouve = accident (annoncée avant).
## Sans nœud : testable.

signal message(texte: String, priorite: int, cle: String)
signal son(nom: String) # "alerte" (bip), "urgence" (alarme)
signal confirmation(question: String) # mode facile : descendre quand même ?
signal accident(cause: String, titre: String, texte: String)
signal faute(code: String, texte: String) # faute grave (radio PCC : rappel à l'ordre)

const DISTANCE_BANDE := 0.7 # m : bande claire + bande d'éveil
const PERIODE_BIP := 0.8
const ALERTE_RAME := 250.0 # m : rame annoncée quand elle approche à cette distance
## m de part et d'autre de l'axe d'une voie : demi-caisse (1,2 m) + 0,55 m (balancement,
## souffle). Entre les deux voies (entraxe 3,3 m) on est donc pris par les deux rames ;
## contre le piédroit d'un tunnel aussi : seule une niche de refuge abrite.
const LARGEUR_GABARIT := 1.75

var mode := "facile"
var courant: CourantTraction
var confirme := false # le joueur a répondu Oui à la confirmation
var actif := true # faux après un accident (jusqu'à la reprise)
var au_bord := false
var question_posee := false # confirmation déjà demandée (pas de répétition à chaque pas)
var dans_niche := false # abrité dans une niche de refuge (NichesRefuge)
var _bip := 0.0
var _rame_annoncee := 0.0


func _init(p_courant: CourantTraction) -> void:
	courant = p_courant


func reinitialiser() -> void:
	actif = true
	confirme = false
	question_posee = false
	au_bord = false
	_rame_annoncee = 0.0


## Branché sur ControleurPieton.juge_descente : vrai = le piéton descend sur la voie.
func juger_descente() -> bool:
	if not actif:
		return false
	if courant.coupe:
		message.emit("Vous descendez sur la voie. Le courant est coupé. Restez loin des rames et remontez vite.", 1, "voie")
		return true
	if mode == "realiste":
		return true
	if confirme:
		confirme = false
		question_posee = false
		return true
	if question_posee:
		return false
	question_posee = true
	confirmation.emit("Danger ! Le courant n'est pas coupé : les barres de guidage sont sous 750 volts. Descendre quand même sur la voie ?")
	return false


## À chaque image. rames : [{sens, pk_tete, longueur, vitesse (m/s)}] (trafic de la ligne).
func surveiller(c: ControleurPieton, dt: float, rames: Array) -> void:
	if not actif:
		return
	_surveiller_bord(c, dt)
	if c.lieu != "voie":
		_rame_annoncee = maxf(0.0, _rame_annoncee - dt)
		return
	if not courant.coupe:
		faute.emit("voie_sans_coupure", "Conducteur ! Vous êtes sur la voie sans coupure du courant ! Remontez immédiatement !")
		if mode == "realiste":
			_accident("electrocution", "Accident : courant de traction",
				"Vous êtes descendu sur la voie alors que le courant n'était pas coupé : les barres de guidage sont sous 750 volts. Pour l'éviter : demandez la coupure du courant à la radio, attendez la confirmation du PCC, puis descendez.")
			return
		son.emit("urgence")
		message.emit("Alarme ! Électrocution évitée de justesse : vous avez frôlé la barre de guidage sous tension. Vous voilà remonté sur le quai. Demandez d'abord la coupure du courant.", 0, "electrocution")
		c.remonter_sur_quai()
		return
	_surveiller_rames(c, dt, rames)


func _surveiller_bord(c: ControleurPieton, dt: float) -> void:
	var d := INF
	if c.lieu == "quai" or c.lieu == "escalier":
		d = c.geo.distance_bord(c.pk, c.x)
	if d < DISTANCE_BANDE:
		_bip -= dt
		if _bip <= 0.0:
			_bip = PERIODE_BIP
			son.emit("alerte")
		if not au_bord:
			au_bord = true
			message.emit("Attention : bord du quai, sur la bande podotactile. Reculez.", 0, "bord_quai")
	elif d > DISTANCE_BANDE + 0.3:
		au_bord = false
		question_posee = false
		_bip = 0.0


func _surveiller_rames(c: ControleurPieton, dt: float, rames: Array) -> void:
	_rame_annoncee = maxf(0.0, _rame_annoncee - dt)
	var abri := NichesRefuge.abrite(c.geo, c.pk, c.x)
	if abri and not dans_niche:
		message.emit("Vous êtes dans la niche de refuge, collé au mur. Restez-y tant qu'une rame passe.", 1, "niche")
	dans_niche = abri
	for e in rames:
		var r: Dictionary = e
		var s: int = int(r.get("sens", 1))
		var xv := c.geo.rame.x_voie(s, c.pk)
		if absf(c.x - xv) > LARGEUR_GABARIT:
			continue
		var u := (float(r["pk_tete"]) - c.pk) * float(s) # > 0 : la tête a dépassé le piéton
		if abri:
			if u >= -0.5 and u <= float(r.get("longueur", 75.4)) and _rame_annoncee <= 0.0:
				_rame_annoncee = 4.0
				message.emit("La rame passe devant la niche. Ne bougez pas.", 0, "rame_arrive")
			continue
		if u >= -0.5 and u <= float(r.get("longueur", 75.4)):
			_accident("rame", "Accident : une rame est arrivée",
				"Une rame est arrivée alors que vous étiez sur la voie. Pour l'éviter : ne restez jamais sur la voie, et remontez sur le quai dès qu'une rame est annoncée.")
			return
		if u < 0.0 and -u < ALERTE_RAME and float(r.get("vitesse", 0.0)) > 0.3 and _rame_annoncee <= 0.0:
			_rame_annoncee = 4.0
			son.emit("alerte")
			var abri_txt := NichesRefuge.phrase(c)
			var conseil := "Remontez sur le quai tout de suite !" if abri_txt == "" else "Abritez-vous : " + abri_txt
			message.emit("Danger ! Une rame arrive sur cette voie, à %d mètres. %s" % [int(-u), conseil], 0, "rame_arrive")


func _accident(cause: String, titre: String, texte: String) -> void:
	actif = false
	son.emit("urgence")
	accident.emit(cause, titre, texte)
