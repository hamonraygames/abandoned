extends Node3D
## A rigged character facing +Z, with "idle", one or more gaits and one-off actions.

const ACCELERATION := 9.0
const ONCE := ["reach", "pull", "throw", "sit_down", "stand_up", "lie_down", "rise", "bark"]

signal footfall              # a foot has just landed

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
var _arms := preload("res://arms.gd").new()
var _arm_tweens := {}

func _init(model: PackedScene, speed: float, gaits: Array) -> void:
	_speed = speed
	_gaits = gaits
	var body := model.instantiate()
	add_child(body)
	_blend_paintings(body)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0]
	if skeleton.find_bone("fore.L") != -1:
		skeleton.add_child(_arms)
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

## A one-pixel light edge, so the figure stands out from the ground.
func rim() -> void:
	var edge := ShaderMaterial.new()
	edge.shader = preload("res://actor_rim.gdshader")
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay:
			(mesh.material_overlay.next_pass as Material).next_pass = edge
		else:
			mesh.material_overlay = edge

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

## Crossfades into an animation and leaves it playing until the next move().
func pose(name: String, blend := 0.2, speed := 1.0) -> void:
	_velocity = Vector3.ZERO
	_acting = 0.0
	_anim.play(name, blend, speed)

## Plays a one-off action; it cannot walk until that is nearly over.
func act(name: String) -> void:
	_anim.play(name, 0.2)
	_anim.seek(0.0, true)
	# hand back before the end, or it snaps to standing before blending
	_acting = _anim.get_animation(name).length - 0.25
	_velocity = Vector3.ZERO

func acting() -> bool:
	return _acting > 0.0

## Where a hand ("L" or "R") is in the world right now.
func hand(side: String) -> Vector3:
	return _arms.hand[side]

func lean_in(on: bool) -> void:
	_arms.lean = on

## Where a hand would be if the clip alone moved it.
func animated_hand(side: String) -> Vector3:
	return _arms.animated[side]

func hips() -> Vector3:
	return on_bone("hips", skeleton.get_bone_global_rest(skeleton.find_bone("hips")).origin)

## A point fixed to a bone, given where it is on the standing model.
func on_bone(bone: String, at_rest: Vector3) -> Vector3:
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * skeleton.get_bone_global_rest(i).affine_inverse() * at_rest)

## Brings a hand onto `to` (a Callable giving a world point) and keeps it there until let_go().
func reach(side: String, to: Callable, seconds: float) -> void:
	_arms.target[side] = to
	_ease_arm(side, 1.0, seconds)
	await get_tree().create_timer(seconds).timeout

func let_go(side: String, seconds: float) -> void:
	_ease_arm(side, 0.0, seconds)

func _ease_arm(side: String, to: float, seconds: float) -> void:
	if _arm_tweens.has(side):
		_arm_tweens[side].kill()
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(w: float) -> void: _arms.weight[side] = w, _arms.weight[side], to, seconds)
	_arm_tweens[side] = tween

func standing_still() -> bool:
	return _velocity == Vector3.ZERO

## Walks there on its own. With `look` it keeps facing that way, even backwards.
## False if something stopped it well short.
func walk_to(spot: Vector3, can_stand: Callable, look := Vector3.INF) -> bool:
	var blocked := 0
	var walked := false
	while blocked < 15:
		var to := (spot - position) * Vector3(1, 0, 1)
		if to.length() < 0.07:
			break
		var before := position
		_acting = 0.0
		move(to.normalized() * clampf(to.length() * 2.5, 0.4, 1.0), get_process_delta_time(), can_stand, look)
		walked = true
		blocked = blocked + 1 if position.distance_to(before) < 0.001 else 0
		await get_tree().process_frame
	if walked:
		await _settle()
	return Vector2(spot.x - position.x, spot.z - position.z).length() < 0.25

## Turns on its feet to face a point.
func turn_to(point: Vector3) -> void:
	var want := atan2(point.x - position.x, point.z - position.z)
	if absf(angle_difference(rotation.y, want)) <= 0.02:
		return
	while absf(angle_difference(rotation.y, want)) > 0.02:
		rotation.y = rotate_toward(rotation.y, want, 4.5 * get_process_delta_time())
		_anim.play("walk" + carry, 0.2, 0.7)
		await get_tree().process_frame
	await _settle()

## Comes to rest, so the next crossfade starts from a standing pose.
func _settle() -> void:
	pose("idle" + carry, 0.2)
	await get_tree().create_timer(0.2).timeout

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
	if landed:
		footfall.emit()
	return landed

static func _blend_paintings(body: Node) -> void:
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2:
				var blended := ShaderMaterial.new()
				blended.shader = preload("res://character.gdshader")
				blended.set_shader_parameter("sheet", mesh.mesh.surface_get_material(i).albedo_texture)
				mesh.set_surface_override_material(i, blended)
