class_name Monde
extends Node3D
## Monde 3D vu de la cabine (contrat : docs/contrats/monde.md).
## Tunnels et stations générés par morceaux de 50 m autour du train, éclairage
## simulé par le shader commun (world/environment/, agent Rendu) : ambiance de zone,
## phares, 8 lampes de tunnel les plus proches, parties émissives.

const DISTANCE_NORMALE := 300.0 # qualité « normal » (QualiteGraphique peut la changer)
const DISTANCE_MIN := 100.0
const DISTANCE_MAX := 600.0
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
	add_child(_camera)


func _ready() -> void:
	_camera.make_current()


func construire(p_trajet: Trajet) -> void:
	trajet = p_trajet
	plan = PlanLigne.new(trajet)
	_materiau = EclairageMonde.materiau()
	_camera.equiper(_materiau)
	_morceaux.configurer(plan, _materiau)
	EclairageMonde.regler("metro_luminosite", _luminosite)
	_pk_lampes = plan.pk_lampes()
	_pos_lampes = PackedVector3Array()
	for pk in _pk_lampes:
		_pos_lampes.append(EquipementsTunnel.position_lampe(plan.ligne, pk))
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
	_lampes(trajet.pk_de_r(r_tete - CameraCabine.RECUL))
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


## "station" si la tête est le long d'un quai (± 10 m), sinon "tunnel".
func zone(r_tete: float) -> String:
	if plan == null:
		return "tunnel"
	return "station" if plan.en_station(trajet.pk_de_r(r_tete)) else "tunnel"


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
