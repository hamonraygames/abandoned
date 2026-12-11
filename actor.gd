extends Node3D
## A rigged character facing +Z, with "idle", one or more gaits and one-off actions.

const ACCELERATION := 9.0
const ONCE := ["reach", "pickup", "throw", "take_out", "bark", "sit_down"]

var rest := "idle"           # what it does while standing
var carry := ""              # added to walking and standing, e.g. "_light"
var turn_speed := 10.0       # radians a second
var on_four_legs := false     # walks a curve to turn, and steps round when standing
var _turning := false
var skeleton: Skeleton3D
var _speed: float
var _gaits: Array            # [name, metres per cycle, used up to this speed], slowest first
var _anim: AnimationPlayer
var _velocity := Vector3.ZERO
var _half := 0
var _acting := 0.0

func _init(model: PackedScene, speed: float, gaits: Array) -> void:
	_speed = speed
	_gaits = gaits
	var body := model.instantiate()
	add_child(body)
	_blend_paintings(body)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0]
	for name in _anim.get_animation_list():
		_anim.get_animation(name).loop_mode = Animation.LOOP_NONE if name in ONCE else Animation.LOOP_LINEAR

func _ready() -> void:
	_anim.play("idle")

func _process(dt: float) -> void:
	_acting -= dt

func brighten(lift: float) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var blended := mesh.get_surface_override_material(0) as ShaderMaterial
		if blended:
			blended.set_shader_parameter("lift", lift)

## Shows his shape as a thin line through whatever hides him.
func outline_when_hidden() -> void:
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://hidden_mask.gdshader")
	mask.render_priority = 1
	var rim := ShaderMaterial.new()
	rim.shader = preload("res://hidden_outline.gdshader")
	rim.render_priority = 2
	mask.next_pass = rim
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = mask

## Holds a looping pose until the next move().
func settle(name: String, blend := 0.2) -> void:
	_velocity = Vector3.ZERO
	_acting = 0.0
	_anim.play(name, blend)

## Plays a one-off action; it cannot walk until that has finished.
func act(name: String, backwards := false) -> void:
	_anim.play(name, 0.12, -1.0 if backwards else 1.0, backwards)
	_anim.seek(_anim.get_animation(name).length if backwards else 0.0, true)
	_acting = _anim.get_animation(name).length
	_velocity = Vector3.ZERO

func acting() -> bool:
	return _acting > 0.0

func face(point: Vector3, dt: float) -> void:
	var to := point - position
	if Vector2(to.x, to.z).length_squared() > 0.0000000001:
		rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), turn_speed * dt)

## `direction` is 0..1 long. With `look` it keeps facing there, stepping backwards if need be.
## Returns true on each footfall.
func move(direction: Vector3, dt: float, can_stand: Callable, look := Vector3.INF) -> bool:
	if acting():
		return false
	_velocity = _velocity.move_toward(direction * _speed, ACCELERATION * dt)
	var step := _velocity * dt
	# straight on if possible, otherwise slide along whatever is in the way
	for turn: float in [0.0, 0.7, -0.7, 1.35, -1.35]:
		var part := step.rotated(Vector3.UP, turn) * cos(turn)
		if part.length() > 0.00001 and can_stand.call(position + part):
			face(position + part if look == Vector3.INF else look, dt)
			if on_four_legs and look == Vector3.INF:
				# goes where its body points, not sideways
				var forward := Vector3(sin(rotation.y), 0, cos(rotation.y))
				var ahead := forward * part.length() * maxf(0.35, forward.dot(part.normalized()))
				if can_stand.call(position + ahead):
					part = ahead
			position += part
			var backwards := look != Vector3.INF and part.dot(basis.z) < 0.0
			return _animate(part.length(), dt, backwards)
	_velocity = Vector3.ZERO
	if look != Vector3.INF and _step_round(look, dt):
		return false
	_anim.play(rest + carry, 0.3)
	return false

## Turns towards `look` on moving legs. Small angles are left alone.
func _step_round(look: Vector3, dt: float) -> bool:
	var off := absf(angle_difference(rotation.y, atan2(look.x - position.x, look.z - position.z)))
	_turning = off > (0.1 if _turning else 0.55)
	if _turning:
		face(look, dt)
		_anim.play("turn", 0.2)
	return _turning

## Plays the gait at the rate that keeps planted feet still on the ground.
func _animate(distance: float, dt: float, backwards: bool) -> bool:
	var speed := distance / dt
	var gait: Array = _gaits[-1]
	for candidate: Array in _gaits:
		if speed <= candidate[2]:
			gait = candidate
			break
	var name: String = gait[0] + carry
	var cycle := _anim.get_animation(name).length
	var rate: float = speed / (gait[1] * scale.x) * cycle
	_anim.play(name, 0.2, -rate if backwards else rate)
	# feet land at the start and the middle of the cycle
	var half := int(_anim.current_animation_position / cycle * 2.0)
	var landed := half != _half
	_half = half
	return landed

static func _blend_paintings(body: Node) -> void:
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2:
				var blended := ShaderMaterial.new()
				blended.shader = preload("res://character.gdshader")
				blended.set_shader_parameter("sheet", mesh.mesh.surface_get_material(i).albedo_texture)
				mesh.set_surface_override_material(i, blended)
