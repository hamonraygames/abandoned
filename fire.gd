extends Node
## The hearth: nothing burns, and nothing smokes, until he lights it.

var laid := false           # is there wood in it?
var lit := false
var strength := 0.0          # 0 cold, 1 burning well; the chimney smoke follows it
var _flames := CPUParticles3D.new()
var _glow := OmniLight3D.new()
var _logs: Node3D = preload("res://logs.gd").make(5, 0.42)
var _clock := 0.0

func _init(world: Node3D, at: Vector3, dot: Texture2D) -> void:
	var tongue := QuadMesh.new()
	tongue.size = Vector2(0.22, 0.3)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = dot
	tongue.material = paint
	_flames.mesh = tongue
	_flames.position = at
	_flames.amount = 40
	_flames.lifetime = 0.7
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flames.emission_box_extents = Vector3(0.18, 0.02, 0.05)
	_flames.direction = Vector3.UP
	_flames.spread = 8.0
	_flames.gravity = Vector3.ZERO
	_flames.initial_velocity_min = 0.25
	_flames.initial_velocity_max = 0.6
	var cooling := Gradient.new()
	cooling.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	cooling.colors = PackedColorArray([Color(1.0, 0.8, 0.35, 0.9), Color(1.0, 0.4, 0.1, 0.7), Color(0.6, 0.1, 0.05, 0.0)])
	_flames.color_ramp = cooling
	_flames.emitting = false
	world.add_child(_flames)

	_glow.light_color = Color(1.0, 0.55, 0.22)
	_glow.omni_range = 6.0
	_glow.shadow_enabled = true
	_glow.position = at + Vector3(0, 0.35, 0)
	_glow.visible = false
	world.add_child(_glow)

	_logs.position = at + Vector3(0, -0.06, 0)
	_logs.visible = false
	world.add_child(_logs)

func lay() -> void:
	laid = true
	_logs.visible = true

func light() -> void:
	lit = true
	_flames.emitting = true
	_glow.visible = true

func _process(dt: float) -> void:
	if not lit:
		return
	_clock += dt
	strength = minf(1.0, strength + dt * 0.25)
	_glow.light_energy = (0.8 + 2.0 * strength) * (1.0 + 0.1 * sin(_clock * 13.0) + 0.06 * sin(_clock * 29.0))
