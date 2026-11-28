class_name Monde
extends Node3D
## Monde 3D vu de la cabine (contrat : docs/contrats/monde.md).
## Tunnels et stations générés par morceaux de 50 m autour du train, éclairage
## simulé par un shader commun (ambiance de zone + phares + émission).

const DISTANCE_NORMALE := 400.0
const DISTANCE_ECO := 250.0
const RAYON_INITIAL := 120.0
const PUISSANCE_PHARES := 5.0
const FACTEUR_PHARES_FORTS := 1.6

var trajet: Trajet
var plan: PlanLigne

var _morceaux: GestionnaireMorceaux
var _camera: CameraCabine
var _env: WorldEnvironment
var _materiau: ShaderMaterial
var _puissance := 1.0
var _luminosite := 1.0
var _eco := false


func _init() -> void:
	name = "Monde"
	EclairageMonde.preparer_globaux()
	_env = WorldEnvironment.new()
	_env.name = "Environnement"
	_env.environment = EclairageMonde.creer_environnement(false)
	add_child(_env)
	_morceaux = GestionnaireMorceaux.new()
	_morceaux.name = "Morceaux"
	add_child(_morceaux)
	_camera = CameraCabine.new()
	add_child(_camera)


func _ready() -> void:
	_camera.make_current()


func construire(p_trajet: Trajet) -> void:
	trajet = p_trajet
	plan = PlanLigne.new(trajet)
	_materiau = EclairageMonde.materiau()
	_camera.equiper(_materiau)
	_morceaux.configurer(plan, _materiau)
	_morceaux.distance = DISTANCE_ECO if _eco else DISTANCE_NORMALE
	EclairageMonde.regler("metro_luminosite", _luminosite)
	_morceaux.charger_autour(trajet.pk_de_r(0.0), RAYON_INITIAL)
	mettre_a_jour(0.0, 0.0, {})


## etat : vitesse_ms, portes_etat, portes_cote, phares_forts.
func mettre_a_jour(r_tete: float, delta: float, etat: Dictionary) -> void:
	if trajet == null:
		return
	var vitesse: float = float(etat.get("vitesse_ms", 0.0))
	var forts: bool = bool(etat.get("phares_forts", false))
	_camera.placer(trajet, plan, r_tete, vitesse, delta)
	_phares(r_tete, forts)
	_morceaux.mettre_a_jour(trajet.pk_de_r(r_tete))


## reglages : luminosite_tunnel, puissance_phares, economie_batterie, secousses_camera.
func regler(reglages: Dictionary) -> void:
	_luminosite = clampf(float(reglages.get("luminosite_tunnel", _luminosite)), 0.2, 3.0)
	_puissance = clampf(float(reglages.get("puissance_phares", _puissance)), 0.0, 3.0)
	_eco = bool(reglages.get("economie_batterie", _eco))
	_camera.secousses = bool(reglages.get("secousses_camera", _camera.secousses))
	_morceaux.distance = DISTANCE_ECO if _eco else DISTANCE_NORMALE
	_env.environment.glow_enabled = not _eco
	EclairageMonde.regler("metro_luminosite", _luminosite)


func camera_cabine() -> Camera3D:
	return _camera


## "station" si la tête est le long d'un quai (± 10 m), sinon "tunnel".
func zone(r_tete: float) -> String:
	if plan == null:
		return "tunnel"
	return "station" if plan.en_station(trajet.pk_de_r(r_tete)) else "tunnel"


## Nombre de morceaux actuellement chargés (suivi et tests).
func nombre_morceaux() -> int:
	return _morceaux.nombre()


func distance_chargement() -> float:
	return _morceaux.distance


func _phares(r_tete: float, forts: bool) -> void:
	var tf := trajet.transform(r_tete, plan.ecart(trajet.pk_de_r(r_tete)))
	if is_inside_tree():
		tf = global_transform * tf
	var p := PUISSANCE_PHARES * _puissance * (FACTEUR_PHARES_FORTS if forts else 1.0)
	EclairageMonde.regler("metro_phare_g", tf * Vector3(-0.75, 0.85, -0.2))
	EclairageMonde.regler("metro_phare_d", tf * Vector3(0.75, 0.85, -0.2))
	EclairageMonde.regler("metro_phare_dir", (tf.basis * Vector3(0.0, -0.06, -1.0)).normalized())
	EclairageMonde.regler("metro_phare_puissance", p)
