extends Node2D
## Hand-rolled rain, so density can thin under the intact roof. Streaks vary in
## length, speed and opacity for depth; drops that reach the ground leave a brief
## splash tick. It keeps raining the whole slice — what changes when you shelter
## is the sound and the light, not the weather.

const COUNT := 130
const NEAR := Color(0.66, 0.74, 0.86, 0.5)
const FAR := Color(0.5, 0.58, 0.72, 0.28)

var w := 480.0
var h := 270.0
var shelter_rect := Rect2()

# each drop: Vector4(x, y, speed, depth 0..1)
var _drops: Array[Vector4] = []
# each splash: Vector3(x, y, life)
var _splashes: Array[Vector3] = []

func _ready() -> void:
	for i in COUNT:
		_drops.append(_new_drop(randf() * h))

func _new_drop(y: float) -> Vector4:
	var depth := randf()
	return Vector4(randf() * (w + 60.0), y, 200.0 + depth * 160.0, depth)

func _process(dt: float) -> void:
	for i in _drops.size():
		var d := _drops[i]
		d.x -= 34.0 * dt * (0.4 + d.w)
		d.y += d.z * dt
		if d.y > h:
			# landed — leave a splash unless under the sheltered roof
			if not (shelter_rect.has_point(Vector2(d.x, h)) and randf() < 0.9):
				_splashes.append(Vector3(d.x, h - randf() * 6.0, 0.28))
			d = _new_drop(-randf() * 20.0)
		_drops[i] = d

	for i in range(_splashes.size() - 1, -1, -1):
		_splashes[i].z -= dt
		if _splashes[i].z <= 0.0:
			_splashes.remove_at(i)

	queue_redraw()

func _draw() -> void:
	for d in _drops:
		if shelter_rect.has_point(Vector2(d.x, d.y)) and randf() < 0.88:
			continue
		var col := FAR.lerp(NEAR, d.w)
		var len_px := 5.0 + d.w * 6.0
		draw_line(Vector2(d.x, d.y), Vector2(d.x - 1.5, d.y + len_px), col, 1.0)
	for s in _splashes:
		var a: float = clampf(s.z / 0.28, 0.0, 1.0)
		var c := Color(NEAR.r, NEAR.g, NEAR.b, a * 0.5)
		draw_line(Vector2(s.x - 2, s.y), Vector2(s.x - 3, s.y - 2), c, 1.0)
		draw_line(Vector2(s.x + 2, s.y), Vector2(s.x + 3, s.y - 2), c, 1.0)
