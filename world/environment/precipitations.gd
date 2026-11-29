class_name Precipitations
extends Node3D
## Pluie et neige à l'air libre (particules CPU autour de la caméra) et gouttes sur le
## pare-brise (quad transparent devant les yeux du conducteur). Placé sous la caméra par
## Monde ; `regler(pluie, neige, dehors)` à chaque image (dehors : 0 tunnel → 1 air libre).

const NB_PLUIE := 700
const NB_NEIGE := 900

var _pluie: CPUParticles3D
var _neige: CPUParticles3D
var _vitre: MeshInstance3D
var _mat_vitre: ShaderMaterial
var _t := 0.0


func _init() -> void:
	name = "Precipitations"
	_pluie = _particules(NB_PLUIE, Vector2(0.012, 0.55), Color(0.75, 0.8, 0.86, 0.32), BaseMaterial3D.BILLBOARD_FIXED_Y)
	_pluie.lifetime = 1.4
	_pluie.direction = Vector3.DOWN
	_pluie.initial_velocity_min = 9.0
	_pluie.initial_velocity_max = 11.0
	_pluie.gravity = Vector3(0.0, -2.0, 0.0)
	_neige = _particules(NB_NEIGE, Vector2(0.05, 0.05), Color(0.95, 0.96, 1.0, 0.85), BaseMaterial3D.BILLBOARD_ENABLED)
	_neige.lifetime = 7.0
	_neige.direction = Vector3.DOWN
	_neige.spread = 25.0
	_neige.initial_velocity_min = 0.8
	_neige.initial_velocity_max = 1.5
	_neige.gravity = Vector3(0.3, -0.25, 0.1)
	add_child(_pluie)
	add_child(_neige)
	_mat_vitre = ShaderMaterial.new()
	_mat_vitre.shader = load("res://world/environment/pare_brise.gdshader") as Shader
	_mat_vitre.render_priority = 10
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 1.5)
	_vitre = MeshInstance3D.new()
	_vitre.name = "PareBrise"
	_vitre.mesh = q
	_vitre.material_override = _mat_vitre
	_vitre.position = Vector3(0.2, -0.1, -1.05)
	_vitre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vitre.visible = false
	add_child(_vitre)


static func _particules(nb: int, taille: Vector2, c: Color, billboard: BaseMaterial3D.BillboardMode) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = nb
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18.0, 1.0, 22.0)
	p.position = Vector3(0.0, 9.0, -12.0)
	var q := QuadMesh.new()
	q.size = taille
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.billboard_mode = billboard
	m.disable_fog = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -20, -40), Vector3(60, 40, 70))
	return p


## pluie, neige : 0 ou 1 (météo) ; dehors : 0 → 1 ; lumiere : couleur ambiante des gouttes.
func regler(pluie: float, neige: float, dehors: float, delta: float, lumiere: Vector3) -> void:
	_t += delta
	var pl := pluie > 0.5 and dehors > 0.5
	var ne := neige > 0.5 and dehors > 0.5
	if _pluie.emitting != pl:
		_pluie.emitting = pl
	if _neige.emitting != ne:
		_neige.emitting = ne
	_vitre.visible = pluie > 0.5 and dehors > 0.2
	if _vitre.visible:
		_mat_vitre.set_shader_parameter("pluie", clampf(dehors, 0.0, 1.0))
		_mat_vitre.set_shader_parameter("temps_pluie", fmod(_t, 1000.0))
		_mat_vitre.set_shader_parameter("lumiere", lumiere)
