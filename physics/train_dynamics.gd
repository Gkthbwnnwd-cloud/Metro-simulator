class_name TrainDynamics
extends RefCounted
## Dynamique longitudinale d'une rame, calculée en une dimension le long de la voie.
## Forces : traction (limitée par l'adhérence et la puissance), freinage de service,
## freinage d'urgence, résistance à l'avancement, pente. Les efforts varient
## progressivement (limitation du « jerk ») pour un confort réaliste.

const G := 9.81
const VITESSE_ARRET := 0.05 # m/s : en dessous, le train est considéré à l'arrêt
const VITESSE_RECUL_MAX := 10.0 / 3.6 # m/s : en marche arrière, la rame coupe la traction au-delà

var spec: TrainSpec
var masse_kg := 0.0

# État
var position := 0.0 # m, position de la tête le long du trajet
var vitesse := 0.0 # m/s, toujours >= 0 : c'est la valeur absolue (le sens est à part)
## Sens de marche : 1 = en avant, -1 = en arrière (recul autorisé par le PCC après un
## dépassement de station). La traction pousse alors le train vers l'arrière.
var sens := 1.0
var acceleration := 0.0 # m/s²
var effort_traction := 0.0 # 0..1, effort réellement appliqué
var effort_frein := 0.0 # 0..1, effort réellement appliqué
var urgence := false # freinage d'urgence en cours (jusqu'à l'arrêt complet)
var frein_maintien := true # frein d'immobilisation à l'arrêt

# Consignes (envoyées par le manipulateur ou l'aide à la conduite)
var consigne_traction := 0.0
var consigne_frein := 0.0
var traction_autorisee := true # faux si portes non fermées, urgence, etc.
## Facteur d'adhérence donné par le monde (1 sec ; 0,7 pluie ; 0,5 neige, à l'air libre).
var facteur_adherence := 1.0


func _init(p_spec: TrainSpec, voyageurs: int = 0) -> void:
	spec = p_spec
	masse_kg = spec.masse_kg(voyageurs)


func est_arrete() -> bool:
	return vitesse < VITESSE_ARRET


## Déclenche le freinage d'urgence. Il dure jusqu'à l'arrêt complet.
func declencher_urgence() -> void:
	urgence = true


## Réarme après un freinage d'urgence (possible seulement à l'arrêt).
func rearmer_urgence() -> bool:
	if urgence and est_arrete():
		urgence = false
		return true
	return false


## Avance la simulation de dt secondes. pente_pour_mille > 0 : ça monte.
func avancer(dt: float, pente_pour_mille: float) -> void:
	var cible_t := consigne_traction if (traction_autorisee and not urgence) else 0.0
	var cible_f := 1.0 if urgence else consigne_frein
	if cible_f > 0.0:
		cible_t = 0.0 # jamais traction et freinage ensemble
	var pas_effort := dt * spec.jerk_service / maxf(spec.acceleration_max, 0.1)
	effort_traction = move_toward(effort_traction, cible_t, pas_effort)
	if urgence:
		effort_frein = move_toward(effort_frein, 1.0, dt * 4.0)
	else:
		effort_frein = move_toward(effort_frein, cible_f, pas_effort)

	var masse_eff := masse_kg * spec.coef_masses_tournantes
	var f_adherence := spec.adherence_sec * facteur_adherence * masse_kg * G
	# Traction : effort constant au démarrage, puis puissance constante.
	var f_max_traction := minf(spec.acceleration_max * masse_eff, f_adherence)
	var f_puissance := spec.puissance_max_w / maxf(vitesse, 1.0)
	var f_traction := effort_traction * minf(f_max_traction, f_puissance)
	if vitesse >= spec.vitesse_max_ms or (sens < 0.0 and vitesse >= VITESSE_RECUL_MAX):
		f_traction = 0.0
	# Freinage
	var decel := spec.freinage_urgence if urgence else spec.freinage_service_max
	var f_frein := minf(effort_frein * decel * masse_eff, f_adherence)
	# Résistances : roulement des pneus + air + pente
	var f_resist := spec.resistance_roulement * masse_kg * G + spec.resistance_aero * vitesse * vitesse
	var f_pente := masse_kg * G * pente_pour_mille / 1000.0 * sens

	# Frein de maintien : à l'arrêt, sans traction suffisante, le train ne bouge pas.
	if est_arrete():
		frein_maintien = f_traction <= 0.0 or f_traction <= f_pente + f_resist
	else:
		frein_maintien = false
	if frein_maintien:
		vitesse = 0.0
		acceleration = 0.0
		return

	var f_opposee := f_frein + f_resist
	acceleration = (f_traction - f_opposee - f_pente) / masse_eff
	var nouvelle := vitesse + acceleration * dt
	if nouvelle <= 0.0:
		# Arrêt pendant le pas : on n'autorise pas le recul.
		position += sens * vitesse * 0.5 * (vitesse / maxf(-acceleration, 0.001))
		vitesse = 0.0
		acceleration = 0.0
		return
	position += sens * (vitesse + nouvelle) * 0.5 * dt
	vitesse = nouvelle


## Distance de freinage estimée (m) depuis la vitesse actuelle, à décélération donnée.
func distance_freinage(deceleration: float) -> float:
	if deceleration <= 0.0:
		return INF
	var temps_mise_en_action := spec.freinage_service_max / spec.jerk_service * 0.5
	return vitesse * temps_mise_en_action + vitesse * vitesse / (2.0 * deceleration)


func vers_dict() -> Dictionary:
	return {"position": position, "vitesse": vitesse, "effort_traction": effort_traction,
		"effort_frein": effort_frein, "urgence": urgence, "sens": sens}


func depuis_dict(d: Dictionary) -> void:
	position = d.get("position", 0.0)
	vitesse = d.get("vitesse", 0.0)
	effort_traction = d.get("effort_traction", 0.0)
	effort_frein = d.get("effort_frein", 0.0)
	urgence = d.get("urgence", false)
	sens = -1.0 if float(d.get("sens", 1.0)) < 0.0 else 1.0
