extends Node3D
## The stray dog (Quaternius, rigged). He was here first — the dry patch under the
## old tree is HIS. When the man comes he doesn't just run: he gets scared, barks
## AT the man and circles him, agitated — until the man throws something, and only
## then does he bolt into the rain, the barking thinning until it's gone. The
## abandoned man drives off someone smaller. (Ove and the cat: hate first.)

const MODEL := "res://assets/models/world/Dog.fbx"
const MODEL_SCALE := 0.08
const HARASS_RANGE := 4.5      # man this close → the dog starts circling & barking
const CIRCLE_RADIUS := 2.3     # how far out he orbits the man
const CIRCLE_SPEED := 1.2      # orbit angular speed (rad/s)
const HARASS_MOVE := 3.4       # how fast he scrabbles around
const FLEE_SPEED := 3.4        # frightened trot once spooked
const NATURAL_DOG := 1.5       # ground speed the walk clip reads natural at
const TURN := 10.0

enum State { GUARD, HARASS, FLEE, GONE }

var man: Node3D            # assigned by game.gd
var home: Vector3          # the dog's spot under the tree (assigned by game.gd)
var state := State.GUARD
var fled := false          # read by the intro director

var _flee_target := Vector3.ZERO
var _harass_a := 0.0
var _bark_t := 1.4
var _gone_t := 0.0
var _model: Node3D
var _anim: AnimationPlayer
var _face := 0.0
var _cur_anim := ""
var _prev_pos := Vector3.ZERO

func _ready() -> void:
	var ps := load(MODEL) as PackedScene
	if ps:
		_model = ps.instantiate()
		_model.scale = Vector3.ONE * MODEL_SCALE
		add_child(_model)
		_anim = _find_anim(_model)
	_play(["Idle"])
	_prev_pos = position

func _process(dt: float) -> void:
	if not man:
		return
	var d := position.distance_to(man.position)

	match state:
		State.GUARD:
			position = position.lerp(home, minf(1.0, 2.0 * dt))
			_face_toward(man.position - position)
			_bark(dt, _gain(d), 2.4)
			if d < HARASS_RANGE:
				state = State.HARASS
				Blackboard.set_flag("dog_agitated", true)
				_harass_a = atan2(position.z - man.position.z, position.x - man.position.x)
		State.HARASS:
			# scared but defiant — orbit the man, barking AT him, until he throws
			_harass_a += dt * CIRCLE_SPEED
			var orbit := man.position + Vector3(cos(_harass_a), 0, sin(_harass_a)) * CIRCLE_RADIUS
			var to := orbit - position
			to.y = 0.0
			if to.length() > 0.02:
				position += to.normalized() * minf(to.length(), HARASS_MOVE * dt)
			_face_toward(man.position - position)     # bark at him, not where he runs
			_bark(dt, _gain(d), 0.55)                  # frantic, close barking
		State.FLEE:
			var to := _flee_target - position
			to.y = 0.0
			if to.length() < 0.5:
				state = State.GONE
				_gone_t = 0.0
			else:
				var dir := to.normalized()
				position += dir * FLEE_SPEED * dt
				_face_toward(dir)
			_bark(dt, _gain(d), 0.9)
		State.GONE:
			_gone_t += dt
			Blackboard.approach("dog_distance", 1.0, 0.5, dt)
			if _gone_t < 7.0:
				_bark(dt, _gain(d), 2.8)
			else:
				Blackboard.set_flag("dog_agitated", false)

	# drive legs from real ground speed so he trots instead of sliding
	var ground := (position - _prev_pos).length() / maxf(dt, 0.0001)
	if ground > 0.05:
		_play(["Walking", "Walk"])
		if _anim: _anim.speed_scale = clampf(ground / NATURAL_DOG, 0.6, 2.4)
	else:
		_play(["Idle"])
		if _anim: _anim.speed_scale = 1.0
	_prev_pos = position

	if _model:
		_model.rotation.y = lerp_angle(_model.rotation.y, _face, minf(1.0, TURN * dt))

## Called by the director when the man throws something at him: he bolts.
func spook() -> void:
	if state == State.FLEE or state == State.GONE:
		return
	state = State.FLEE
	fled = true
	var away := position - man.position
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3(1, 0, 0.5)
	_flee_target = position + away.normalized() * 16.0
	_bark_t = 0.0

func _gain(d: float) -> float:
	return remap(clampf(d, 2.0, 16.0), 2.0, 16.0, -6.0, -42.0)

func _bark(dt: float, gain_db: float, interval: float) -> void:
	_bark_t -= dt
	if _bark_t <= 0.0:
		_bark_t = interval * randf_range(0.85, 1.18)
		Audio.play_bark(gain_db)

func _face_toward(v: Vector3) -> void:
	v.y = 0.0
	if v.length() > 0.01:
		_face = atan2(v.x, v.z)

func _find_anim(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for c in root.get_children():
		var found := _find_anim(c)
		if found:
			return found
	return null

func _play(keys: Array) -> void:
	if not _anim:
		return
	var list := _anim.get_animation_list()
	for k in keys:
		for name in list:
			if name.nocasecmp_to(k) == 0:
				_switch(name); return
	for k in keys:
		for name in list:
			if name.findn(k) != -1:
				_switch(name); return

func _switch(name: String) -> void:
	if _cur_anim != name:
		_anim.play(name, 0.2)
		_cur_anim = name
