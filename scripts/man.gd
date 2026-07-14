extends Node2D
## The man — a lone silhouette in a long coat, backlit by the moon. Movement, the
## two verbs (carry the board, shelter in the cabin doorway), and a quiet walk bob.
## He is meant to read as distant and alone; the frame dwarfs him.

const SPEED := 52.0
const PICK_RANGE := 30.0
const CORNER_RANGE := 36.0
const SCALE := 2.0

var board: Node2D          # assigned by world.gd
var corner: Node2D         # assigned by world.gd
var carrying := false
var seated := false
var facing := 1.0
var _spr: Sprite2D
var _bob := 0.0

func _ready() -> void:
	_spr = Sprite2D.new()
	_spr.scale = Vector2(SCALE, SCALE)
	_spr.centered = false
	add_child(_spr)
	_set_tex(Art.man_idle())

func _process(dt: float) -> void:
	var target := 1.0 if Blackboard.get_flag("sheltered") else 0.0
	var rate := 1.2 if seated else 0.4
	Blackboard.approach("man_ease", target, rate, dt)

	if seated:
		_set_tex(Art.man_sit())
		return

	var v := Vector2.ZERO
	if _key(KEY_A, KEY_LEFT): v.x -= 1.0
	if _key(KEY_D, KEY_RIGHT): v.x += 1.0
	if _key(KEY_W, KEY_UP): v.y -= 1.0
	if _key(KEY_S, KEY_DOWN): v.y += 1.0

	var moving := v != Vector2.ZERO
	if moving:
		v = v.normalized()
		position += v * SPEED * dt
		if v.x != 0.0:
			facing = signf(v.x)
		_bob += dt * 8.0
	else:
		_bob = 0.0

	if carrying:
		board.position = position + Vector2(0, -30)

	_set_tex(Art.man_idle())
	_spr.flip_h = facing < 0.0
	_spr.offset.y = _base_off_y + (sin(_bob) * -1.0 if moving else 0.0)

func _key(a: int, b: int) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

var _base_off_y := 0.0

func _set_tex(t: Texture2D) -> void:
	if _spr.texture == t:
		return
	_spr.texture = t
	_base_off_y = -t.get_height() * SCALE
	_spr.offset = Vector2(-t.get_width() * SCALE * 0.5, _base_off_y)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			_toggle_board()
		elif event.keycode == KEY_SPACE:
			_toggle_sit()

func _toggle_board() -> void:
	if seated:
		return
	if carrying:
		if position.distance_to(corner.position) < CORNER_RANGE:
			board.position = corner.position + Vector2(0, -18)
			carrying = false
			Blackboard.set_flag("board_placed", true)
		else:
			board.position = position + Vector2(0, -2)
			carrying = false
			Blackboard.set_flag("board_placed", false)
	elif position.distance_to(board.position) < PICK_RANGE:
		carrying = true
		Blackboard.set_flag("board_placed", false)

func _toggle_sit() -> void:
	if seated:
		seated = false
		Blackboard.set_flag("man_seated", false)
	elif not carrying and position.distance_to(corner.position) < CORNER_RANGE:
		position = corner.position
		seated = true
		Blackboard.set_flag("man_seated", true)
