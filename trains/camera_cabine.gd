class_name CameraCabine
extends Camera3D
## Yeux du conducteur de MP89CC, assis au poste de conduite (à gauche de l'axe) :
## 2,05 m au-dessus des pistes (plancher ≈ 1 m + yeux d'une personne assise ≈ 1,05 m),
## 1,4 m derrière le nez de la rame. La caméra est liée à la caisse : son orientation
## suit la corde entre les deux bogies de la voiture de tête (dans une courbe, la voie
## défile légèrement de côté comme en vrai). Champ horizontal naturel de 65° (sans
## déformation) en paysage. Secousses (désactivables : secousses_camera) : petites
## vibrations selon la vitesse, léger roulis en courbe, tangage vers l'avant au freinage.

const HAUTEUR := 2.05
const RECUL := 1.4
const DECALAGE_GAUCHE := 0.55
const BOGIE_AV := 2.6 # m derrière la tête
const BOGIE_AR := 12.6
const FOV_HORIZONTAL := 65.0 # paysage : champ horizontal
const FOV_PORTRAIT := 60.0 # portrait : champ vertical
const PLONGEE := -0.035 # rad : regard un peu baissé vers la voie
const TANGAGE_PAR_MS2 := 0.006 # rad par m/s² (1,3 m/s² de freinage ≈ 0,45°)
const ROULIS_PAR_MS2 := 0.012

var secousses := true
var cabine: Cabine
var _t := 0.0
var _v_prec := 0.0
var _acc := 0.0
var _roulis := 0.0
var _pret := false


func _init() -> void:
	name = "CameraCabine"
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = FOV_HORIZONTAL
	near = 0.05
	far = 400.0
	current = true
	cabine = Cabine.new()
	cabine.name = "Cabine"
	add_child(cabine)


func equiper(materiau: Material) -> void:
	cabine.construire(materiau)


## Portée de la vue (m), réglée par Monde selon la distance de chargement.
func regler_portee(m: float) -> void:
	far = maxf(m + 60.0, 150.0)


func placer(trajet: Trajet, plan: PlanLigne, r_tete: float, vitesse: float, delta: float) -> void:
	_t += delta
	_ajuster_champ()
	if _pret and delta > 0.0:
		var a := clampf((vitesse - _v_prec) / delta, -3.0, 3.0)
		_acc = lerpf(_acc, a, 1.0 - exp(-delta / 0.4))
	_v_prec = vitesse
	_pret = true
	var p_av := _point(trajet, plan, r_tete - BOGIE_AV)
	var p_ar := _point(trajet, plan, r_tete - BOGIE_AR)
	var avant := p_av - p_ar
	if avant.length() < 0.01:
		avant = -trajet.transform(r_tete).basis.z
	avant = avant.normalized()
	var droite := avant.cross(Vector3.UP).normalized()
	var haut := droite.cross(avant).normalized()
	var lateral := 0.0
	var vertical := 0.0
	var lacet := 0.0
	var tangage := 0.0
	var roulis_vise := 0.0
	if secousses:
		var k := clampf(absf(vitesse) / 20.0, 0.0, 1.0)
		vertical = (sin(_t * 7.3) * 0.0025 + sin(_t * 13.1 + 1.3) * 0.0012 + sin(_t * 1.6) * 0.004) * k
		lateral = (sin(_t * 0.9) * 0.006 + sin(_t * 3.7 + 0.4) * 0.002) * k
		lacet = sin(_t * 0.7) * 0.0015 * k
		tangage = clampf(_acc * TANGAGE_PAR_MS2, -0.012, 0.012)
		# Accélération latérale v² × courbure (> 0 : courbe à gauche) ; la caisse penche
		# vers l'extérieur de la courbe.
		var f1 := -trajet.transform(r_tete - 5.0).basis.z
		var f2 := -trajet.transform(r_tete + 5.0).basis.z
		var courbure := f1.cross(f2).y / 10.0
		roulis_vise = clampf(-vitesse * vitesse * courbure * ROULIS_PAR_MS2, -0.02, 0.02) + sin(_t * 1.1) * 0.002 * k
	_roulis = lerpf(_roulis, roulis_vise, 1.0 - exp(-delta / 0.5)) if delta > 0.0 else roulis_vise
	var pos := p_av + avant * (BOGIE_AV - RECUL) + droite * (-DECALAGE_GAUCHE + lateral) + haut * (HAUTEUR + vertical)
	var base := Basis.looking_at(avant, Vector3.UP)
	base = base * Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, PLONGEE + tangage) * Basis(Vector3.BACK, _roulis)
	transform = Transform3D(base, pos)


func _point(trajet: Trajet, plan: PlanLigne, r: float) -> Vector3:
	return trajet.transform(r, plan.ecart(trajet.pk_de_r(r))).origin


## Paysage : 65° horizontaux, quelle que soit la largeur de l'écran (≈ 2,2:1 sur iPhone).
## Portrait : 60° verticaux. Le bas du pare-brise et le pupitre suivent le cadre.
func _ajuster_champ() -> void:
	if not is_inside_tree():
		return
	var taille := get_viewport().get_visible_rect().size
	if taille.y <= 0.0:
		return
	var aspect := taille.x / taille.y
	var th := 0.0
	var tv := 0.0
	if aspect >= 1.0:
		keep_aspect = Camera3D.KEEP_WIDTH
		fov = FOV_HORIZONTAL
		th = tan(deg_to_rad(FOV_HORIZONTAL * 0.5))
		tv = th / aspect
	else:
		keep_aspect = Camera3D.KEEP_HEIGHT
		fov = FOV_PORTRAIT
		tv = tan(deg_to_rad(FOV_PORTRAIT * 0.5))
		th = tv * aspect
	cabine.ajuster(th, tv)
