extends Node
## The cabin: where you can stand in it, its door, and what turns see-through.
## Spots are in the house's own frame, as in blender/world.py: x along the front from
## the left corner, y towards the back.

const LEVEL := 0.4                                  # porch and floor height

var open := false
var moving := false
var _frame: Transform3D
var _door: Node3D
var _closed: float
var _walls: Array[Node] = []
var _roof: Array[Node] = []
var _clear := 0.0

func _init(scenery: Node3D, world: Node3D) -> void:
	_frame = scenery.find_child("HouseOrigin", true, false).global_transform
	_door = scenery.find_child("Door", true, false)
	_closed = _door.rotation.y

	_walls = scenery.find_children("Fade*", "MeshInstance3D", true, false)
	_roof = scenery.find_children("Roof*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in _walls + _roof:
		# a hidden twin keeps casting the shadow, so it stays dark inside
		var shadow: MeshInstance3D = mesh.duplicate()
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mesh.add_sibling(shadow)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh: MeshInstance3D in scenery.find_children("Room*", "MeshInstance3D", true, false):
		mesh.layers = 2

	# its own dim ambient light for everything between the walls
	var gloom := ReflectionProbe.new()
	gloom.interior = true
	gloom.size = Vector3(5.1, 2.4, 3.15)
	gloom.intensity = 0.0
	gloom.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	gloom.ambient_color = Color(0.3, 0.38, 0.72)
	gloom.ambient_color_energy = 0.3
	world.add_child(gloom)
	gloom.global_transform = Transform3D(_frame.basis, at(2.65, 1.7, 1.45))

func at(x: float, y: float, height := LEVEL) -> Vector3:
	return _frame * Vector3(x, height, -y)

func local(point: Vector3) -> Vector2:
	var here := _frame.affine_inverse() * point
	return Vector2(here.x, -here.z)

func yaw() -> float:
	return _frame.basis.get_euler().y

func is_indoors(point: Vector3) -> bool:
	return Rect2(0, 0, 5.3, 3.4).has_point(local(point))

func is_under_roof(point: Vector3) -> bool:
	return is_indoors(point) or Rect2(-0.1, -0.95, 3.3, 0.95).has_point(local(point))

func height(point: Vector3) -> float:
	var here := local(point)
	if is_under_roof(point):
		return LEVEL
	if absf(here.x - 2.15) < 0.75 and here.y > -1.48 and here.y <= -0.95:
		return 0.36 if here.y > -1.2 else 0.2      # the two stone steps
	return 0.0

## The door's footprint, as [from, to, radius] like the others.
func door_line() -> Array:
	var ends := [at(1.76, -0.04), at(1.66, 0.72) if open else at(2.52, -0.04)]
	return [Vector2(ends[0].x, ends[0].z), Vector2(ends[1].x, ends[1].z), 0.05 if open else 0.17]

func is_at_door(point: Vector3) -> bool:
	var here := local(point)
	return absf(here.x - 2.15) < 0.6 and here.y > -1.1 and here.y < 1.2

func is_at_hearth(point: Vector3) -> bool:
	return is_indoors(point) and local(point).distance_to(Vector2(4.15, 2.5)) < 0.75

## Beside the stacked wood and turned towards it (or it would steal the door's E).
func is_at_woodpile(point: Vector3, facing: float) -> bool:
	var here := local(point)
	var pile := Geometry2D.get_closest_point_to_segment(here, Vector2(0.35, -0.51), Vector2(1.35, -0.51))
	var spot := at(pile.x, pile.y)
	var ahead := Vector2(sin(facing), cos(facing))
	return here.x < 2.3 and here.y < -0.28 and here.distance_to(pile) < 0.95 and ahead.dot(Vector2(spot.x - point.x, spot.z - point.z).normalized()) > 0.6

func is_at_bed(point: Vector3) -> bool:
	var here := local(point)
	return is_indoors(point) and here.x < 1.85 and here.y > 1.35 and here.y < 3.2

## Where something thrown from `from` towards `to` ends up: short of any wall in the way.
func stop_at_wall(from: Vector3, to: Vector3) -> Vector3:
	var a := local(from)
	var b := local(to)
	var walls := [[0, 3.4, 5.3, 3.4], [0, 0, 0, 3.4], [5.3, 0, 5.3, 3.4], [0, 0, 1.74, 0], [2.57, 0, 5.3, 0]]
	if not open:
		walls.append([1.74, 0, 2.57, 0])
	var nearest := 1.0
	for wall: Array in walls:
		var hit = Geometry2D.segment_intersects_segment(a, b, Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]))
		if hit != null:
			nearest = minf(nearest, maxf(0.0, a.distance_to(hit) - 0.2) / a.distance_to(b))
	return from.lerp(to, nearest)

## The handle, on the face towards the street (as hung) or towards the room.
func handle(room_side := false) -> Vector3:
	return _door.global_transform * Vector3(0.62, 0.9, -0.07 if room_side else 0.07)

## Slow and heavy: it catches, gives, swings, and settles.
func swing() -> void:
	moving = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	if open:
		tween.tween_property(_door, "rotation:y", _closed + 1.2, 0.5).set_ease(Tween.EASE_IN)
		tween.tween_property(_door, "rotation:y", _closed, 0.45).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_property(_door, "rotation:y", _closed + 0.12, 0.2).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.12)
		tween.tween_property(_door, "rotation:y", _closed + 1.78, 1.2).set_ease(Tween.EASE_OUT)
		tween.tween_property(_door, "rotation:y", _closed + 1.7, 0.35)
	open = not open
	await tween.finished
	moving = false

func fade(man_at: Vector3, dt: float) -> void:
	_clear = move_toward(_clear, 1.0 if is_under_roof(man_at) else 0.0, dt * 2.2)
	for mesh: MeshInstance3D in _roof:
		mesh.transparency = _clear
		mesh.visible = _clear < 1.0
	for mesh: MeshInstance3D in _walls:
		mesh.transparency = _clear * 0.93
