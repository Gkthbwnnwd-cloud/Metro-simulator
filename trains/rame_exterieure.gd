class_name RameExterieure
extends Node3D
## Rame MP89 de 5 voitures vue de l'extérieur (rames du trafic), simplifiée, en deux
## livrées vues sur la ligne 6 (vidéos du joueur à Quai de la Gare, décembre 2026), sans
## aucun logo : « vert » (caisse blanche, bandeau vert, bas de caisse sombre) et « idfm »
## (caisse blanche, bas gris clair, bandeau bleu ciel sous le toit, filet bleu près des portes),
## vitres, 3 portes par face et par voiture, phares blancs à l'avant, feux rouges bien
## visibles à l'arrière (avec halo), contour lumineux optionnel (réglage contour_trains).
## Géométrie encodée pour le shader commun (docs/contrats/rendu.md) ; maillages partagés
## entre toutes les rames (un par type de voiture et par ambiance : tunnel, station, air libre).
## Chaque voiture suit la voie : placée par ligne.transform_voie(pk, sens) en son milieu.
## Portes animées (côté quai, ouverture 0..1 donnée par RameTrafic : intérieur éclairé
## visible, vantaux écartés), rame hors service (girouette « HORS SERVICE » orange à
## l'avant et à l'arrière, intérieur éteint) et train de travaux (deux locotracteurs jaunes,
## trois wagons plats chargés, gyrophares orange à 1 Hz, sous la limite de 3 Hz de la charte).

const NB_VOITURES := 5
const PAS_VOITURE := 15.08 # m (75,4 m / 5)
const LONG_CAISSE := 14.7
const DEMI_LARGEUR := 1.2
const Y_BAS := 0.45
const Y_TOIT := 3.4
const MILIEU := 2 # voiture du milieu (son spatial)

const C_CAISSE := Color(0.92, 0.93, 0.92, 0.0)
const C_VERT := Color(0.0, 0.52, 0.42, 0.0)
const C_BAS := Color(0.2, 0.21, 0.21, 0.0) # jupe gris anthracite (pas noire : lisible à pied)
const C_TOIT := Color(0.62, 0.64, 0.64, 0.5)
const C_VITRE := Color(0.05, 0.07, 0.09, 0.0)
## Baies latérales d'une rame en service : salle éclairée vue à travers la vitre (tubes
## blancs, parois claires), au lieu d'une bande noire. Couleur + émission propre (EMI_SALLE) :
## visibles de jour comme de nuit, dans le tunnel comme à quai.
const C_VITRE_SALLE := Color(0.5, 0.53, 0.5, 0.0)
const EMI_SALLE := 0.45
## Noms utilisés par les tests de couleurs : mêmes valeurs (une seule teinte de baie éclairée).
const C_VITRE_ECLAIREE := C_VITRE_SALLE
const EMI_VITRE := EMI_SALLE
const C_PORTE := Color(0.32, 0.5, 0.46, 0.0)
const C_PHARE := Color(1.0, 0.97, 0.88, 1.0)
const C_FEU_ROUGE := Color(1.0, 0.08, 0.05, 1.0)
const C_CONTOUR := Color(1.0, 0.85, 0.2, 1.0)
# Livrée « idfm » (rames rénovées) : couleurs relevées sur les vidéos du joueur.
const C_BLEU_CIEL := Color(0.36, 0.6, 0.88, 0.0)
const C_GRIS_BAS := Color(0.7, 0.72, 0.73, 0.0)
const C_CADRE := Color(0.08, 0.09, 0.1, 0.0)
const C_SOUFFLET := Color(0.06, 0.06, 0.07, 0.0)
const LIVREES: Array[String] = ["vert", "idfm"]
# Portes ouvertes et types particuliers.
const C_INTERIEUR := Color(0.86, 0.82, 0.68, 0.0) # intérieur éclairé vu par la porte ouverte
const C_INTERIEUR_ETEINT := Color(0.06, 0.06, 0.07, 0.0)
const C_JAUNE_TRAVAUX := Color(0.95, 0.72, 0.05, 0.0)
const C_NOIR := Color(0.03, 0.03, 0.03, 0.0)
const C_PLATEAU := Color(0.28, 0.27, 0.25, 0.5)
const C_CHARGE := Color(0.45, 0.43, 0.4, 0.5)
const C_GYRO := Color(1.0, 0.45, 0.0, 1.0)
const C_GIROUETTE := Color(1.0, 0.55, 0.0)
const PAS_OUVERTURE := 4 # maillages de portes : ouverture 1/4, 2/4, 3/4, 4/4
const PORTES_Z: Array[float] = [-4.7, 0.0, 4.7]
const GYRO_HZ := 1.0 # clignotement du gyrophare (charte : < 3 Hz)

const AMB_PLEIN_AIR := 2.0
const SUFFIXE_ETEINT := "_eteint" # type de voiture d'une rame hors service (intérieur éteint)

static var _maillages: Dictionary = {}

var contour := false:
	set(v):
		contour = v
		for c in _contours:
			c.visible = v
var lecteur_son: AudioStreamPlayer3D = null
var _voitures: Array[MeshInstance3D] = []
var _halos: Array[MeshInstance3D] = []
var _contours: Array[MeshInstance3D] = []
var _types: Array[String] = []
var livree := "vert"
## « voyageurs », « hors_service » ou « travaux » (RameTrafic.type).
var type_rame := "voyageurs"
var _portes: Array[MeshInstance3D] = [] # une par voiture : ouvertures côté quai
var _ouverture := 0.0
var _cote := "droite"
var _girouettes: Array[Label3D] = []
var _gyros: Array[Node3D] = []
var _t_gyro := 0.0


## livree : « vert » ou « idfm » (voir LIVREES) ; type : voir type_rame.
func _init(p_livree: String = "vert", p_type: String = "voyageurs") -> void:
	name = "RameExterieure"
	livree = p_livree if LIVREES.has(p_livree) else "vert"
	type_rame = p_type
	for i in NB_VOITURES:
		var t := "tete" if i == 0 else ("queue" if i == NB_VOITURES - 1 else "milieu")
		if type_rame == "travaux":
			t = "loco_tete" if i == 0 else ("loco_queue" if i == NB_VOITURES - 1 else "wagon")
		elif type_rame == "hors_service":
			t += SUFFIXE_ETEINT
		_types.append(t)
		var v := MeshInstance3D.new()
		v.material_override = EclairageMonde.materiau()
		v.mesh = maillage(t, 0.0, livree)
		add_child(v)
		_voitures.append(v)
		var c := MeshInstance3D.new()
		c.mesh = maillage("contour", 0.0)
		c.material_override = EclairageMonde.materiau()
		c.visible = contour
		v.add_child(c)
		_contours.append(c)
		var bout := "tete" if i == 0 else ("queue" if i == NB_VOITURES - 1 else "")
		if bout != "":
			var h := MeshInstance3D.new()
			h.mesh = maillage("halo_" + bout, 0.0)
			h.material_override = Signaux.materiau_halo()
			v.add_child(h)
			_halos.append(h)
		var p := MeshInstance3D.new()
		p.name = "Portes"
		p.material_override = EclairageMonde.materiau()
		p.visible = false
		v.add_child(p)
		_portes.append(p)
		if type_rame == "hors_service" and bout != "":
			_girouettes.append(_girouette(v, -1.0 if bout == "tete" else 1.0))
		if type_rame == "travaux" and bout != "":
			_gyros.append(_gyrophare(v))
	set_process(type_rame == "travaux")


## Girouette « HORS SERVICE » au-dessus du pare-brise (bout = -1 : avant, +1 : arrière).
func _girouette(v: Node3D, bout: float) -> Label3D:
	var l := Label3D.new()
	l.name = "Girouette"
	l.text = "HORS SERVICE"
	l.font_size = 64
	l.pixel_size = 0.0036
	l.modulate = C_GIROUETTE
	l.outline_modulate = Color.BLACK
	l.outline_size = 10
	l.position = Vector3(0.0, 2.85, bout * (LONG_CAISSE * 0.5 + 0.03))
	l.rotation.y = PI if bout < 0.0 else 0.0 # lisible face à la rame
	v.add_child(l)
	return l


## Gyrophare orange sur le toit du locotracteur (feu + halo, clignote à GYRO_HZ).
func _gyrophare(v: Node3D) -> Node3D:
	var n := MeshInstance3D.new()
	n.name = "Gyrophare"
	n.mesh = maillage("gyro", 0.0)
	n.material_override = Signaux.materiau_halo()
	v.add_child(n)
	return n


func _process(delta: float) -> void:
	if _gyros.is_empty():
		return
	_t_gyro += delta
	var allume := fmod(_t_gyro * GYRO_HZ, 1.0) < 0.5
	for g in _gyros:
		g.visible = allume


## Portes côté quai : ouverture 0 (fermées) … 1 (grandes ouvertes), côté « droite » ou
## « gauche » dans le sens de marche (RameTrafic.ouverture_portes / cote_portes).
func regler_portes(ouverture: float, cote: String) -> void:
	_ouverture = clampf(ouverture, 0.0, 1.0)
	_cote = cote


## Pas d'ouverture affiché (0 : portes fermées, 1..PAS_OUVERTURE).
static func pas_ouverture(ouverture: float) -> int:
	return clampi(int(ceil(ouverture * PAS_OUVERTURE - 0.001)), 0, PAS_OUVERTURE)


## Nombre de girouettes et de gyrophares (tests).
func nb_girouettes() -> int:
	return _girouettes.size()


func nb_gyrophares() -> int:
	return _gyros.size()


func portes_visibles() -> bool:
	return _portes.any(func(p): return p.visible)


## Place les 5 voitures : tête à pk_tete, rame tournée dans le sens de marche.
## plan (facultatif) : écart des voies au quai central et ambiance lumineuse.
func placer(ligne: LineData, pk_tete: float, sens: int, plan: PlanLigne = null) -> void:
	for i in NB_VOITURES:
		var pk := pk_tete - float(sens) * (i * PAS_VOITURE + LONG_CAISSE * 0.5)
		var ecart := plan.ecart(pk) if plan != null else 0.0
		_voitures[i].transform = ligne.transform_voie(pk, sens, ecart)
		var amb := plan.ambiance(pk) if plan != null else (2.0 if ligne.air_libre(pk) else 0.0)
		var a := ambiance_maillage(amb)
		_voitures[i].mesh = maillage(_types[i], a, livree, type_rame != "hors_service")
		var pas := pas_ouverture(_ouverture) if type_rame == "voyageurs" else 0
		_portes[i].visible = pas > 0
		if pas > 0:
			_portes[i].mesh = maillage("portes_%d_%s" % [pas, _cote], a, livree)


## Ambiance des maillages d'une voiture : arrondie (0 tunnel, 1 station, 2 air libre) pour
## partager les maillages, sauf sous un abri (verrière, marquise : 2 → 3) où elle est gardée au
## quart près : la rame à quai d'une station aérienne est éclairée par la station la nuit
## (avant : arrondie à 2, plein air, la rame sortait noire sur le quai de nuit).
static func ambiance_rame(amb: float) -> float:
	if amb > AMB_PLEIN_AIR + 0.05:
		return clampf(snappedf(amb, 0.25), AMB_PLEIN_AIR, 3.0)
	return roundf(clampf(amb, 0.0, AMB_PLEIN_AIR))


## Position du milieu de la rame (son spatial).
func centre() -> Vector3:
	return _voitures[MILIEU].global_position if is_inside_tree() else _voitures[MILIEU].position


## Ambiance du maillage d'une voiture d'après celle du plan (PlanLigne.ambiance) : par quarts,
## SANS perdre l'abri éclairé des stations aériennes (2 → 3). Arrondir à 0 / 1 / 2 rendait
## noires, la nuit, les faces des rames à Corvisart ou à Quai de la Gare (abri perdu) et
## sombres celles qui sortent d'un portail (lumière du jour perdue).
static func ambiance_maillage(amb: float) -> float:
	return ambiance_rame(amb)


## Maillage partagé d'un type de voiture (tete, milieu, queue, contour, halo_tete, halo_queue).
## `salle_eclairee` : baies latérales éclairées (faux : rame hors service, salle éteinte).
static func maillage(type: String, amb: float, p_livree: String = "vert", salle_eclairee: bool = true) -> ArrayMesh:
	var cle := "%s_%d_%s_%s" % [type, roundi(amb * 4.0), p_livree, "e" if salle_eclairee else "n"]
	if not _maillages.has(cle):
		var m := MaillageMonde.new()
		match type:
			"contour":
				_contour(m)
			"halo_tete":
				_halo(m, -1.0, C_PHARE, 0.75)
			"halo_queue":
				_halo(m, 1.0, C_FEU_ROUGE, 0.7)
			"gyro":
				_halo_point(m, Vector3(0.0, 2.35, 0.0), C_GYRO, 0.35)
			"loco_tete", "loco_queue", "wagon":
				_travaux(m, type, amb)
			_:
				if type.begins_with("portes_"):
					var morceaux := type.split("_")
					_portes_ouvertes(m, int(morceaux[1]), morceaux[2], amb, p_livree)
				elif type.ends_with(SUFFIXE_ETEINT):
					_caisse(m, type.trim_suffix(SUFFIXE_ETEINT), amb, p_livree, false)
				else:
					_caisse(m, type, amb, p_livree, salle_eclairee)
		_maillages[cle] = m.vers_mesh()
	return _maillages[cle]


static func _caisse(m: MaillageMonde, type: String, amb: float, p_livree: String = "vert", salle_eclairee: bool = true) -> void:
	var c_baie := C_VITRE_SALLE if salle_eclairee else C_VITRE
	var e_baie := EMI_SALLE if salle_eclairee else 0.0
	var idfm := p_livree == "idfm"
	var c_vitre := C_VITRE_ECLAIREE if eclairee else C_VITRE
	var e_vitre := EMI_VITRE if eclairee else 0.0
	var h := (Y_TOIT - Y_BAS) * 0.5
	var lz := LONG_CAISSE * 0.5
	m.boite(Transform3D(Basis(), Vector3(0.0, Y_BAS + h, 0.0)), Vector3(DEMI_LARGEUR, h, lz), C_CAISSE, amb, 0.0)
	m.boite(Transform3D(Basis(), Vector3(0.0, Y_TOIT + 0.04, 0.0)), Vector3(DEMI_LARGEUR - 0.15, 0.05, lz - 0.2), C_TOIT, amb, 0.0)
	for c in [-1.0, 1.0]:
		var cote: float = c
		var base := Basis(Vector3(0, 0, -cote), Vector3.UP, Vector3(cote, 0, 0)) # face vers l'extérieur
		var x := cote * (DEMI_LARGEUR + 0.005)
		if idfm:
			_bande(m, base, x, 0.5, 1.2, lz, C_GRIS_BAS, amb)
			_bande(m, base, x, 3.12, 3.4, lz, C_BLEU_CIEL, amb)
		else:
			_bande(m, base, x, 0.5, 0.95, lz, C_BAS, amb)
			_bande(m, base, x, 1.0, 1.3, lz, C_VERT, amb)
		_bande(m, base, x, 1.6, 2.45, lz - 0.4, c_baie, amb, e_baie)
		for zp in [-4.7, 0.0, 4.7]:
			var z: float = zp
			var p := Vector3(x + cote * 0.004, 1.85, z)
			if idfm:
				# Porte blanche cernée de noir, filet bleu vertical à côté (rames rénovées).
				m.panneau(Transform3D(base, p), Vector2(0.69, 0.99), C_CADRE, amb, 0.0)
				m.panneau(Transform3D(base, p + Vector3(cote * 0.002, 0.0, 0.0)), Vector2(0.65, 0.95), C_CAISSE, amb, 0.0)
				var pf := Vector3(x + cote * 0.004, 2.0, z - 0.9)
				m.panneau(Transform3D(base, pf), Vector2(0.06, 0.45), C_BLEU_CIEL, amb, 0.0)
			else:
				m.panneau(Transform3D(base, p), Vector2(0.65, 0.95), C_PORTE, amb, 0.0)
			m.panneau(Transform3D(base, p + Vector3(cote * 0.004, 0.25, 0.0)), Vector2(0.5, 0.45), c_baie, amb, e_baie)
	# Soufflets noirs d'intercirculation entre voitures (deux livrées).
	for bout in [-1.0, 1.0]:
		var b: float = bout
		if (type == "tete" and b < 0.0) or (type == "queue" and b > 0.0):
			continue
		m.boite(Transform3D(Basis(), Vector3(0.0, 1.9, b * (lz + 0.1))), Vector3(DEMI_LARGEUR - 0.12, 1.3, 0.1), C_SOUFFLET, amb, 0.0)
	var c_face := C_BLEU_CIEL if idfm else C_VERT
	if type == "tete":
		_face(m, -1.0, amb, C_PHARE, c_face)
	elif type == "queue":
		_face(m, 1.0, amb, C_FEU_ROUGE, c_face)


## Portes ouvertes d'une voiture, côté quai : ouverture intérieure éclairée (largeur selon le
## pas) et les deux vantaux écartés de part et d'autre, juste devant la caisse.
static func _portes_ouvertes(m: MaillageMonde, pas: int, cote_txt: String, amb: float, p_livree: String) -> void:
	var f := float(pas) / float(PAS_OUVERTURE)
	var cote := 1.0 if cote_txt == "droite" else -1.0 # +X local = droite dans le sens de marche
	var base := Basis(Vector3(0, 0, -cote), Vector3.UP, Vector3(cote, 0, 0))
	var x := cote * (DEMI_LARGEUR + 0.005)
	var c_vantail := C_CAISSE if p_livree == "idfm" else C_PORTE
	for zp in PORTES_Z:
		var z: float = zp
		var p := Vector3(x + cote * 0.012, 1.85, z)
		m.panneau(Transform3D(base, p), Vector2(0.65 * f, 0.95), C_INTERIEUR, amb, 0.45)
		for s in [-1.0, 1.0]:
			var sv: float = s
			var pv := Vector3(x + cote * 0.04, 1.85, z + sv * (0.325 + 0.65 * f))
			m.panneau(Transform3D(base, pv), Vector2(0.325, 0.95), c_vantail, amb, 0.0)
			m.panneau(Transform3D(base, pv + Vector3(cote * 0.004, 0.25, 0.0)), Vector2(0.24, 0.45), C_VITRE_ECLAIREE, amb, EMI_VITRE)


## Train de travaux : locotracteur jaune (cabine vitrée, chevrons noirs et jaunes à
## l'avant, phares) ou wagon plat chargé de rails et de traverses. Simplifié (estimé).
static func _travaux(m: MaillageMonde, type: String, amb: float) -> void:
	var lz := LONG_CAISSE * 0.5
	if type == "wagon":
		m.boite(Transform3D(Basis(), Vector3(0.0, 1.0, 0.0)), Vector3(DEMI_LARGEUR - 0.05, 0.15, lz - 0.3), C_PLATEAU, amb, 0.0)
		m.boite(Transform3D(Basis(), Vector3(0.0, 0.65, 0.0)), Vector3(0.8, 0.2, lz - 1.0), C_NOIR, amb, 0.0)
		for k in 3:
			m.boite(Transform3D(Basis(), Vector3(-0.6 + 0.6 * k, 1.35, 0.0)), Vector3(0.22, 0.2, lz - 1.2), C_CHARGE, amb, 0.0)
		return
	var bout := -1.0 if type == "loco_tete" else 1.0
	# Caisse basse jaune sur toute la longueur, cabine haute du côté du bout.
	m.boite(Transform3D(Basis(), Vector3(0.0, 1.3, 0.0)), Vector3(DEMI_LARGEUR - 0.05, 0.85, lz - 0.2), C_JAUNE_TRAVAUX, amb, 0.0)
	m.boite(Transform3D(Basis(), Vector3(0.0, 2.55, bout * (lz - 2.2))), Vector3(DEMI_LARGEUR - 0.1, 0.45, 2.0), C_JAUNE_TRAVAUX, amb, 0.0)
	var base := Basis(Vector3(bout, 0, 0), Vector3.UP, Vector3(0, 0, bout))
	var z := bout * (lz - 0.2 + 0.006)
	m.panneau(Transform3D(base, Vector3(0.0, 2.55, bout * (lz - 0.2 + 0.006))), Vector2(0.9, 0.3), C_VITRE, amb, 0.0)
	for k in 4: # chevrons de sécurité noirs sur la face jaune
		m.panneau(Transform3D(base, Vector3(-0.75 + 0.5 * k, 1.25, z + bout * 0.004)), Vector2(0.1, 0.35), C_NOIR, amb, 0.0)
	var feu := C_PHARE if bout < 0.0 else C_FEU_ROUGE
	for c in [-1.0, 1.0]:
		var xf: float = c * 0.82
		m.disque(Transform3D(base, Vector3(xf, 0.8, bout * (lz + 0.006))), 0.11, 12, feu, 0.0, 3.0)
	# Les feux de l'autre bout (avant d'un locotracteur de queue, etc.) restent éteints.


static func _halo_point(m: MaillageMonde, centre: Vector3, couleur: Color, taille: float) -> void:
	var i0 := m.sommet(centre, Vector3.UP, couleur, Vector2(0, 0), taille, 0.0)
	m.sommet(centre, Vector3.UP, couleur, Vector2(1, 0), taille, 0.0)
	m.sommet(centre, Vector3.UP, couleur, Vector2(1, 1), taille, 0.0)
	m.sommet(centre, Vector3.UP, couleur, Vector2(0, 1), taille, 0.0)
	m.quad_idx(i0, i0 + 1, i0 + 2, i0 + 3)


## Bande horizontale sur une face latérale (de y0 à y1, sur ± demi_l le long de la caisse).
static func _bande(m: MaillageMonde, base: Basis, x: float, y0: float, y1: float, demi_l: float, c: Color, amb: float, emi: float = 0.0) -> void:
	m.panneau(Transform3D(base, Vector3(x, (y0 + y1) * 0.5, 0.0)), Vector2(demi_l, (y1 - y0) * 0.5), c, amb, emi)


## Face d'extrémité (avant : bout = -1, arrière : +1) : pare-brise et deux feux.
static func _face(m: MaillageMonde, bout: float, amb: float, feu: Color, c_bande: Color = C_VERT) -> void:
	var z := bout * (LONG_CAISSE * 0.5 + 0.006)
	var base := Basis(Vector3(bout, 0, 0), Vector3.UP, Vector3(0, 0, bout))
	m.panneau(Transform3D(base, Vector3(0.0, 2.1, z)), Vector2(0.95, 0.55), C_VITRE, amb, 0.0)
	m.panneau(Transform3D(base, Vector3(0.0, 1.1, z)), Vector2(DEMI_LARGEUR - 0.05, 0.12), c_bande, amb, 0.0)
	for c in [-1.0, 1.0]:
		var x: float = c * 0.82
		m.disque(Transform3D(base, Vector3(x, 0.8, z + bout * 0.004)), 0.11, 12, feu, 0.0, 3.0)


static func _halo(m: MaillageMonde, bout: float, couleur: Color, taille: float) -> void:
	var z := bout * (LONG_CAISSE * 0.5 + 0.03)
	for c in [-1.0, 1.0]:
		var centre_feu := Vector3(c * 0.82, 0.8, z)
		var i0 := m.sommet(centre_feu, Vector3.UP, couleur, Vector2(0, 0), taille, 0.0)
		m.sommet(centre_feu, Vector3.UP, couleur, Vector2(1, 0), taille, 0.0)
		m.sommet(centre_feu, Vector3.UP, couleur, Vector2(1, 1), taille, 0.0)
		m.sommet(centre_feu, Vector3.UP, couleur, Vector2(0, 1), taille, 0.0)
		m.quad_idx(i0, i0 + 1, i0 + 2, i0 + 3)


## Contour lumineux : arêtes hautes et basses des deux faces, montants d'extrémité.
static func _contour(m: MaillageMonde) -> void:
	var lz := LONG_CAISSE * 0.5
	var e := 0.03
	for c in [-1.0, 1.0]:
		var x: float = c * (DEMI_LARGEUR + 0.02)
		for y in [Y_BAS, Y_TOIT]:
			m.boite(Transform3D(Basis(), Vector3(x, y, 0.0)), Vector3(e, e, lz), C_CONTOUR, 0.0, 1.2)
		for zb in [-lz, lz]:
			m.boite(Transform3D(Basis(), Vector3(x, (Y_BAS + Y_TOIT) * 0.5, zb)), Vector3(e, (Y_TOIT - Y_BAS) * 0.5, e), C_CONTOUR, 0.0, 1.2)


## Son spatial (souffle de la rame qui passe) : suit le milieu de la rame, hauteur
## modulée par effet Doppler selon la vitesse relative d'approche (m/s, > 0 : se rapproche).
func suivre_son(vitesse_approche: float) -> void:
	if lecteur_son == null or not is_instance_valid(lecteur_son):
		lecteur_son = null
		return
	lecteur_son.global_position = centre()
	lecteur_son.pitch_scale = clampf(343.0 / maxf(343.0 - vitesse_approche, 200.0), 0.85, 1.2)


func _exit_tree() -> void:
	if lecteur_son != null and is_instance_valid(lecteur_son):
		lecteur_son.queue_free()
