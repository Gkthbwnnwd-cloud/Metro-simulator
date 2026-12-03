class_name Cabine
extends Node3D
## Intérieur visible de la cabine de MP89CC, attaché à la caméra (repère caméra : -Z devant).
## Seulement une mince bande en bas de l'écran (≈ 6 % de la hauteur) : bas du pare-brise,
## haut du pupitre MP89CC (de gauche à droite : manipulateur combiné traction-freinage,
## clé de cabine, tachymètre à aiguille, rangée de voyants, écran d'aide à la conduite,
## bloc de boutons-poussoirs, poste radio et son combiné) et le montant gauche en bordure.
## La voie reste entièrement visible.
## Deux éclairages : tunnel et station (ambiance faible) et air libre (lumière du jour à
## l'abri, sans neige : pas de cabine noire sur le viaduc) ; regler_jour() choisit.
## Allumée (clé mise) : voyants, écran et radio lumineux ; éteinte : tout est sombre.
## La géométrie est dessinée pour un cadre de référence (65° horizontaux, écran 2,2:1),
## puis mise à l'échelle par ajuster() pour garder la même place à l'écran.

const TH0 := 0.637 # tan(32,5°)
const TV0 := 0.2896 # TH0 / 2,2
const AMB := 0.16
const AMB_JOUR := 3.0 # UV2.x > 2 : air libre, à l'abri (docs/contrats/rendu.md)
const VITESSE_MAX_CADRAN := 80.0

const C_CADRE := Color(0.07, 0.07, 0.075, 0.0) # UNI
const C_PUPITRE := Color(0.13, 0.13, 0.14, 0.0) # UNI
const C_BORD := Color(0.2, 0.2, 0.21, 0.5) # ACIER (jonc du pupitre)
const C_CADRAN := Color(0.02, 0.02, 0.02, 0.0)
const C_GRADUATION := Color(0.9, 0.75, 0.45, 1.0) # EMISSIF faible
const C_ECRAN := Color(0.25, 0.55, 0.6, 1.0) # EMISSIF faible
const C_MANIP := Color(0.32, 0.32, 0.34, 0.5) # ACIER
const C_POMMEAU := Color(0.05, 0.05, 0.05, 0.0)
const C_CLE := Color(0.75, 0.62, 0.3, 0.5) # laiton
const C_RADIO := Color(0.09, 0.09, 0.1, 0.0)
const C_AIGUILLE := Color(1.0, 0.55, 0.15, 1.0) # EMISSIF
## Voyants : portes fermées, urgence, vigilance, phares, radio, frein.
const VOYANTS := [Color(0.2, 0.95, 0.35, 1.0), Color(0.95, 0.12, 0.1, 1.0), Color(1.0, 0.82, 0.0, 1.0),
	Color(0.95, 0.95, 0.9, 1.0), Color(0.3, 0.55, 1.0, 1.0), Color(1.0, 0.5, 0.1, 1.0)]

var sommets := 0
var role := "tete" # "tete" ou "queue" : bout de la rame où est cette cabine
var allumee := true
var jour := false
var _materiau: Material
var _tunnel: MeshInstance3D
var _jour: MeshInstance3D
var _aiguille: Node3D
var _tf_cadran := Transform3D()


## Point du cadre de référence : (nx, ny) en coordonnées d'écran (-1..1), à la profondeur d.
static func ecran(nx: float, ny: float, d: float) -> Vector3:
	return Vector3(nx * TH0 * d, ny * TV0 * d, -d)


func construire(materiau: Material) -> void:
	_materiau = materiau
	for enfant in get_children():
		enfant.free()
	_tf_cadran = Transform3D(Basis(Vector3.RIGHT, -0.6), ecran(-0.42, -1.0, 0.85) + Vector3(0, 0, 0.01))
	_tunnel = _instance("Interieur", AMB)
	_jour = _instance("InterieurJour", AMB_JOUR)
	_aiguille = Node3D.new()
	_aiguille.name = "AiguilleTachymetre"
	var m := MaillageMonde.new()
	m.panneau(Transform3D(Basis(), Vector3(0.019, 0.0, 0.0)), Vector2(0.02, 0.0018), C_AIGUILLE, 0.0, 0.9)
	var mi := MeshInstance3D.new()
	mi.mesh = m.vers_mesh()
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aiguille.add_child(mi)
	add_child(_aiguille)
	afficher_vitesse(0.0)
	regler_jour(jour)


func _instance(nom: String, amb: float) -> MeshInstance3D:
	var m := MaillageMonde.new()
	_dessiner(m, amb)
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m.vers_mesh()
	mi.material_override = _materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	sommets = m.nombre_sommets()
	return mi


func _dessiner(m: MaillageMonde, amb: float) -> void:
	var vers_moi := Vector3(0, 0, 1)
	var lum := 1.0 if allumee else 0.0
	var incline := Basis(Vector3.RIGHT, -0.6)
	# Bas du pare-brise : traverse sombre sur toute la largeur.
	m.quad(ecran(-1.2, -0.95, 1.3), ecran(1.2, -0.95, 1.3), ecran(1.2, -0.87, 1.3), ecran(-1.2, -0.87, 1.3),
			vers_moi, C_CADRE, amb, 0.0)
	# Dessus du pupitre (incliné vers le conducteur) et son jonc avant ; partie droite plus basse.
	var n_pupitre := Vector3(0, 0.6, 0.8).normalized()
	m.quad(ecran(-1.2, -1.2, 0.72), ecran(0.45, -1.2, 0.72), ecran(0.45, -0.94, 1.0), ecran(-1.2, -0.94, 1.0),
			n_pupitre, C_PUPITRE, amb, 0.0)
	m.quad(ecran(-1.2, -0.955, 1.0), ecran(0.45, -0.955, 1.0), ecran(0.45, -0.93, 1.0), ecran(-1.2, -0.93, 1.0),
			vers_moi, C_BORD, amb, 0.0)
	m.quad(ecran(0.45, -1.2, 0.72), ecran(1.2, -1.2, 0.72), ecran(1.2, -0.97, 1.0), ecran(0.45, -0.97, 1.0),
			n_pupitre, C_PUPITRE, amb, 0.0)
	# Manipulateur combiné, à gauche : tige et pommeau qui dépassent du pupitre.
	m.boite(Transform3D(Basis(), ecran(-0.8, -0.985, 0.8)), Vector3(0.008, 0.012, 0.008), C_MANIP, amb, 0.0)
	m.boite(Transform3D(Basis(), ecran(-0.8, -0.94, 0.8)), Vector3(0.018, 0.007, 0.012), C_POMMEAU, amb, 0.0)
	# Clé de cabine : présente (laiton) seulement quand la cabine est allumée.
	m.panneau(Transform3D(incline, ecran(-0.64, -1.0, 0.82) + Vector3(0, 0, 0.012)), Vector2(0.01, 0.006), C_CADRE, amb, 0.0)
	if allumee:
		m.boite(Transform3D(Basis(), ecran(-0.64, -0.985, 0.82)), Vector3(0.006, 0.006, 0.002), C_CLE, amb, 0.0)
	# Tachymètre (haut seulement visible) : cadran, graduations ; l'aiguille est à part.
	m.disque(_tf_cadran, 0.05, 14, C_CADRAN, amb, 0.0)
	for i in 5:
		var ang := PI * (0.15 + 0.175 * float(i))
		var p := _tf_cadran * Vector3(cos(ang) * 0.042, sin(ang) * 0.042, 0.002)
		m.panneau(Transform3D(_tf_cadran.basis, p), Vector2(0.003, 0.003), C_GRADUATION, 0.0, 0.5 * lum + 0.05)
	# Rangée de voyants (couleur et place fixes), écran d'aide à la conduite.
	for i in VOYANTS.size():
		var c: Color = VOYANTS[i]
		var p := ecran(-0.27 + 0.045 * float(i), -0.985, 0.86) + Vector3(0, 0, 0.012)
		m.panneau(Transform3D(incline, p), Vector2(0.004, 0.004), c if allumee else c.darkened(0.8), 0.0, 0.6 * lum)
	m.panneau(Transform3D(incline, ecran(0.05, -1.01, 0.85) + Vector3(0, 0, 0.012)),
			Vector2(0.06, 0.018), C_ECRAN if allumee else C_CADRAN, amb * (1.0 - lum), 0.35 * lum)
	# Bloc de boutons-poussoirs (portes gauche / droite, klaxon, réarmement).
	for i in 4:
		var tf := Transform3D(incline, ecran(0.22 + 0.05 * float(i), -1.0, 0.84) + Vector3(0, 0, 0.012))
		m.disque(tf, 0.006, 8, Color(0.9, 0.9, 0.9, 0.0) if i % 2 == 0 else Color(0.85, 0.7, 0.1, 0.0), amb, 0.0)
	# Poste radio et combiné, à droite.
	m.boite(Transform3D(incline, ecran(0.62, -1.0, 0.9)), Vector3(0.05, 0.012, 0.03), C_RADIO, amb, 0.0)
	m.panneau(Transform3D(incline, ecran(0.6, -0.985, 0.9) + Vector3(0, 0.004, 0.032)), Vector2(0.02, 0.005),
			C_ECRAN if allumee else C_CADRAN, 0.0, 0.4 * lum)
	m.boite(Transform3D(Basis(Vector3.FORWARD, 0.2), ecran(0.8, -0.98, 0.92)), Vector3(0.035, 0.008, 0.012), C_POMMEAU, amb, 0.0)
	# Montant gauche du pare-brise, en bordure de l'écran.
	m.quad(ecran(-1.12, -1.2, 1.0), ecran(-0.985, -1.2, 1.0), ecran(-1.02, 1.2, 1.0), ecran(-1.15, 1.2, 1.0),
			vers_moi, C_CADRE, amb, 0.0)


## Clé mise (pupitre allumé) ou retirée (tout éteint). Reconstruit les deux éclairages.
func regler_allumee(oui: bool) -> void:
	if oui == allumee:
		return
	allumee = oui
	if _materiau != null:
		construire(_materiau)


## Air libre (vrai) : éclairage du jour ; tunnel et stations souterraines (faux).
func regler_jour(oui: bool) -> void:
	jour = oui
	if _tunnel != null:
		_tunnel.visible = not oui
		_jour.visible = oui


## Aiguille du tachymètre (0 à 80 km/h, de gauche à droite) ; au repos si éteinte.
func afficher_vitesse(kmh: float) -> void:
	if _aiguille == null:
		return
	var k := clampf(kmh / VITESSE_MAX_CADRAN, 0.0, 1.0) if allumee else 0.0
	var ang := PI * lerpf(0.85, 0.15, k)
	_aiguille.transform = _tf_cadran * Transform3D(Basis(Vector3.BACK, ang), Vector3(0, 0, 0.003))


## Garde la même place à l'écran : th, tv = tangentes des demi-champs horizontal et vertical.
func ajuster(th: float, tv: float) -> void:
	scale = Vector3(th / TH0, tv / TV0, 1.0)
