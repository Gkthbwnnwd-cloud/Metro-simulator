class_name VoyageursQuai
extends RefCounted
## Voyageurs animés d'UNE station (celle où se trouve le joueur) : ils attendent sur le quai,
## descendent des rames qui ouvrent leurs portes, puis montent (file d'attente à chaque porte,
## débit Foule.DEBIT_PORTE), retiennent parfois une porte qui sonne, et partent vers les
## sorties. Une personne malvoyante (canne blanche) peut être posée sur le quai
## (PersonneMalvoyante, Saint-Jacques). Repère de ligne de GeometriePieton (pk, x, y).
## Sans nœud : testable. Le dessin est fait par VueVoyageurs.
##
## Rames (avancer) : [{"id", "sens", "pk_tete", "longueur", "ouvert" (bool),
## "prend" (bool : faux = « ne prend plus de voyageurs »)}].

signal message(texte: String, priorite: int, cle: String)
signal porte_retenue(train_id: String, voiture: int)
## Portes de la rame `train_id` fermées alors que la personne malvoyante n'était pas montée.
signal fermeture_sur_malvoyant(train_id: String)
signal malvoyant_monte(train_id: String, voiture: int)

const V_MARCHE := 1.25 # m/s
const RECUL_ATTENTE := Vector2(1.1, 3.6) # m derrière le bord du quai (bande d'éveil comprise)
const AVANT_PORTE := 0.9 # m du bord de quai où l'on se présente à la porte
const DUREE_SEUIL := 1.0 # s pour franchir la porte (lacune, marche)
const MAX_AGENTS := 120
const CHANCE_RETENUE := 0.35 # retardataire qui retient la porte qui sonne (par arrêt)

var geo: GeometriePieton
var station: Dictionary = {} # zone du plan (PlanLigne.zone_a) ; {} : aucune
var station_id := ""
var agents: Array = [] # Dictionary : voir _agent()
var rng := RandomNumberGenerator.new()
var malvoyant: PersonneMalvoyante = null
var temps := 0.0
var cible_attente := 0 # voyageurs qui attendent normalement sur chaque quai
var _debit_arrivees := 0.0 # voyageurs par seconde et par quai
var _a_arriver: Dictionary = {} # sens → fraction de voyageur à faire entrer
var affluence := 0.0 # 0..1 : plus de monde = montée plus lente à chaque porte (bousculade)
var _servis: Dictionary = {} # id de rame → vrai pendant que ses portes sont ouvertes
var _portes_libres: Dictionary = {} # "id#n" → temps où la porte est libre
var _retenues: Dictionary = {} # id de rame → porte déjà retenue à cet arrêt
## Conducteur à pied (pk, x) ; NAN en cabine. Les voyageurs du quai lui laissent une zone
## libre de ZONE_LIBRE m (ils s'écartent, comme des gens qui laissent passer).
var pieton := Vector2(NAN, NAN)
const ZONE_LIBRE := 1.3


func _init(p_geo: GeometriePieton) -> void:
	geo = p_geo


## Peuple la station `z` (quais, voyageurs qui attendent selon l'affluence).
func preparer(z: Dictionary, heure_h: float, jour: int, avec_malvoyant: bool = false, sens_malvoyant: int = 1) -> void:
	agents.clear()
	_servis.clear()
	_portes_libres.clear()
	_retenues.clear()
	malvoyant = null
	station = z
	if z.is_empty():
		station_id = ""
		return
	station_id = str((z["station"] as Dictionary).get("id", ""))
	rng.seed = hash(station_id) + int(heure_h * 10.0)
	affluence = Foule.affluence(station_id, heure_h, jour)
	var demi := float(z["demi_quai"])
	cible_attente = Foule.en_attente(station_id, heure_h, jour)
	# Arrivées continues : le quai se remplit de nouveau en un intervalle entre deux rames.
	_debit_arrivees = float(cible_attente) / Trafic.intervalle_s(heure_h, jour == 6)
	_a_arriver = {}
	for s in [1, -1]:
		if a_un_quai(s):
			_a_arriver[s] = 0.0
			for i in cible_attente:
				_nouveau(s, false)
	if avec_malvoyant:
		malvoyant = PersonneMalvoyante.new()
		var pk_m := float(z["pk"]) + float(sens_malvoyant) * (demi - 7.0) # en tête de quai
		var bord := _bord_du_sens(pk_m, sens_malvoyant)
		var xb2 := float(bord[0])
		var vv2 := float(bord[1])
		var a2 := _agent(pk_m, xb2 - vv2 * 2.2, GeometriePieton.Y_QUAI, "attend", sens_malvoyant)
		a2["malvoyant"] = true
		a2["dir"] = Vector2(0.0, vv2)
		a2["vitesse"] = PersonneMalvoyante.VITESSE
		a2["variante"] = 1
		agents.append(a2)
		malvoyant.agent = a2


## Nouveau voyageur sur le quai de la voie s : posé à sa place d'attente, ou (arrivée) qui
## entre par un bout du quai et va se placer.
func _nouveau(s: int, arrivee: bool) -> void:
	var z := station
	var demi := float(z["demi_quai"])
	var bord := _bord_du_sens(0.0, s)
	var xb := float(bord[0])
	var vv := float(bord[1])
	var recul_max := RECUL_ATTENTE.y
	for q in SectionStation.quais(z, geo.ligne.entraxe):
		if xb >= float((q as Array)[0]) - 0.01 and xb <= float((q as Array)[1]) + 0.01:
			var largeur := absf(float((q as Array)[1]) - float((q as Array)[0]))
			recul_max = minf(RECUL_ATTENTE.y, largeur * (0.45 if ((q as Array)[2] as Array).size() == 2 else 0.8))
	var pk := float(z["pk"]) + rng.randf_range(-demi + 4.0, demi - 4.0)
	var x := xb - vv * rng.randf_range(RECUL_ATTENTE.x, maxf(RECUL_ATTENTE.x + 0.2, recul_max))
	var a := _agent(pk, x, GeometriePieton.Y_QUAI, "attend", s)
	a["dir"] = Vector2(0.0, vv) # regard vers la voie
	if arrivee:
		var bout := float(z["pk"]) + (demi - 2.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		a["cible"] = Vector2(pk, x)
		a["pk"] = bout
		a["etat"] = "arrive"
	agents.append(a)


func _arrivees(dt: float) -> void:
	for s in _a_arriver.keys():
		var n := 0
		for a in agents:
			if int(a["sens"]) == s and (a["etat"] == "attend" or a["etat"] == "arrive"):
				n += 1
		if n >= cible_attente or agents.size() >= MAX_AGENTS + 100:
			continue
		_a_arriver[s] = float(_a_arriver[s]) + _debit_arrivees * dt
		while float(_a_arriver[s]) >= 1.0:
			_a_arriver[s] = float(_a_arriver[s]) - 1.0
			_nouveau(int(s), true)


func _agent(pk: float, x: float, y: float, etat: String, sens: int) -> Dictionary:
	return {"pk": pk, "x": x, "y": y, "etat": etat, "sens": sens, "train": "", "porte": -1,
		"cible": Vector2(pk, x), "vitesse": V_MARCHE * rng.randf_range(0.85, 1.15),
		"variante": rng.randi() % 4, "attente": 0.0, "cap_x": 0.0, "dpk": 0.0, "malvoyant": false,
		"marche": false, "phase": rng.randf() * TAU, "axe": 0.0, "dir": Vector2(0.0, 1.0)}


## Bord de quai [x, signe vers la voie] le long de la voie du sens s, au pk.
func _bord_du_sens(_pk: float, s: int) -> Array:
	for q in SectionStation.quais(station, geo.ligne.entraxe):
		for b in (q as Array)[2]:
			var xb := float((b as Array)[0])
			var vv := float((b as Array)[1])
			if (1 if xb + vv * 0.5 > 0.0 else -1) == s:
				return [xb, vv]
	return [float(s) * 3.0, -float(s)]


## x d'un point du quai le long de la voie du sens s, à `recul` m derrière le bord.
func _x_quai(s: int, recul: float) -> float:
	var b := _bord_du_sens(0.0, s)
	return float(b[0]) - float(b[1]) * recul


## Vrai si la voie du sens s longe un quai de cette station.
func a_un_quai(s: int) -> bool:
	if station.is_empty():
		return false
	for q in SectionStation.quais(station, geo.ligne.entraxe):
		for b in (q as Array)[2]:
			var xb := float((b as Array)[0])
			if (1 if xb + float((b as Array)[1]) * 0.5 > 0.0 else -1) == s:
				return true
	return false


# ---------- Pas de simulation ----------

func avancer(dt: float, rames: Array) -> void:
	temps += dt
	if station.is_empty():
		return
	var pk0 := float(station["pk"])
	var demi := float(station["demi_quai"])
	for r in rames:
		var t: Dictionary = r
		var id := str(t["id"])
		var le_long := absf(float(t["pk_tete"]) - float(t["sens"]) * float(t["longueur"]) * 0.5 - pk0) < demi
		var ouvert := bool(t["ouvert"]) and le_long and a_un_quai(int(t["sens"]))
		if ouvert and not _servis.has(id):
			_servis[id] = true
			_ouverture(t)
		elif not ouvert and _servis.has(id):
			_servis.erase(id)
			_fermeture(t)
		if ouvert:
			_appeler(t)
	_arrivees(dt)
	for a in agents:
		_bouger(a, dt, rames)
		_laisser_passer(a)
	agents = agents.filter(func(a: Dictionary) -> bool: return a["etat"] != "parti" and a["etat"] != "a_bord")
	if malvoyant != null:
		malvoyant.avancer(dt)


## Portes ouvertes : les voyageurs de la rame descendent (porte par porte).
func _ouverture(t: Dictionary) -> void:
	_retenues.erase(str(t["id"]))
	var term := bool(t.get("terminus", false))
	var n := Foule.descendants(station_id, float(t.get("heure_h", 12.0)), int(t.get("jour", 0)), term)
	n = mini(n, MAX_AGENTS - agents.size())
	var portes := _portes(t)
	for i in n:
		var p: int = rng.randi() % portes.size()
		var pp: Vector2 = portes[p]
		var x_in := pp.y + _cote_quai(t) * (EmpriseRame.DEMI_CAISSE - 0.7) # dans la voiture, devant la porte
		var a := _agent(pp.x + rng.randf_range(-0.3, 0.3), x_in, GeometriePieton.Y_PLANCHER, "descend", int(t["sens"]))
		a["train"] = str(t["id"])
		a["porte"] = p
		a["attente"] = float(i / portes.size()) * Foule.DEBIT_PORTE + rng.randf_range(0.0, 0.6)
		a["cible"] = Vector2(a["pk"], _x_quai(int(t["sens"]), 2.2))
		agents.append(a)


## Portes refermées : ceux qui allaient monter attendent la suivante ; ceux qui franchissaient
## la porte finissent de monter (la porte a été retenue) ; la personne malvoyante pas encore
## montée recule : c'est une faute du conducteur.
func _fermeture(t: Dictionary) -> void:
	var id := str(t["id"])
	for a in agents:
		if a["train"] != id:
			continue
		match str(a["etat"]):
			"vers_porte", "file":
				if a["malvoyant"]:
					_malvoyant_recule(a, id)
				elif a["etat"] == "file" and not _retenues.has(id) and rng.randf() < CHANCE_RETENUE:
					# Le retardataire qui attendait à la porte la retient et se glisse à bord.
					_retenues[id] = true
					a["etat"] = "a_bord"
					porte_retenue.emit(id, _voiture(t, int(a["porte"])))
				else:
					a["etat"] = "attend"
					a["train"] = ""
					a["marche"] = false
			"seuil":
				if a["malvoyant"]:
					_malvoyant_recule(a, id)
				else:
					a["etat"] = "a_bord"
			"descend":
				a["etat"] = "parti" # resté à bord (descendra plus loin)


func _malvoyant_recule(a: Dictionary, id: String) -> void:
	a["etat"] = "attend"
	a["train"] = ""
	a["marche"] = false
	a["y"] = GeometriePieton.Y_QUAI
	var bord := _bord_du_sens(float(a["pk"]), int(a["sens"]))
	a["x"] = float(bord[0]) - float(bord[1]) * 1.5
	if malvoyant != null:
		malvoyant.sur_fermeture_trop_tot()
	fermeture_sur_malvoyant.emit(id)


## Pendant que les portes sont ouvertes : les voyageurs du quai de cette voie vont aux portes
## (après la descente), sauf si la rame ne prend plus de voyageurs.
func _appeler(t: Dictionary) -> void:
	if not bool(t.get("prend", true)):
		return
	var id := str(t["id"])
	var s := int(t["sens"])
	var portes := _portes(t)
	for a in agents:
		if a["etat"] != "attend" or int(a["sens"]) != s:
			continue
		if a["malvoyant"] and malvoyant != null and not malvoyant.peut_partir():
			continue
		var meilleur := -1
		var dmin := INF
		for i in portes.size():
			var d := absf((portes[i] as Vector2).x - float(a["pk"]))
			if d < dmin:
				dmin = d
				meilleur = i
		if meilleur < 0 or dmin > 30.0:
			continue
		var pp: Vector2 = portes[meilleur]
		a["etat"] = "vers_porte"
		a["train"] = id
		a["porte"] = meilleur
		a["axe"] = pp.y
		a["cible"] = Vector2(pp.x + rng.randf_range(-0.4, 0.4), _x_quai(s, AVANT_PORTE if not a["malvoyant"] else 0.7))
		a["attente"] = rng.randf_range(0.3, 2.0) if not a["malvoyant"] else 0.0
		a["marche"] = true
		if a["malvoyant"] and malvoyant != null:
			malvoyant.depart_vers_porte(_voiture(t, meilleur))


func _bouger(a: Dictionary, dt: float, rames: Array) -> void:
	if float(a["attente"]) > 0.0:
		a["attente"] = float(a["attente"]) - dt
		return
	var t := _rame(rames, str(a["train"]))
	match str(a["etat"]):
		"descend":
			# De l'intérieur vers le quai, perpendiculairement à la rame, puis vers une sortie.
			if _aller(a, a["cible"], dt):
				a["y"] = GeometriePieton.Y_QUAI
				a["etat"] = "sort"
				var demi := float(station["demi_quai"])
				var fin := float(station["pk"]) + (demi if rng.randf() < 0.5 else -demi) * rng.randf_range(0.2, 0.95)
				a["cible"] = Vector2(fin, _x_quai(int(a["sens"]), rng.randf_range(2.5, 3.6)))
				a["train"] = ""
			elif geo.sol(float(a["pk"]), float(a["x"]))["type"] != "voie":
				a["y"] = GeometriePieton.Y_QUAI
		"sort":
			if _aller(a, a["cible"], dt):
				a["etat"] = "parti"
		"arrive":
			if _aller(a, a["cible"], dt):
				a["etat"] = "attend"
				var b := _bord_du_sens(0.0, int(a["sens"]))
				a["dir"] = Vector2(0.0, float(b[1]))
		"vers_porte":
			if _aller(a, a["cible"], dt):
				a["etat"] = "file"
				a["marche"] = false
		"file":
			var cle := "%s#%d" % [a["train"], a["porte"]]
			# Les descendants passent d'abord : on attend que la porte soit libre.
			if _descendants_a_la_porte(str(a["train"]), int(a["porte"])) or temps < float(_portes_libres.get(cle, 0.0)):
				return
			if a["malvoyant"] and malvoyant != null:
				if not malvoyant.porte_trouvee(dt):
					return
			_portes_libres[cle] = temps + (PersonneMalvoyante.DUREE_MONTEE if a["malvoyant"] else Foule.DEBIT_PORTE * (1.0 + affluence))
			a["etat"] = "seuil"
			a["marche"] = true
			var c2 := _cote_quai(t) if not t.is_empty() else 1.0
			a["cible"] = Vector2(float(a["pk"]), float(a["axe"]) + c2 * 0.2) # dans la voiture
			if a["malvoyant"]:
				a["vitesse"] = 1.9 / PersonneMalvoyante.DUREE_MONTEE
		"seuil":
			if _aller(a, a["cible"], dt):
				a["etat"] = "a_bord"
				if a["malvoyant"]:
					if malvoyant != null:
						malvoyant.sur_montee()
					malvoyant_monte.emit(str(a["train"]), _voiture(t, int(a["porte"])) if not t.is_empty() else 1)
			elif absf(float(a["x"]) - float(a["axe"])) < EmpriseRame.DEMI_CAISSE:
				a["y"] = GeometriePieton.Y_PLANCHER


## Écarte le voyageur `a` de la zone libre autour du conducteur à pied (sur le quai seulement :
## jamais poussé vers la voie ; ceux qui montent ou descendent d'une rame ne sont pas gênés).
func _laisser_passer(a: Dictionary) -> void:
	if is_nan(pieton.x) or not (str(a["etat"]) in ["attend", "arrive", "sort", "vers_porte", "file"]):
		return
	var p := Vector2(float(a["pk"]), float(a["x"]))
	var d := p - pieton
	var l := d.length()
	if l >= ZONE_LIBRE:
		return
	var dirn := d / l if l > 0.01 else Vector2(1.0, 0.0)
	var cible := pieton + dirn * ZONE_LIBRE
	if geo.sol(cible.x, cible.y)["type"] == "voie" or geo.bloque_par_mur(cible.x, cible.y, 0.25):
		# Le long du quai plutôt que vers le bord ou le mur.
		cible = Vector2(pieton.x + (ZONE_LIBRE if d.x >= 0.0 else -ZONE_LIBRE), p.y)
		if geo.sol(cible.x, cible.y)["type"] == "voie":
			return
	a["pk"] = cible.x
	a["x"] = cible.y
	if a["etat"] == "attend":
		a["cible"] = cible


func _descendants_a_la_porte(id: String, porte: int) -> bool:
	for b in agents:
		if b["etat"] == "descend" and b["train"] == id and int(b["porte"]) == porte:
			return true
	return false


## Va vers `cible` (pk, x) ; vrai à l'arrivée.
func _aller(a: Dictionary, cible: Vector2, dt: float) -> bool:
	var p := Vector2(float(a["pk"]), float(a["x"]))
	var d := cible - p
	var pas := float(a["vitesse"]) * dt
	a["marche"] = true
	if d.length() <= pas:
		a["pk"] = cible.x
		a["x"] = cible.y
		a["marche"] = false
		return true
	var v := d.normalized() * pas
	a["pk"] = p.x + v.x
	a["x"] = p.y + v.y
	a["dpk"] = v.x
	a["dir"] = v.normalized()
	a["phase"] = float(a["phase"]) + pas / 0.7 * PI
	return false


func _rame(rames: Array, id: String) -> Dictionary:
	if id == "":
		return {}
	for r in rames:
		if str((r as Dictionary)["id"]) == id:
			return r
	return {}


## Milieux des portes (pk, x de l'axe de la voie) de la rame, de la tête à la queue.
func _portes(t: Dictionary) -> Array:
	var liste: Array = []
	var s := int(t["sens"])
	var tete := float(t["pk_tete"])
	for i in EmpriseRame.NB_VOITURES:
		for z in EmpriseRame.PORTES_Z:
			var u := float(i) * EmpriseRame.PAS_VOITURE + EmpriseRame.LONG_CAISSE * 0.5 + z
			var pk := tete - float(s) * u
			liste.append(Vector2(pk, float(s) * (geo.ligne.entraxe * 0.5 + geo.plan.ecart(pk))))
	return liste


func _voiture(_t: Dictionary, porte: int) -> int:
	return clampi(porte / EmpriseRame.PORTES_Z.size() + 1, 1, EmpriseRame.NB_VOITURES)


## Côté x du quai par rapport à l'axe de la voie de la rame (+1 / -1).
func _cote_quai(t: Dictionary) -> float:
	var bord := _bord_du_sens(float(t["pk_tete"]), int(t["sens"]))
	return -float(bord[1])


# ---------- Lecture ----------

## Voyageurs encore en train de descendre ou de monter dans la rame `id`.
func restants(id: String) -> int:
	var n := 0
	for a in agents:
		if a["train"] == id and a["etat"] in ["descend", "vers_porte", "file", "seuil"]:
			n += 1
	return n


func en_attente() -> int:
	var n := 0
	for a in agents:
		if a["etat"] == "attend":
			n += 1
	return n
