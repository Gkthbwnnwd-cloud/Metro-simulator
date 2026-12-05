class_name Monde
extends Node3D
## Monde 3D vu de la cabine (contrat : docs/contrats/monde.md).
## Tunnels et stations générés par morceaux de 50 m autour du train, éclairage
## simulé par le shader commun (world/environment/, agent Rendu) : ambiance de zone,
## phares, 8 lampes de tunnel les plus proches, parties émissives.

const DISTANCE_NORMALE := 300.0 # qualité « normal » (QualiteGraphique peut la changer)
const DISTANCE_MIN := 100.0
const DISTANCE_MAX := 600.0
const NEAR_CABINE := 0.2
## À l'air libre, on charge plus loin devant le train (viaducs, tranchées : vue dégagée).
const BONUS_AIR_LIBRE := 300.0
const RAYON_INITIAL := 120.0
const PUISSANCE_PHARES := 5.0 # calibrée par l'agent Rendu (metro_phare_puissance ≈ 5)
const FACTEUR_PHARES_FORTS := 1.6

var trajet: Trajet
var plan: PlanLigne

var _morceaux: GestionnaireMorceaux
var _camera: CameraCabine
var _env: WorldEnvironment
var _materiau: ShaderMaterial
var _puissance := 1.0
var _luminosite := 1.0
var _pk_lampes := PackedFloat64Array()
var _pos_lampes := PackedVector3Array()
# Air libre (ligne 6) : extérieur, ciel, météo, précipitations.
var _exterieur: Exterieur
var _meteo := MeteoMonde.new()
var _ciel: ShaderMaterial
var _precip: Precipitations
var _ouverture := -1.0
var _dehors := 0.0
var _pk_tete := 0.0
var _minuterie_ciel := 0.0


func _init() -> void:
	name = "Monde"
	_env = WorldEnvironment.new()
	_env.name = "Environnement"
	_env.environment = EclairageMonde.creer_environnement("normal")
	add_child(_env)
	_morceaux = GestionnaireMorceaux.new()
	_morceaux.name = "Morceaux"
	_morceaux.distance = DISTANCE_NORMALE
	add_child(_morceaux)
	_camera = CameraCabine.new()
	_camera.regler_portee(DISTANCE_NORMALE)
	# Plan proche à 0,2 m (la cabine la plus proche est à 0,7 m des yeux) : précision de
	# profondeur ×4 au loin, moins de scintillement entre surfaces voisines (z-fighting).
	_camera.near = NEAR_CABINE
	add_child(_camera)
	_ciel = ShaderMaterial.new()
	_ciel.shader = load("res://world/environment/ciel.gdshader") as Shader
	MeteoMonde.inscrire(_ciel)
	var ciel := Sky.new()
	ciel.sky_material = _ciel
	ciel.radiance_size = Sky.RADIANCE_SIZE_32
	ciel.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_env.environment.sky = ciel
	_precip = Precipitations.new()
	_camera.add_child(_precip)
	_exterieur = Exterieur.new()
	add_child(_exterieur)


func _ready() -> void:
	_camera.make_current()


func construire(p_trajet: Trajet) -> void:
	trajet = p_trajet
	plan = PlanLigne.new(trajet)
	_materiau = EclairageMonde.materiau()
	MeteoMonde.inscrire(_materiau)
	_camera.equiper(_materiau)
	_exterieur.configurer(trajet.ligne, _materiau)
	_meteo.regler(_meteo.heure_s, _meteo.meteo)
	_morceaux.configurer(plan, _materiau)
	EclairageMonde.regler("metro_luminosite", _luminosite)
	_pk_lampes = plan.pk_lampes()
	_pos_lampes = PackedVector3Array()
	for pk in _pk_lampes:
		_pos_lampes.append(EquipementsTunnel.position_lampe(plan.ligne, pk))
	_morceaux.charger_autour(trajet.pk_de_r(0.0), RAYON_INITIAL)
	if plan.distance_air_libre(trajet.pk_de_r(0.0)) < 300.0:
		_exterieur.charger_autour(trajet.ligne.position_axe(trajet.pk_de_r(0.0)), 250.0)
	mettre_a_jour(0.0, 0.0, {})


## etat : vitesse_ms, portes_etat, portes_cote, phares_forts ; facultatifs : heure_jeu_s
## (heure du jeu, s : le soleil suit) et meteo (voir regler_meteo).
func mettre_a_jour(r_tete: float, delta: float, etat: Dictionary) -> void:
	if trajet == null:
		return
	if etat.has("heure_jeu_s") or etat.has("meteo"):
		var h := float(etat.get("heure_jeu_s", _meteo.heure_s))
		var mt := str(etat.get("meteo", _meteo.meteo))
		if absf(h - _meteo.heure_s) > 30.0 or mt != _meteo.meteo:
			_meteo.regler(h, mt)
	_air_libre(r_tete, delta)
	var vitesse: float = float(etat.get("vitesse_ms", 0.0))
	var forts: bool = bool(etat.get("phares_forts", false))
	_camera.secousse_forte = float(etat.get("secousse", 0.0))
	_camera.placer(trajet, plan, r_tete, vitesse, delta)
	_phares(r_tete, forts)
	_lampes(trajet.pk_de_r(r_tete - CameraCabine.RECUL))
	EclairageMonde.adapter_exposition(zone(r_tete), delta) # œil qui s'adapte (agent Nation)
	_morceaux.mettre_a_jour(trajet.pk_de_r(r_tete))


## reglages : luminosite_tunnel, puissance_phares, secousses_camera, formes_signaux.
## (economie_batterie ne change plus ni la distance ni le halo : QualiteGraphique s'en charge.)
func regler(reglages: Dictionary) -> void:
	_luminosite = clampf(float(reglages.get("luminosite_tunnel", _luminosite)), 0.2, 3.0)
	_puissance = clampf(float(reglages.get("puissance_phares", _puissance)), 0.0, 3.0)
	_camera.secousses = bool(reglages.get("secousses_camera", _camera.secousses))
	_morceaux.regler_formes(bool(reglages.get("formes_signaux", _morceaux.formes_visibles)))
	EclairageMonde.regler("metro_luminosite", _luminosite)


## Distance de chargement des morceaux devant et derrière le train (qualité graphique).
func definir_distance(m: float) -> void:
	_morceaux.distance = clampf(m, DISTANCE_MIN, DISTANCE_MAX)
	_camera.regler_portee(_morceaux.distance)


func camera_cabine() -> Camera3D:
	return _camera


func environnement() -> WorldEnvironment:
	return _env


## "station" si la tête est le long d'un quai (± 10 m) ; sinon "air_libre" sur les
## sections à ciel ouvert (tranchée, rampe, viaduc, pont), "tunnel" ailleurs.
func zone(r_tete: float) -> String:
	if plan == null:
		return "tunnel"
	var pk := trajet.pk_de_r(r_tete)
	if plan.en_station(pk):
		return "station"
	return "air_libre" if plan.ligne.air_libre(pk) else "tunnel"


## Heure (s depuis minuit) et météo de l'air libre : "soleil", "nuageux", "pluie", "neige"
## ou "nuit" (la nuit vient aussi d'elle-même avec l'heure). Défaut : 14 h, soleil.
func regler_meteo(heure_s: float, meteo: String) -> void:
	_meteo.regler(heure_s, meteo)


## Adhérence pour la physique à la position de la tête : 1,0 sec ; à l'air libre 0,7 sous
## la pluie, 0,5 sous la neige (tunnels et stations souterraines : toujours 1,0).
func adherence() -> float:
	if plan != null and not plan.ligne.air_libre(_pk_tete):
		return 1.0
	return _meteo.adherence()


func meteo() -> MeteoMonde:
	return _meteo


func exterieur() -> Exterieur:
	return _exterieur


## Ciel, extérieur, précipitations et portée de la caméra selon la place de la caméra :
## en plein air ou devant une tête de tunnel (dans le sens de marche), le ciel s'allume.
func _air_libre(r_tete: float, delta: float) -> void:
	_pk_tete = trajet.pk_de_r(r_tete)
	var pk_cam := trajet.pk_de_r(r_tete - CameraCabine.RECUL)
	var portee := _morceaux.distance
	var ouv := 0.0
	if plan.ligne.air_libre(pk_cam):
		ouv = 1.0
	else:
		var devant := _distance_air_libre_devant(pk_cam, float(trajet.sens), portee + 50.0)
		ouv = 1.0 - smoothstep(portee * 0.6, portee + 40.0, devant)
	_dehors = 1.0 if plan.ligne.air_libre(pk_cam) and plan.zone_a(pk_cam).is_empty() else 0.0
	ouv = snappedf(ouv, 0.05)
	if ouv != _ouverture:
		_ouverture = ouv
		_ciel.set_shader_parameter("ouverture", ouv)
		_env.environment.background_mode = Environment.BG_SKY if ouv > 0.0 else Environment.BG_COLOR
	_camera.far = 1900.0 if ouv > 0.0 else maxf(portee + 60.0, 150.0)
	_morceaux.sens = float(trajet.sens)
	_morceaux.bonus_devant = BONUS_AIR_LIBRE if ouv > 0.0 else 0.0
	_minuterie_ciel -= delta
	if _minuterie_ciel <= 0.0 and ouv > 0.0:
		_minuterie_ciel = 1.0
		var t := float(Time.get_ticks_msec()) * 0.001
		_ciel.set_shader_parameter("decalage", Vector2(t * 0.004, t * 0.0015))
	_exterieur.mettre_a_jour(_camera.global_position if _camera.is_inside_tree() else _camera.position,
			ouv > 0.0, delta, plan.distance_air_libre(pk_cam) < 900.0)
	var p: Dictionary = _meteo.parametres
	_precip.regler(_meteo.pluie(), _meteo.neige(), _dehors, delta, p.get("ciel_couleur", Vector3(0.5, 0.5, 0.5)))


## Distance (m) jusqu'à l'air libre droit devant (sens +1 / -1), INF au-delà de `max_m`.
func _distance_air_libre_devant(pk: float, sens: float, max_m: float) -> float:
	var d := 0.0
	while d <= max_m:
		if plan.ligne.air_libre(pk + sens * d):
			return d
		d += 10.0
	return INF


## Positions (repère du monde) de toutes les lampes de tunnel du trajet.
func positions_lampes() -> PackedVector3Array:
	var liste := PackedVector3Array()
	for p in _pos_lampes:
		liste.append(_vers_monde(p))
	return liste


## Signaux de sortie de station (pour la logique des signaux, étape 2).
func signaux() -> Array[Dictionary]:
	var vide: Array[Dictionary] = []
	return plan.signaux if plan != null else vide


## Nombre de morceaux actuellement chargés (suivi et tests).
func nombre_morceaux() -> int:
	return _morceaux.nombre()


func distance_chargement() -> float:
	return _morceaux.distance


func _vers_monde(p: Vector3) -> Vector3:
	return global_transform * p if is_inside_tree() else p


## Les 8 lampes les plus proches de la caméra (fenêtre autour de son PK : elles
## sont rangées le long de la voie) → EclairageMonde.regler_lampes.
func _lampes(pk_camera: float) -> void:
	var n := _pk_lampes.size()
	var choisies := PackedVector3Array()
	if n > 0:
		var i := clampi(_pk_lampes.bsearch(pk_camera), 0, n)
		var bas := i - 1
		var haut := i
		while choisies.size() < EclairageMonde.NB_LAMPES and (bas >= 0 or haut < n):
			var d_bas := pk_camera - _pk_lampes[bas] if bas >= 0 else INF
			var d_haut := _pk_lampes[haut] - pk_camera if haut < n else INF
			if d_bas <= d_haut:
				choisies.append(_vers_monde(_pos_lampes[bas]))
				bas -= 1
			else:
				choisies.append(_vers_monde(_pos_lampes[haut]))
				haut += 1
	EclairageMonde.regler_lampes(choisies)


func _phares(r_tete: float, forts: bool) -> void:
	var tf := trajet.transform(r_tete, plan.ecart(trajet.pk_de_r(r_tete)))
	if is_inside_tree():
		tf = global_transform * tf
	var p := PUISSANCE_PHARES * _puissance * (FACTEUR_PHARES_FORTS if forts else 1.0)
	EclairageMonde.regler("metro_phare_g", tf * Vector3(-0.75, 0.85, -0.2))
	EclairageMonde.regler("metro_phare_d", tf * Vector3(0.75, 0.85, -0.2))
	EclairageMonde.regler("metro_phare_dir", (tf.basis * Vector3(0.0, -0.06, -1.0)).normalized())
	EclairageMonde.regler("metro_phare_puissance", p)
