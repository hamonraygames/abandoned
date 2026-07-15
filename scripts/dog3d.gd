extends Node3D
## The stray dog (rigged GLB — proper skeleton, so he actually walks/runs, not
## slides). He is NOT timid at first: this is his place, and he defends it. He
## charges the man, barks in his face, lunges and headbutts, backs off, charges
## again — aggressive. Only when the man drives him off (throws something, or
## pushes right into him) does he break and bolt into the rain. (Ove & the cat.)

const MODEL := "res://assets/models/world/dog.glb"
const MODEL_SCALE := 0.35
const DETECT_RANGE := 5.5     # man this close → the dog rouses and confronts him
const STANDOFF := 2.2         # beyond this he charges in
const LUNGE := 1.2            # inside this he lunges/headbutts then backs off
const BREAK_DIST := 0.85      # man pushes THIS close → the dog breaks and flees
const CHARGE_SPEED := 3.8
const RETREAT_SPEED := 3.2
const FLEE_SPEED := 4.2
const NATURAL_WALK := 1.4
const NATURAL_RUN := 3.6
const TURN := 12.0

enum State { GUARD, AGGRO, FLEE, GONE }

var man: Node3D            # assigned by game.gd
var home: Vector3          # the dog's spot under the tree (assigned by game.gd)
var state := State.GUARD
var fled := false          # read by the intro director

var _flee_target := Vector3.ZERO
var _mode := "hold"        # charge / lunge / hold — picks the animation
var _bark_t := 1.2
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
	var to_man := man.position - position
	to_man.y = 0.0
	_mode = "hold"

	match state:
		State.GUARD:
			position = position.lerp(home, minf(1.0, 2.0 * dt))
			_face_toward(to_man)
			_bark(dt, _gain(d), 2.2)
			if d < DETECT_RANGE:
				state = State.AGGRO
				Blackboard.set_flag("dog_agitated", true)
		State.AGGRO:
			_face_toward(to_man)                       # always in the man's face
			if d < BREAK_DIST:
				spook()                                 # pushed too far — he breaks
			elif d > STANDOFF:
				position += to_man.normalized() * CHARGE_SPEED * dt   # charge in
				_mode = "charge"
			elif d < LUNGE:
				position -= to_man.normalized() * RETREAT_SPEED * dt  # lunge, back off
				_mode = "lunge"
			_bark(dt, _gain(d), 0.5)                    # frantic, aggressive barking
		State.FLEE:
			var to := _flee_target - position
			to.y = 0.0
			if to.length() < 0.5:
				state = State.GONE
				_gone_t = 0.0
			else:
				position += to.normalized() * FLEE_SPEED * dt
				_face_toward(to)
				_mode = "charge"
			_bark(dt, _gain(d), 0.9)
		State.GONE:
			_gone_t += dt
			Blackboard.approach("dog_distance", 1.0, 0.5, dt)
			if _gone_t < 7.0:
				_bark(dt, _gain(d), 2.8)
			else:
				Blackboard.set_flag("dog_agitated", false)

	_animate(dt)
	if _model:
		_model.rotation.y = lerp_angle(_model.rotation.y, _face, minf(1.0, TURN * dt))

## Drive the clip from what he's doing + how fast he's actually moving (no slide).
func _animate(dt: float) -> void:
	var ground := (position - _prev_pos).length() / maxf(dt, 0.0001)
	_prev_pos = position
	if not _anim:
		return
	if _mode == "lunge":
		_play(["Headbutt"])
		_anim.speed_scale = 1.3
	elif ground > 1.9:
		_play(["Run"])
		_anim.speed_scale = clampf(ground / NATURAL_RUN, 0.7, 1.8)
	elif ground > 0.08:
		_play(["Walk"])
		_anim.speed_scale = clampf(ground / NATURAL_WALK, 0.7, 2.0)
	else:
		_play(["Idle"])
		_anim.speed_scale = 1.0

## Called when the man throws something at him (or pushes too close): he bolts.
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
	return remap(clampf(d, 1.5, 16.0), 1.5, 16.0, -5.0, -42.0)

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

## Clips ship prefixed by armature ("AnimalArmature|...|Walk") — match the part
## after the last "|", exact first so "Idle" never resolves to "Idle_Eating".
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
		_anim.play(name, 0.15)
		_cur_anim = name
