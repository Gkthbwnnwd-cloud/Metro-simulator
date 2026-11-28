class_name EclairageMonde
extends RefCounted
## Éclairage simulé : uniformes globaux du shader commun, matériau unique,
## environnement (fond noir, brouillard de profondeur léger, halo léger).

const CHEMIN_SHADER := "res://world/environment/monde.gdshader"

static var _materiau: ShaderMaterial = null


## Uniformes globaux : nom → [type, valeur par défaut].
static func globaux() -> Dictionary:
	return {
		"metro_phare_g": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, -1000, 0)],
		"metro_phare_d": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, -1000, 0)],
		"metro_phare_dir": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, 0, -1)],
		"metro_phare_puissance": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
		"metro_luminosite": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0],
	}


## Crée les uniformes globaux s'ils n'existent pas (avant de charger le shader !).
static func preparer_globaux() -> void:
	var existants: Array[String] = []
	for nom in RenderingServer.global_shader_parameter_get_list():
		existants.append(str(nom))
	var g := globaux()
	for cle in g.keys():
		var nom: String = cle
		if not existants.has(nom):
			var def: Array = g[cle]
			RenderingServer.global_shader_parameter_add(StringName(nom), def[0], def[1])


static func materiau() -> ShaderMaterial:
	if _materiau == null:
		preparer_globaux()
		_materiau = ShaderMaterial.new()
		_materiau.shader = load(CHEMIN_SHADER) as Shader
	return _materiau


static func regler(param: String, valeur: Variant) -> void:
	RenderingServer.global_shader_parameter_set(StringName(param), valeur)


static func creer_environnement(eco: bool) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25, 0.25, 0.27)
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.05, 0.06)
	e.fog_light_energy = 1.0
	e.fog_density = 0.006
	e.fog_sky_affect = 0.0
	e.glow_enabled = not eco
	e.glow_intensity = 0.5
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.95
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	return e
