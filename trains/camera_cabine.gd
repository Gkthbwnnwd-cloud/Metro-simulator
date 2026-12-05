class_name CameraCabine
extends Camera3D
## Yeux du conducteur de MP89CC, assis au poste de conduite (à gauche de l'axe) :
## 2,05 m au-dessus des pistes (plancher ≈ 1 m + yeux d'une personne assise ≈ 1,05 m),
## 1,4 m derrière le nez de la rame. La caméra est liée à la caisse : son orientation
## suit la corde entre les deux bogies de la voiture de tête (dans une courbe, la voie
## défile légèrement de côté comme en vrai). Champ horizontal naturel de 65° (sans
## déformation) en paysage. Secousses (désactivables : secousses_camera) TRÈS faibles
## (rame sur pneus : le réalisme vient du son) : ≈ 1 mm de vibration, roulis et tangage
## de quelques dixièmes de degré, à peine plus en courbe prise trop vite.
## Deux cabines (tête et queue de la rame), chacune allumée ou éteinte ; seule la cabine
## occupée est montrée. Terminus : commencer_marche() fait longer la rame à la vue, à
## hauteur d'yeux sur le quai, puis finir_marche() installe le conducteur dans l'autre cabine.

const HAUTEUR := 2.05
const RECUL := 1.4
const DECALAGE_GAUCHE := 0.55
const BOGIE_AV := 2.6 # m derrière la tête
const BOGIE_AR := 12.6
const FOV_HORIZONTAL := 65.0 # paysage : champ horizontal
const FOV_PORTRAIT := 60.0 # portrait : champ vertical
const PLONGEE := -0.035 # rad : regard un peu baissé vers la voie
## Secousses TRÈS faibles (demande du joueur, 12/2026) : une MP89CC sur pneus est très
## douce ; le réalisme vient du son. Bornes vérifiées par tests/unit/test_audio_secousses.gd.
const TANGAGE_PAR_MS2 := 0.0025 # rad par m/s² (1,3 m/s² de freinage ≈ 0,19°)
const TANGAGE_MAX := 0.004 # rad (0,23°)
const ROULIS_PAR_MS2 := 0.004 # rad par m/s² d'accélération latérale
const ROULIS_MAX := 0.006 # rad (0,34°)
const VIBRATION_VERTICALE := 0.0012 # m à pleine vitesse (≈ 1 mm)
const BALANCEMENT_LATERAL := 0.0015 # m à pleine vitesse
const FORTE_LATERAL := 0.004 # m : courbe prise beaucoup trop vite (secousse_forte = 1)
const FORTE_VERTICAL := 0.002 # m
const FORTE_ANGLE := 0.003 # rad (≈ 0,17°)
const PAS_MARCHE := 0.008 # m : pas sur le quai pendant la marche du terminus
## Survitesse (au-delà de la limite) : léger tremblement de la caisse, qui accompagne le
## grondement du son. Très faible (≤ 1 mm, ≤ 5 Hz : pas de tremblement haché).
const SURVITESSE_VERTICAL := 0.0009 # m à pleine survitesse
const SURVITESSE_LATERAL := 0.0007 # m
const SURVITESSE_DEBUT_KMH := 2.0 # km/h au-dessus de la limite (comme MixageRame)
const SURVITESSE_PLEINE_KMH := 15.0

const HAUTEUR_QUAI_YEUX := 2.65 # m au-dessus des pistes : quai ≈ 1 m + yeux debout 1,65 m
const ECART_QUAI := 2.3 # m de l'axe de la voie : à un pas de la rame

var secousses := true
## Secousses violentes d'une courbe prise trop vite (0..1), données par la session.
var secousse_forte := 0.0
## Survitesse (0..1) : calculée à chaque image d'après la limite de la voie (Trajet).
var survitesse := 0.0
var cabine: Cabine # cabine occupée (montrée)
var cabine_opposee: Cabine # autre bout de la rame (cachée)
var _marche := -1.0 # temps écoulé de la marche le long du quai (< 0 : pas de marche)
var _marche_duree := 6.0
var _marche_cote := 1.0
var _t := 0.0
var _v_prec := 0.0
var _acc := 0.0
var _roulis := 0.0
var _pret := false


func _init() -> void:
	name = "CameraCabine"
	add_to_group("camera_cabine") # le directeur du son y lit la position de la rame
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = FOV_HORIZONTAL
	near = 0.05
	far = 400.0
	current = true
	cabine = Cabine.new()
	cabine.name = "Cabine"
	add_child(cabine)
	cabine_opposee = Cabine.new()
	cabine_opposee.name = "CabineOpposee"
	cabine_opposee.role = "queue"
	cabine_opposee.allumee = false
	cabine_opposee.visible = false
	add_child(cabine_opposee)


func equiper(materiau: Material) -> void:
	cabine.construire(materiau)
	cabine_opposee.construire(materiau)


## Clé mise ou retirée dans la cabine occupée.
func allumer_cabine(oui: bool) -> void:
	cabine.regler_allumee(oui)


## État des deux cabines : {"tete": allumée ?, "queue": allumée ?}.
func etat_cabines() -> Dictionary:
	var e := {}
	e[cabine.role] = cabine.allumee
	e[cabine_opposee.role] = cabine_opposee.allumee
	return e


## Terminus : la vue longe la rame sur le quai (côté `cote` : +1 droite, -1 gauche du sens
## de marche), de la cabine occupée vers l'autre, en `duree` s ; l'intérieur est caché.
func commencer_marche(duree: float, cote: float = 1.0) -> void:
	_marche = 0.0
	_marche_duree = maxf(duree, 0.1)
	_marche_cote = signf(cote) if cote != 0.0 else 1.0
	cabine.visible = false


func en_marche() -> bool:
	return _marche >= 0.0


## Fin de la marche : le conducteur est dans l'autre cabine (les rôles s'échangent).
func finir_marche() -> void:
	_marche = -1.0
	var c := cabine
	cabine = cabine_opposee
	cabine_opposee = c
	cabine.role = "tete"
	cabine_opposee.role = "queue"
	cabine.visible = true
	cabine_opposee.visible = false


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
	cabine.afficher_vitesse(vitesse * 3.6)
	cabine.regler_jour(plan.ligne.air_libre(trajet.pk_de_r(r_tete - RECUL)))
	if _marche >= 0.0:
		_placer_marche(trajet, plan, r_tete, delta)
		return
	var p_av := _point(trajet, plan, r_tete - BOGIE_AV)
	var p_ar := _point(trajet, plan, r_tete - BOGIE_AR)
	var avant := p_av - p_ar
	if avant.length() < 0.01:
		avant = -trajet.transform(r_tete).basis.z
	avant = avant.normalized()
	var droite := avant.cross(Vector3.UP).normalized()
	var haut := droite.cross(avant).normalized()
	var courbure := 0.0
	if secousses:
		# Courbure (> 0 : courbe à gauche) pour le léger roulis de la caisse.
		var f1 := -trajet.transform(r_tete - 5.0).basis.z
		var f2 := -trajet.transform(r_tete + 5.0).basis.z
		courbure = f1.cross(f2).y / 10.0
	survitesse = facteur_survitesse(vitesse * 3.6, trajet.limite_kmh(r_tete))
	var s := secousses_cabine(_t, vitesse, _acc, courbure, secousse_forte, survitesse) if secousses \
			else {"lateral": 0.0, "vertical": 0.0, "lacet": 0.0, "tangage": 0.0, "roulis": 0.0}
	var lateral: float = s["lateral"]
	var vertical: float = s["vertical"]
	var lacet: float = s["lacet"]
	var tangage: float = s["tangage"]
	var roulis_vise: float = s["roulis"]
	_roulis = lerpf(_roulis, roulis_vise, 1.0 - exp(-delta / 0.5)) if delta > 0.0 else roulis_vise
	var pos := p_av + avant * (BOGIE_AV - RECUL) + droite * (-DECALAGE_GAUCHE + lateral) + haut * (HAUTEUR + vertical)
	var base := Basis.looking_at(avant, Vector3.UP)
	base = base * Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, PLONGEE + tangage) * Basis(Vector3.BACK, _roulis)
	transform = Transform3D(base, pos)


## Petites secousses de la caisse (m et rad), toutes lentes (≤ 8 Hz : pas de tremblement
## haché à 30-60 images/s). vitesse en m/s, acc en m/s², courbure en 1/m, forte de 0 à 1.
static func secousses_cabine(t: float, vitesse: float, acc: float, courbure: float,
		forte: float, surv: float = 0.0) -> Dictionary:
	var k := clampf(absf(vitesse) / 20.0, 0.0, 1.0)
	var vertical := (sin(t * 7.3) * 0.5 + sin(t * 1.6) * 0.5) * VIBRATION_VERTICALE * k
	var lateral := (sin(t * 0.9) * 0.7 + sin(t * 3.7 + 0.4) * 0.3) * BALANCEMENT_LATERAL * k
	var lacet := sin(t * 0.7) * 0.0004 * k
	var tangage := clampf(acc * TANGAGE_PAR_MS2, -TANGAGE_MAX, TANGAGE_MAX)
	# La caisse penche un peu vers l'extérieur de la courbe.
	var roulis := clampf(-vitesse * vitesse * courbure * ROULIS_PAR_MS2, -ROULIS_MAX, ROULIS_MAX) \
			+ sin(t * 1.1) * 0.0005 * k
	var f := clampf(forte, 0.0, 1.0)
	if f > 0.0:
		lateral += (sin(t * 5.0) * 0.7 + sin(t * 7.9 + 1.0) * 0.3) * FORTE_LATERAL * f
		vertical += (sin(t * 6.3 + 0.5) * 0.6 + sin(t * 3.1) * 0.4) * FORTE_VERTICAL * f
		lacet += sin(t * 4.0 + 2.0) * FORTE_ANGLE * 0.3 * f
		roulis += sin(t * 3.3) * FORTE_ANGLE * f
	var sv := clampf(surv, 0.0, 1.0)
	if sv > 0.0:
		# Lacet du bogie (3 à 5 Hz) : petit tremblement, assez lent pour l'image.
		vertical += (sin(t * 31.0) * 0.6 + sin(t * 23.0 + 1.3) * 0.4) * SURVITESSE_VERTICAL * sv
		lateral += (sin(t * 27.0 + 0.7) * 0.6 + sin(t * 19.0) * 0.4) * SURVITESSE_LATERAL * sv
	return {"lateral": lateral, "vertical": vertical, "lacet": lacet, "tangage": tangage, "roulis": roulis}


## 0..1 : la rame dépasse la limite (même courbe que le son, MixageRame.survitesse).
static func facteur_survitesse(kmh: float, limite_kmh: float) -> float:
	return smoothstep(SURVITESSE_DEBUT_KMH, SURVITESSE_PLEINE_KMH, kmh - limite_kmh)


## Vue d'une personne qui marche sur le quai le long de la rame, regard vers l'autre bout.
func _placer_marche(trajet: Trajet, plan: PlanLigne, r_tete: float, delta: float) -> void:
	_marche += delta
	var k := smoothstep(0.0, 1.0, clampf(_marche / _marche_duree, 0.0, 1.0))
	var r := r_tete - RECUL - k * (trajet.longueur_train - 2.0 * RECUL)
	var pk := trajet.pk_de_r(r)
	var tf := trajet.transform(r, plan.ecart(pk) + _marche_cote * ECART_QUAI)
	var arriere := tf.basis.z.normalized() # -Z = sens de marche : on regarde vers la queue
	var pas := sin(_marche * 9.0) * PAS_MARCHE if secousses else 0.0
	var vise := arriere - tf.basis.x * _marche_cote * 0.25
	transform = Transform3D(Basis.looking_at(vise.normalized(), Vector3.UP), tf.origin + Vector3.UP * (HAUTEUR_QUAI_YEUX + pas))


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
