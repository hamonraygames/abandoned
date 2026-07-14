extends Node2D
## The vertical slice, art-directed: a lone figure in a dark, gloomy, foggy world.
## A wrecked cabin leans to the left, a tall gnarled tree looms on the right, the
## man is small in the gap between them, rain falls, fog drifts, a cold moon hangs
## low. The one warm thing — a light in the cabin doorway — is held back until he
## shelters there.
##
## Layers are stacked by explicit z_index (no y-sort) for full cinematic control.

const VIEW := Vector2(480, 270)
const HORIZON := 168

const CABIN_POS := Vector2(44, 70)          # top-left of the 200x130 cabin
const TREE_BASE := Vector2(384, 206)        # base (bottom-centre) of the tree
const CORNER := Vector2(143, 196)           # the dark doorway — the shelter
const MAN_START := Vector2(300, 196)
const BOARD_START := Vector2(232, 205)
const DOG_START := Vector2(432, 196)

var _man: Node2D
var _hint: Label
var _hint_t := 7.0

func _ready() -> void:
	# sky
	_sprite(Art.sky_tex(int(VIEW.x), int(VIEW.y), HORIZON), Vector2.ZERO, -100)
	# far fog band
	_fog(Art.fog_tex(int(VIEW.x), 110, 11), 78, 0.30, 4.0, -80)
	# ground
	_sprite(Art.ground_tex(int(VIEW.x), int(VIEW.y), HORIZON), Vector2.ZERO, -60)
	# mid fog
	_fog(Art.fog_tex(int(VIEW.x), 120, 23), 120, 0.42, 8.0, -50)

	# the wrecked cabin
	_sprite(Art.cabin(), CABIN_POS, -40)
	# the tall gnarled tree
	var tree := Art.tree()
	_sprite(tree, Vector2(TREE_BASE.x - tree.get_width() * 0.5, TREE_BASE.y - tree.get_height()), -35)

	# board
	var board := Node2D.new()
	board.set_script(load("res://scripts/board.gd"))
	board.position = BOARD_START
	board.z_index = 0
	add_child(board)

	# dog
	var dog := Node2D.new()
	dog.set_script(load("res://scripts/dog.gd"))
	dog.position = DOG_START
	dog.z_index = 0
	add_child(dog)

	# man
	_man = Node2D.new()
	_man.set_script(load("res://scripts/man.gd"))
	_man.position = MAN_START
	_man.z_index = 1
	add_child(_man)
	_man.set("board", board)
	_man.set("corner", _corner_marker())
	dog.set("man", _man)

	# near fog, drifting in front of the silhouettes for depth
	_fog(Art.fog_tex(int(VIEW.x), 80, 31), 188, 0.26, 12.0, 15)

	# rain, over everything
	var rain := Node2D.new()
	rain.set_script(load("res://scripts/rain.gd"))
	rain.set("w", VIEW.x)
	rain.set("h", VIEW.y)
	rain.set("shelter_rect", Rect2(CABIN_POS.x, CABIN_POS.y, 200, 135))
	rain.z_index = 30
	add_child(rain)

	# the one warm light — cabin doorway. On a CanvasLayer so nothing cools it.
	var glow_layer := CanvasLayer.new()
	glow_layer.layer = 1
	add_child(glow_layer)
	var glow := Node2D.new()
	glow.set_script(load("res://scripts/glow.gd"))
	glow.set("focus", CORNER + Vector2(0, -16))
	glow_layer.add_child(glow)

	# vignette
	var vig_layer := CanvasLayer.new()
	vig_layer.layer = 3
	add_child(vig_layer)
	var vig := TextureRect.new()
	vig.texture = Art.vignette_tex(int(VIEW.x), int(VIEW.y))
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig_layer.add_child(vig)

	var cam := Camera2D.new()
	cam.position = VIEW * 0.5
	add_child(cam)
	cam.make_current()

	_setup_hint()

func _sprite(tex: Texture2D, pos: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = pos
	s.z_index = z
	add_child(s)
	return s

func _fog(tex: Texture2D, y: float, alpha: float, speed: float, z: int) -> void:
	var f := Node2D.new()
	f.set_script(load("res://scripts/fog.gd"))
	f.position = Vector2(0, y)
	f.z_index = z
	add_child(f)
	f.set("tex", tex)
	f.set("alpha", alpha)
	f.set("speed", speed)

func _corner_marker() -> Node2D:
	var m := Node2D.new()
	m.position = CORNER
	m.add_to_group("dry_corner")
	add_child(m)
	return m

func _process(dt: float) -> void:
	if _hint_t > 0.0:
		_hint_t -= dt
		_hint.modulate.a = clampf(_hint_t / 2.5, 0.0, 0.7)

func _setup_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_hint = Label.new()
	_hint.text = "WASD move    E pick up / place    Space shelter in the doorway"
	_hint.position = Vector2(12, 252)
	_hint.modulate = Color(1, 1, 1, 0.7)
	_hint.add_theme_font_size_override("font_size", 9)
	layer.add_child(_hint)
