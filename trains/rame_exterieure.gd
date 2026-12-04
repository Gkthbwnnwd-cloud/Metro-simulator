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

const NB_VOITURES := 5
const PAS_VOITURE := 15.08 # m (75,4 m / 5)
const LONG_CAISSE := 14.7
const DEMI_LARGEUR := 1.2
const Y_BAS := 0.45
const Y_TOIT := 3.4
const MILIEU := 2 # voiture du milieu (son spatial)

const C_CAISSE := Color(0.92, 0.93, 0.92, 0.0)
const C_VERT := Color(0.0, 0.52, 0.42, 0.0)
const C_BAS := Color(0.12, 0.13, 0.13, 0.0)
const C_TOIT := Color(0.62, 0.64, 0.64, 0.5)
const C_VITRE := Color(0.05, 0.07, 0.09, 0.0)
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


## livree : « vert » ou « idfm » (voir LIVREES).
func _init(p_livree: String = "vert") -> void:
	name = "RameExterieure"
	livree = p_livree if LIVREES.has(p_livree) else "vert"
	for i in NB_VOITURES:
		var t := "tete" if i == 0 else ("queue" if i == NB_VOITURES - 1 else "milieu")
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
		if t != "milieu":
			var h := MeshInstance3D.new()
			h.mesh = maillage("halo_" + t, 0.0)
			h.material_override = Signaux.materiau_halo()
			v.add_child(h)
			_halos.append(h)


## Place les 5 voitures : tête à pk_tete, rame tournée dans le sens de marche.
## plan (facultatif) : écart des voies au quai central et ambiance lumineuse.
func placer(ligne: LineData, pk_tete: float, sens: int, plan: PlanLigne = null) -> void:
	for i in NB_VOITURES:
		var pk := pk_tete - float(sens) * (i * PAS_VOITURE + LONG_CAISSE * 0.5)
		var ecart := plan.ecart(pk) if plan != null else 0.0
		_voitures[i].transform = ligne.transform_voie(pk, sens, ecart)
		var amb := plan.ambiance(pk) if plan != null else (2.0 if ligne.air_libre(pk) else 0.0)
		_voitures[i].mesh = maillage(_types[i], roundf(clampf(amb, 0.0, 2.0)), livree)


## Position du milieu de la rame (son spatial).
func centre() -> Vector3:
	return _voitures[MILIEU].global_position if is_inside_tree() else _voitures[MILIEU].position


## Maillage partagé d'un type de voiture (tete, milieu, queue, contour, halo_tete, halo_queue).
static func maillage(type: String, amb: float, p_livree: String = "vert") -> ArrayMesh:
	var cle := "%s_%d_%s" % [type, int(amb), p_livree]
	if not _maillages.has(cle):
		var m := MaillageMonde.new()
		match type:
			"contour":
				_contour(m)
			"halo_tete":
				_halo(m, -1.0, C_PHARE, 0.45)
			"halo_queue":
				_halo(m, 1.0, C_FEU_ROUGE, 0.55)
			_:
				_caisse(m, type, amb, p_livree)
		_maillages[cle] = m.vers_mesh()
	return _maillages[cle]


static func _caisse(m: MaillageMonde, type: String, amb: float, p_livree: String = "vert") -> void:
	var idfm := p_livree == "idfm"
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
		_bande(m, base, x, 1.6, 2.45, lz - 0.4, C_VITRE, amb)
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
			m.panneau(Transform3D(base, p + Vector3(cote * 0.004, 0.25, 0.0)), Vector2(0.5, 0.45), C_VITRE, amb, 0.0)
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


## Bande horizontale sur une face latérale (de y0 à y1, sur ± demi_l le long de la caisse).
static func _bande(m: MaillageMonde, base: Basis, x: float, y0: float, y1: float, demi_l: float, c: Color, amb: float) -> void:
	m.panneau(Transform3D(base, Vector3(x, (y0 + y1) * 0.5, 0.0)), Vector2(demi_l, (y1 - y0) * 0.5), c, amb, 0.0)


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
