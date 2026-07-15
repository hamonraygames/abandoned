extends CharacterBody3D
## The man — a lean, normally-proportioned rigged figure (Quaternius base rig: no
## weapons, no chibi bulk), darkened to a cold silhouette. A CharacterBody3D so he
## collides with the world (can't walk through the barn). He shelters under the old
## tree; he reads as small and alone. He is sad: he only ever walks, never runs.

const MODEL := "res://assets/models/char/base.glb"
# He is sad and heavy. At the start he only trudges (purpose = 0); as he finds a
# reason across the game, `purpose` rises and he moves faster. He never runs.
const SPEED_HEAVY := 1.5
const SPEED_LIGHT := 3.0
# The ground speed the walk clip reads natural at (speed_scale 1.0). Playback is
# locked to actual ground speed / this, so the feet always plant — no sliding.
const NATURAL_WALK := 2.0
const TURN := 6.0
const CORNER_RANGE := 2.4
const MODEL_SCALE := 0.72   # base rig is ~1.83u tall -> a ~1.3u figure
# pick-up / charge-throw: tap E near a thing to lift it; while holding, HOLD E to
# charge and release to throw (longer = harder/further), a quick tap just drops it.
const PICK_RANGE := 1.9
const HOLD_OFFSET := Vector3(0.2, 0.9, 0.25)
const DROP_TIME := 0.18     # release under this = drop at feet
const MAX_CHARGE := 0.9     # seconds to a full-power throw
const MIN_POWER := 4.0
const MAX_POWER := 11.0

signal thrown(node: Node3D, from_pos: Vector3, dir: Vector3, power: float)

var corner: Vector3        # assigned by game.gd
var seated := false
var locked := false        # intro director drives position; ignore player input
var _held: Node3D = null
var _charging := false
var _charge_t := 0.0

var _model: Node3D
var _anim: AnimationPlayer
var _face := 0.0           # target yaw
var _cur_anim := ""
var _prev_pos := Vector3.ZERO

func _ready() -> void:
	# top-down movement: no gravity/floor logic, every hit is a wall to slide along
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.2
	shape.shape = cap
	shape.position = Vector3(0, 0.6, 0)
	add_child(shape)

	var ps := load(MODEL) as PackedScene
	_model = ps.instantiate()
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	_hide_weapons(_model)
	_darken(_model)
	_anim = _find_anim(_model)
	_play(["Idle"])
	_prev_pos = position

func _physics_process(dt: float) -> void:
	Blackboard.approach("man_ease", 1.0 if Blackboard.get_flag("sheltered") else 0.0,
		1.2 if seated else 0.4, dt)

	if seated:
		Audio.set_walking(false)
		if _anim: _anim.speed_scale = 1.0
		_play(["Sitting_Idle", "Sitting", "Idle"])
		return

	var purpose: float = Blackboard.get_flag("purpose")
	var moving := false
	var ground := 0.0          # actual metres/sec this frame — drives anim speed
	if locked:
		# the director tweened our position; infer motion + facing from the delta
		var delta := position - _prev_pos
		delta.y = 0.0
		ground = delta.length() / maxf(dt, 0.0001)
		moving = ground > 0.05
		velocity = Vector3.ZERO
		if moving:
			_face = atan2(delta.x, delta.z)
	else:
		var v := Vector3.ZERO
		if _key(KEY_A, KEY_LEFT): v.x -= 1.0
		if _key(KEY_D, KEY_RIGHT): v.x += 1.0
		if _key(KEY_W, KEY_UP): v.z -= 1.0
		if _key(KEY_S, KEY_DOWN): v.z += 1.0
		if v != Vector3.ZERO:
			v = v.normalized()
			velocity = v * lerpf(SPEED_HEAVY, SPEED_LIGHT, purpose)
			move_and_slide()
			ground = get_real_velocity().length()   # actual speed after walls
			moving = ground > 0.05
			_face = atan2(v.x, v.z)
		else:
			velocity = Vector3.ZERO

	if moving:
		_play(["Walk"])
		# lock stride to ground speed so his feet never slide
		if _anim: _anim.speed_scale = clampf(ground / NATURAL_WALK, 0.5, 1.3)
	else:
		_play(["Idle"])
		if _anim: _anim.speed_scale = 1.0
	Audio.set_walking(moving, ground)

	# ease the model's facing toward travel direction
	_model.rotation.y = lerp_angle(_model.rotation.y, _face, minf(1.0, TURN * dt))
	_prev_pos = position

	# charging a throw: accumulate hold time (the held object trails a wind-up)
	if _charging:
		_charge_t = minf(_charge_t + dt, MAX_CHARGE)
		if is_instance_valid(_held):
			var pull := lerpf(0.0, -0.35, _charge_t / MAX_CHARGE)
			_held.position = HOLD_OFFSET + Vector3(0, 0, pull)

func _key(a: int, b: int) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

func _input(event: InputEvent) -> void:
	if locked:
		return
	if event is InputEventKey and not event.echo:
		if event.keycode == KEY_E:
			if event.pressed: _e_press()
			else: _e_release()
		elif event.keycode == KEY_SPACE and event.pressed:
			_toggle_sit()

func _e_press() -> void:
	if seated:
		return
	if _held == null:
		_try_pickup()
	else:
		_charging = true         # start winding up a throw
		_charge_t = 0.0

## Release E: a quick tap drops it at your feet, a longer hold throws it — power
## scales with how long you held.
func _e_release() -> void:
	if _held == null or not _charging:
		return
	var forward := Vector3(sin(_face), 0, cos(_face))
	var power := 0.0
	if _charge_t >= DROP_TIME:
		power = clampf(remap(_charge_t, DROP_TIME, MAX_CHARGE, MIN_POWER, MAX_POWER),
			MIN_POWER, MAX_POWER)
	thrown.emit(_held, _held.global_position, forward, power)
	_held = null
	_charging = false

func _try_pickup() -> void:
	var best: Node3D = null
	var best_d := PICK_RANGE
	for n in get_tree().get_nodes_in_group("pickable"):
		if not is_instance_valid(n):
			continue
		var dd: float = global_position.distance_to(n.global_position)
		if dd < best_d:
			best_d = dd
			best = n
	if best:
		best.remove_from_group("pickable")   # can't re-pick while it's in hand
		best.reparent(self)
		best.position = HOLD_OFFSET
		_held = best

func _toggle_sit() -> void:
	if seated:
		seated = false
		Blackboard.set_flag("man_seated", false)
	elif _held == null and position.distance_to(corner) < CORNER_RANGE:
		position = corner
		seated = true
		Blackboard.set_flag("man_seated", true)

# --- animation ---------------------------------------------------------------

func _find_anim(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for c in root.get_children():
		var found := _find_anim(c)
		if found:
			return found
	return null

## Play the best-matching clip for `keys`. Clips ship prefixed by their armature
## ("Rig|Idle"), so match the part AFTER the last "|" — exact first, so "Idle"
## resolves to "Rig|Idle" and never to "Rig|Crouch_Idle" or "Rig|Sitting_Idle".
func _play(keys: Array) -> void:
	if not _anim:
		return
	var list := _anim.get_animation_list()
	for k in keys:
		for name in list:
			if _clip_key(name).nocasecmp_to(k) == 0:
				_switch(name); return
	for k in keys:
		for name in list:
			if _clip_key(name).findn(k) != -1:
				_switch(name); return

func _clip_key(name: String) -> String:
	var i := name.rfind("|")
	return name.substr(i + 1) if i >= 0 else name

func _switch(name: String) -> void:
	if _cur_anim != name:
		_anim.play(name, 0.2)
		_cur_anim = name

## The original art direction (see art.gd): a near-black figure bitten out of the
## cold haze, edged by the moon. Override the KayKit cartoon shading with one
## muted dark cloak colour so he reads as a lone silhouette, not a bright rogue.
func _darken(root: Node) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.21, 0.27)    # cold dark cloak, moon-rimmed
	mat.roughness = 0.9
	mat.metallic = 0.0
	for c in root.get_children():
		if c is MeshInstance3D and c.visible:
			c.material_override = mat
		_darken(c)

## KayKit character GLBs can ship held weapon/quiver meshes; a lone wanderer
## carries none. Hide anything that reads as a weapon.
func _hide_weapons(root: Node) -> void:
	for c in root.get_children():
		if c is MeshInstance3D:
			var n := c.name.to_lower()
			for w in ["crossbow", "bow", "dagger", "sword", "axe", "quiver", "arrow", "shield", "wand", "staff", "spellbook"]:
				if n.contains(w):
					c.visible = false
					break
		_hide_weapons(c)
