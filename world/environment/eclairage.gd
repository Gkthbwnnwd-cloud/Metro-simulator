class_name EclairageMonde
extends RefCounted
## Éclairage simulé du monde (contrat : docs/contrats/rendu.md).
## Un seul ShaderMaterial partagé (monde.gdshader, textures générées par
## tools/textures/generer_textures.py), uniformes globaux des phares, lampes de tunnel,
## environnement (fond noir, halo léger et net).

const CHEMIN_SHADER := "res://world/environment/monde.gdshader"
const DOSSIER_TEXTURES := "res://assets/textures/"
## Paramètre du shader → fichier de texture (sans extension).
const TEXTURES := {
	"tex_maconnerie": "maconnerie",
	"tex_maconnerie_n": "maconnerie_normales",
	"tex_carrelage": "carrelage",
	"tex_carrelage_n": "carrelage_normales",
	"tex_beton": "beton",
	"tex_acier": "acier",
	"tex_bois": "bois",
	"tex_dalles": "dalles",
	"tex_piste": "piste",
}
const NB_LAMPES := 8
## Position d'une lampe absente : très loin sous la voie (aucune lumière).
const LAMPE_ABSENTE := Vector3(0.0, -10000.0, 0.0)

## Adaptation de l'œil : exposition visée dans le noir du tunnel (un peu plus ouverte) et en
## station ou à l'air libre (1 = neutre), temps de réponse (s) en entrant dans la lumière
## (rapide) et dans le noir (plus lent), comme l'œil du conducteur.
const EXPO_TUNNEL := 1.18
const EXPO_LUMIERE := 1.0
const TAU_VERS_LUMIERE := 0.8
const TAU_VERS_NOIR := 2.5

static var _materiau: ShaderMaterial = null
static var _exposition := 1.0
static var _environnement: Environment = null


## Uniformes globaux : nom → [type, valeur par défaut] (pour mémoire et tests ;
## ils sont déclarés dans project.godot, section [shader_globals]).
static func globaux() -> Dictionary:
	return {
		"metro_phare_g": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, -1000, 0)],
		"metro_phare_d": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, -1000, 0)],
		"metro_phare_dir": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, 0, -1)],
		"metro_phare_puissance": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
		"metro_luminosite": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0],
	}


## Conservé pour compatibilité : les globaux viennent de project.godot
## (les créer à l'exécution n'est possible que dans l'éditeur).
static func preparer_globaux() -> void:
	pass


## Matériau partagé par tous les morceaux du monde (créé une seule fois).
static func materiau() -> ShaderMaterial:
	if _materiau == null:
		_materiau = ShaderMaterial.new()
		_materiau.shader = load(CHEMIN_SHADER) as Shader
		for param in TEXTURES:
			var chemin: String = DOSSIER_TEXTURES + str(TEXTURES[param]) + ".png"
			if ResourceLoader.exists(chemin):
				_materiau.set_shader_parameter(param, load(chemin) as Texture2D)
			else:
				push_warning("Texture absente : " + chemin)
		regler_lampes(PackedVector3Array())
	return _materiau


## Paramètre d'éclairage. Les noms « metro_* » sont des uniformes globaux
## (phares, luminosité du tunnel) ; les autres sont des paramètres du matériau
## partagé (brouillard_densite, distance_visible, relief, lampes_puissance).
static func regler(param: String, valeur: Variant) -> void:
	if param.begins_with("metro_"):
		RenderingServer.global_shader_parameter_set(StringName(param), valeur)
	else:
		materiau().set_shader_parameter(StringName(param), valeur)


## Positions (repère du monde) des lampes de tunnel les plus proches du train.
## Au-delà de 8, les suivantes sont ignorées ; les places vides sont éteintes.
static func regler_lampes(positions: PackedVector3Array) -> void:
	var tableau := PackedVector3Array()
	tableau.resize(NB_LAMPES)
	for i in NB_LAMPES:
		tableau[i] = positions[i] if i < positions.size() else LAMPE_ABSENTE
	if _materiau == null:
		materiau()
	_materiau.set_shader_parameter("lampes", tableau)


## Lumière d'appoint à pied (uniforme « appoint » de monde.gdshader) : 0 en cabine.
const APPOINT_PIETON := 0.22
const APPOINT_PORTEE := 30.0 # m autour de l'œil


static func regler_appoint(valeur: float) -> void:
	if _materiau == null:
		materiau()
	_materiau.set_shader_parameter("appoint", maxf(valeur, 0.0))
	_materiau.set_shader_parameter("appoint_portee", APPOINT_PORTEE)


static func appoint() -> float:
	if _materiau == null:
		return 0.0
	var v: Variant = _materiau.get_shader_parameter("appoint")
	return float(v) if v != null else 0.0


## Exposition visée selon la zone de la tête ("tunnel", "station", "air_libre").
static func exposition_cible(zone: String) -> float:
	return EXPO_TUNNEL if zone == "tunnel" else EXPO_LUMIERE


## Fait tendre l'exposition vers celle de la zone (filtre du premier ordre) ; renvoie la
## valeur appliquée au matériau partagé (uniforme « exposition » de monde.gdshader).
static func adapter_exposition(zone: String, delta: float) -> float:
	var cible := exposition_cible(zone)
	var tau := TAU_VERS_LUMIERE if cible < _exposition else TAU_VERS_NOIR
	if delta <= 0.0:
		_exposition = cible
	else:
		_exposition = lerpf(_exposition, cible, 1.0 - exp(-delta / tau))
	if _materiau != null:
		_materiau.set_shader_parameter("exposition", _exposition)
	return _exposition


## Environnement : fond noir, pas de brouillard Godot (calculé dans le shader),
## halo léger et net sur les seules parties émissives (seuil haut, petits niveaux).
## `qualite` : "economie", "normal", "beau" ou "auto" ; un booléen (ancien appel,
## vrai = économie) est encore accepté.
static func creer_environnement(qualite: Variant = "normal") -> Environment:
	var niveau := "normal"
	if qualite is bool:
		niveau = "economie" if qualite else "normal"
	elif qualite is String or qualite is StringName:
		niveau = str(qualite)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Linéaire : les feux rouges et verts restent saturés (pas de virage au blanc).
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.fog_enabled = false
	e.glow_enabled = niveau != "economie"
	e.glow_normalized = false
	e.glow_intensity = 0.45
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.6 # seuls les feux et lampes très lumineux font un halo
	e.glow_hdr_scale = 1.5
	e.glow_hdr_luminance_cap = 6.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# Seulement les petits niveaux : halo serré autour des lampes, pas de voile.
	for i in 7:
		e.set_glow_level(i, 0.0)
	e.set_glow_level(0, 0.6)
	e.set_glow_level(1, 0.8)
	e.set_glow_level(2, 0.35)
	_environnement = e
	return e


## Dernier environnement créé (QualiteGraphique y règle le halo).
static func environnement() -> Environment:
	return _environnement


## Réglages de qualité côté rendu : halo, brouillard, relief, distance visible.
static func appliquer_qualite(halo: bool, brouillard: float, avec_relief: bool, distance: float) -> void:
	if _environnement != null:
		_environnement.glow_enabled = halo
	regler("brouillard_densite", brouillard)
	regler("relief", 1.0 if avec_relief else 0.0)
	regler("distance_visible", distance)
