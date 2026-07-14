extends Node2D
## The stray dog — a small distant silhouette. Barks from afar, flees when
## approached. When the man stops chasing and settles, its resting spot drifts a
## little closer and it quiets. Trust is never chased.

const FLEE_RANGE := 58.0
const FLEE_SPEED := 92.0
const SCALE := 2.0

var man: Node2D            # assigned by world.gd
var home: Vector2
var bark_t := 1.5
var _bob := 0.0
var _spr: Sprite2D

func _ready() -> void:
	home = position
	_spr = Sprite2D.new()
	_spr.texture = Art.dog()
	_spr.scale = Vector2(SCALE, SCALE)
	_spr.centered = false
	_spr.offset = Vector2(-_spr.texture.get_width() * SCALE * 0.5, -_spr.texture.get_height() * SCALE)
	add_child(_spr)

func _process(dt: float) -> void:
	var d := position.distance_to(man.position)

	if d < FLEE_RANGE:
		var away := position - man.position
		if away == Vector2.ZERO:
			away = Vector2.RIGHT
		position += away.normalized() * FLEE_SPEED * dt
		Blackboard.set_flag("dog_agitated", true)
	else:
		position = position.lerp(home, minf(1.0, 0.6 * dt))

	if Blackboard.get_flag("sheltered") and d > 88.0:
		home = home.lerp(man.position, minf(1.0, 0.04 * dt))
		Blackboard.set_flag("dog_agitated", false)
		Blackboard.approach("dog_distance", 0.82, 0.05, dt)

	if Blackboard.get_flag("dog_agitated"):
		bark_t -= dt
		if bark_t <= 0.0:
			bark_t = randf_range(1.6, 3.2)
			Audio.play_bark()
			_bob = 1.0

	_bob = maxf(0.0, _bob - dt * 4.0)
	_spr.flip_h = man.position.x < position.x
	_spr.offset.y = -_spr.texture.get_height() * SCALE - _bob * 2.0
