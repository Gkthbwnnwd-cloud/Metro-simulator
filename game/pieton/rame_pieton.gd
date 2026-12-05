class_name RamePieton
extends Node3D
## La rame du joueur vue à pied (5 voitures MP89CC), montrée seulement hors de la cabine :
## caisse blanche à bandeau vert (sans logo), portes (ouvertes : baie libre bordée de
## jaune lumineux, bien visible), intérieur simple éclairé : plancher, plafond lumineux,
## sièges bleus, barres jaunes, voyageurs immobiles, cloisons des cabines avec leur porte.
## Géométrie pour le shader commun (MaillageMonde) ; maillages partagés par variante.

const LZ := RameExterieure.LONG_CAISSE * 0.5
const Y_BAS := RameExterieure.Y_BAS
const Y_TOIT := RameExterieure.Y_TOIT
const Y_SOL := GeometriePieton.Y_PLANCHER
const Y_PLAFOND := 2.9
const Y_HAUT_PORTE := 2.95

const C_CAISSE := RameExterieure.C_CAISSE
const C_VERT := RameExterieure.C_VERT
const C_BAS := RameExterieure.C_BAS
const C_VITRE := RameExterieure.C_VITRE
const C_PORTE := RameExterieure.C_PORTE
const C_INT := Color(0.86, 0.87, 0.85, 0.0) # parois intérieures
const C_PLANCHER := Color(0.25, 0.26, 0.27, 0.0)
const C_PLAFOND := Color(0.9, 0.9, 0.88, 0.0)
const C_LUMIERE := Color(1.0, 0.98, 0.92, 1.0) # EMISSIF
const C_JAUNE := Color(1.0, 0.82, 0.0, 1.0) # EMISSIF : bords de baie, barres (repères)
const C_SIEGE := Color(0.12, 0.25, 0.6, 0.0)
const C_CLOISON := Color(0.3, 0.32, 0.33, 0.5)
const HABITS: Array[Color] = [Color(0.55, 0.15, 0.12, 0.0), Color(0.15, 0.2, 0.35, 0.0),
	Color(0.4, 0.4, 0.38, 0.0), Color(0.2, 0.35, 0.2, 0.0), Color(0.5, 0.42, 0.2, 0.0)]
const PEAU := Color(0.75, 0.58, 0.45, 0.0)

static var _maillages: Dictionary = {}

var _voitures: Array[MeshInstance3D] = []
var _types: Array[String] = []


func _init() -> void:
	name = "RamePieton"
	for i in EmpriseRame.NB_VOITURES:
		_types.append("tete" if i == 0 else ("queue" if i == EmpriseRame.NB_VOITURES - 1 else "milieu"))
		var v := MeshInstance3D.new()
		v.material_override = EclairageMonde.materiau()
		add_child(v)
		_voitures.append(v)


## Cache la voiture de tête (la caméra est encore dans la cabine, transition cabine ↔ quai).
## `arriere` : la cabine de queue (retour par la cabine arrière).
func cacher_tete(oui: bool, arriere: bool = false) -> void:
	for i in _voitures.size():
		_voitures[i].visible = not (oui and i == (_voitures.size() - 1 if arriere else 0))


## Place les voitures d'après l'emprise (tête, sens, portes ouvertes).
func placer(r: EmpriseRame) -> void:
	var ouvert_local := r.cote_ouvert * r.sens # côté ouvert dans le repère de la caisse
	for i in EmpriseRame.NB_VOITURES:
		var pk := r.pk_tete - float(r.sens) * (i * EmpriseRame.PAS_VOITURE + LZ)
		_voitures[i].transform = r.plan.ligne.transform_voie(pk, r.sens, r.x_rame(pk) * float(r.sens) - r.plan.ligne.entraxe * 0.5)
		var amb := RameExterieure.ambiance_rame(r.plan.ambiance(pk))
		_voitures[i].mesh = maillage(_types[i], ouvert_local, amb, i)


static func maillage(type: String, ouvert: int, amb: float, graine: int) -> ArrayMesh:
	var cle := "%s_%d_%d_%d" % [type, ouvert, roundi(amb * 4.0), graine]
	if not _maillages.has(cle):
		var m := MaillageMonde.new()
		for s in [-1, 1]:
			_flanc(m, float(s), s == ouvert, amb)
		_salle(m, type, amb)
		_voyageurs(m, graine)
		_maillages[cle] = m.vers_mesh()
	return _maillages[cle]


## Un flanc (côté s du repère de caisse) : bandes extérieures et paroi intérieure, coupées
## aux portes ; porte ouverte = baie libre entre le plancher et le haut de porte.
static func _flanc(m: MaillageMonde, s: float, ouvert: bool, amb: float) -> void:
	var coupes: Array[float] = [-LZ]
	for z in EmpriseRame.PORTES_Z:
		coupes.append(z - EmpriseRame.DEMI_PORTE)
		coupes.append(z + EmpriseRame.DEMI_PORTE)
	coupes.append(LZ)
	for k in coupes.size() - 1:
		var z0 := coupes[k]
		var z1 := coupes[k + 1]
		var porte := k % 2 == 1
		var bandes: Array = []
		if not porte:
			bandes = [[Y_BAS, 0.95, C_BAS], [0.95, 1.0, C_CAISSE], [1.0, 1.3, C_VERT], [1.3, 1.6, C_CAISSE],
				[1.6, 2.45, RameExterieure.C_VITRE_SALLE], [2.45, Y_TOIT, C_CAISSE]]
		elif ouvert:
			bandes = [[Y_BAS, Y_SOL, C_BAS], [Y_HAUT_PORTE, Y_TOIT, C_CAISSE]]
			for zb in [z0, z1]:
				_plaque(m, s * (EmpriseRame.DEMI_CAISSE + 0.01), float(zb), float(zb), Y_SOL, Y_HAUT_PORTE, C_JAUNE, amb, 0.06)
		else:
			bandes = [[Y_BAS, Y_SOL, C_BAS], [Y_SOL, 1.85, C_PORTE], [1.85, 2.45, RameExterieure.C_VITRE_SALLE],
				[2.45, Y_HAUT_PORTE, C_PORTE], [Y_HAUT_PORTE, Y_TOIT, C_CAISSE]]
		for b in bandes:
			var ba: Array = b
			_plaque(m, s * EmpriseRame.DEMI_CAISSE, z0, z1, ba[0], ba[1], ba[2], amb)
			var c_int: Color = ba[2]
			if c_int == RameExterieure.C_VITRE_SALLE:
				c_int = C_VITRE # vue de l'intérieur : la vitre donne sur le tunnel ou le quai
			elif c_int != C_VITRE and c_int != C_PORTE:
				c_int = C_INT
			if float(ba[1]) > Y_SOL and float(ba[0]) < Y_PLAFOND:
				_plaque(m, s * (EmpriseRame.DEMI_CAISSE - 0.05), z0, z1, maxf(ba[0], Y_SOL), minf(ba[1], Y_PLAFOND), c_int, 1.0)


## Plaque verticale à x constant, de z0 à z1 et de y0 à y1 (bande mince si z0 == z1).
static func _plaque(m: MaillageMonde, x: float, z0: float, z1: float, y0: float, y1: float, c: Color,
		amb: float, largeur: float = 0.0) -> void:
	if z0 == z1:
		z0 -= largeur * 0.5
		z1 += largeur * 0.5
	var n := Vector3(signf(x), 0.0, 0.0)
	var emi := 1.0 if c.a >= 1.0 else (RameExterieure.EMI_SALLE if c == RameExterieure.C_VITRE_SALLE else 0.0)
	m.quad(Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0), n, c, amb, emi)


## Plancher, plafond lumineux, toit, bouts, cloisons de cabine, sièges, barres.
static func _salle(m: MaillageMonde, type: String, amb: float) -> void:
	var di := EmpriseRame.DEMI_CAISSE - 0.05
	m.quad(Vector3(-di, Y_SOL, -LZ), Vector3(di, Y_SOL, -LZ), Vector3(di, Y_SOL, LZ), Vector3(-di, Y_SOL, LZ),
			Vector3.UP, C_PLANCHER, 1.0, 0.0)
	m.quad(Vector3(-di, Y_PLAFOND, -LZ), Vector3(di, Y_PLAFOND, -LZ), Vector3(di, Y_PLAFOND, LZ),
			Vector3(-di, Y_PLAFOND, LZ), Vector3.DOWN, C_PLAFOND, 1.0, 0.0)
	m.boite(Transform3D(Basis(), Vector3(0.0, Y_PLAFOND - 0.01, 0.0)), Vector3(0.12, 0.01, LZ - 0.3), C_LUMIERE, 1.0, 1.0)
	m.boite(Transform3D(Basis(), Vector3(0.0, Y_TOIT + 0.02, 0.0)), Vector3(EmpriseRame.DEMI_CAISSE, 0.03, LZ),
			RameExterieure.C_TOIT, amb, 0.0)
	for bout in [-1.0, 1.0]:
		var b: float = bout
		var cabine := (type == "tete" and b < 0.0) or (type == "queue" and b > 0.0)
		if cabine:
			# Face de bout (pare-brise sombre, feux) et cloison de cabine avec sa porte.
			m.boite(Transform3D(Basis(), Vector3(0.0, (Y_BAS + Y_TOIT) * 0.5, b * LZ)),
					Vector3(EmpriseRame.DEMI_CAISSE, (Y_TOIT - Y_BAS) * 0.5, 0.02), C_CAISSE, amb, 0.0)
			m.panneau(Transform3D(Basis(), Vector3(0.0, 2.15, b * (LZ + 0.03))),
					Vector2(0.95, 0.45), RameExterieure.C_VITRE, amb, 0.0)
			var zc := b * (LZ - EmpriseRame.LONG_CABINE)
			for s in [-1.0, 1.0]:
				m.boite(Transform3D(Basis(), Vector3(float(s) * 0.75, (Y_SOL + Y_PLAFOND) * 0.5, zc)),
						Vector3(0.38, (Y_PLAFOND - Y_SOL) * 0.5, 0.03), C_CLOISON, 1.0, 0.0)
			m.boite(Transform3D(Basis(), Vector3(0.0, 1.95, zc)), Vector3(0.37, 0.95, 0.025), C_PORTE, 1.0, 0.0)
			m.boite(Transform3D(Basis(), Vector3(0.0, 2.95, zc)), Vector3(0.4, 0.04, 0.035), C_JAUNE, 1.0, 1.0)
	_sieges_et_barres(m, type)


static func _sieges_et_barres(m: MaillageMonde, type: String) -> void:
	var baies: Array[float] = [-2.35, 2.35]
	if type != "tete":
		baies.append(-6.2)
	if type != "queue":
		baies.append(6.2)
	for c in baies:
		for s in [-1.0, 1.0]:
			var x := float(s) * 0.72
			for f in [-1.0, 1.0]:
				var z := c + float(f) * 0.62
				m.boite(Transform3D(Basis(), Vector3(x, 1.43, z)), Vector3(0.42, 0.05, 0.24), C_SIEGE, 1.0, 0.0)
				m.boite(Transform3D(Basis(), Vector3(x, 1.75, z + float(f) * 0.24)), Vector3(0.42, 0.32, 0.04), C_SIEGE, 1.0, 0.0)
	for z in EmpriseRame.PORTES_Z:
		for s in [-1.0, 1.0]:
			var p := Vector3(float(s) * 0.42, (Y_SOL + Y_PLAFOND) * 0.5, z)
			m.boite(Transform3D(Basis(), p), Vector3(0.025, (Y_PLAFOND - Y_SOL) * 0.5, 0.025), C_JAUNE, 1.0, 0.6)
	for s in [-1.0, 1.0]:
		m.boite(Transform3D(Basis(), Vector3(float(s) * 0.62, 2.62, 0.0)), Vector3(0.02, 0.02, LZ - 1.5), C_JAUNE, 1.0, 0.6)


## Voyageurs immobiles (assis sur quelques sièges, un ou deux debout), selon la graine.
static func _voyageurs(m: MaillageMonde, graine: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (graine + 1)
	for k in 5:
		var z := [-2.97, -1.73, 1.73, 2.97][rng.randi() % 4] as float
		var x := 0.72 * (1.0 if rng.randf() < 0.5 else -1.0)
		var habit := HABITS[rng.randi() % HABITS.size()]
		m.boite(Transform3D(Basis(), Vector3(x, 1.78, z)), Vector3(0.2, 0.3, 0.13), habit, 1.0, 0.0)
		m.boite(Transform3D(Basis(), Vector3(x, 2.2, z)), Vector3(0.1, 0.12, 0.1), PEAU, 1.0, 0.0)
	if graine % 2 == 1:
		var zd := 2.35
		m.boite(Transform3D(Basis(), Vector3(0.0, 1.85, zd)), Vector3(0.2, 0.55, 0.13), HABITS[graine % HABITS.size()], 1.0, 0.0)
		m.boite(Transform3D(Basis(), Vector3(0.0, 2.52, zd)), Vector3(0.1, 0.12, 0.1), PEAU, 1.0, 0.0)
