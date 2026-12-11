extends Node
## A guard dog: minds its own business until you come near, then stays a few steps
## off you, facing you and barking, as long as you are in its yard. A rock makes it
## keep further back for a while.

const NOTICE := 5.0
const GIVE_UP := 3.0         # this far past its yard, it loses interest
const KEEP := 2.1            # the distance it holds
const SLACK := 0.45          # how far off that before it bothers to move
const CELL := 0.4            # of the grid it finds its way on

var main: Node
var dog: Node3D
var _home: Vector3
var _goal := Vector3.INF
var _timer := 3.0
var _flee := 0.0
var _wary := 0.0
var _engaged := false
var _moving := 0             # 1 closing in, -1 backing off
var _grid := AStarGrid2D.new()
var _repath := 0.0

func _init(owner_main: Node, the_dog: Node3D) -> void:
	main = owner_main
	dog = the_dog
	_home = dog.position

func _ready() -> void:
	var bounds: Rect2 = main.BOUNDS
	_grid.region = Rect2i((bounds.position / CELL).floor(), (bounds.size / CELL).ceil())
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			_grid.set_point_solid(Vector2i(x, y), not main.dog_has_room(Vector3(x * CELL, 0, y * CELL)))

func think(dt: float) -> void:
	var man: Vector3 = main.man.position
	_timer -= dt
	_flee -= dt
	_wary -= dt
	_repath -= dt
	dog.rest = "idle"

	if _flee > 0.0:
		_go(_goal, 1.0, dt)
		return
	var indoors: bool = main.house.is_under_roof(man)
	var edge: Vector3 = main.nearest_in_territory(man)
	var beyond := Vector2(man.x - edge.x, man.z - edge.z).length()
	_engaged = beyond < GIVE_UP and (_engaged or (not indoors and dog.position.distance_to(man) < NOTICE))
	if not _engaged:
		_wander(dt)
	elif indoors:
		# waits at the foot of the steps
		var step_foot: Vector3 = main.house.at(2.9, -2.7, 0.0)
		var there := dog.position.distance_to(step_foot) < 0.5
		_go(step_foot if there else _towards(step_foot), 0.5, dt, main.house.at(2.15, 0.0) if there else Vector3.INF)
	elif main.in_territory(man):
		_shadow(man, dt)
	else:
		_see_off(man, edge, dt)

## Follows no further than the edge of the yard, and stands barking there.
func _see_off(man: Vector3, edge: Vector3, dt: float) -> void:
	edge.y = 0.0
	if dog.position.distance_to(edge) > 0.6:
		_go(_towards(edge), 0.7, dt)
		return
	dog.rest = "growl"
	dog.move(Vector3.ZERO, dt, main.dog_can_stand, man)
	_moving = 0
	if dog.position.distance_to(man) < NOTICE:
		_voice(false)

func _shadow(man: Vector3, dt: float) -> void:
	var keep := KEEP * (1.9 if _wary > 0.0 else 1.0)
	var gap := Vector2(man.x - dog.position.x, man.z - dog.position.z).length()
	var in_sight := _clear(dog.position, man.move_toward(dog.position, 0.8))
	if gap > keep + SLACK or not in_sight:
		_moving = 1
	elif gap < keep - SLACK:
		_moving = -1
	elif (_moving == 1 and gap <= keep) or (_moving == -1 and gap >= keep):
		_moving = 0

	var away := (dog.position - man) * Vector3(1, 0, 1)
	if _moving == 1:
		if _repath <= 0.0:
			_repath = 0.25
			_goal = man if in_sight else _towards(man)
		_go(_goal, clampf((gap - keep) * 0.5, 0.45, 1.0), dt, man if in_sight and gap < keep + 1.0 else Vector3.INF)
	elif _moving == -1:
		_go(dog.position + away.normalized(), 0.6, dt, man)
	else:
		dog.rest = "growl"
		dog.move(Vector3.ZERO, dt, main.dog_can_stand, man)
	if in_sight and gap < keep + 1.0:
		_voice(gap < keep - 0.2)

## Barks, faster the harder you push it.
func _voice(pushed: bool) -> void:
	if _timer > 0.0 or dog.acting():
		return
	_timer = randf_range(0.5, 0.9) if pushed else randf_range(1.4, 2.8)
	if _wary > 0.0 or (not pushed and randf() < 0.4):
		main.play("growl", -4.0, randf_range(0.85, 1.05))
		return
	if _moving == 0 or pushed:
		dog.act("bark")
	main.play("bark%d" % randi_range(1, 3), -5.0, randf_range(0.9, 1.1))

## The next spot to walk straight to on the way round to `to`.
func _towards(to: Vector3) -> Vector3:
	var path := _grid.get_id_path(_free_cell(dog.position), _free_cell(to), true)
	var spot := dog.position
	for cell in path:
		var next := Vector3(cell.x * CELL, 0, cell.y * CELL)
		if spot.distance_to(dog.position) > CELL and not _clear(dog.position, next):
			break
		spot = next
	return spot

func _free_cell(point: Vector3) -> Vector2i:
	var middle := Vector2i((Vector2(point.x, point.z) / CELL).round())
	for ring in 8:
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var cell := middle + Vector2i(x, y)
				if _grid.region.has_point(cell) and not _grid.is_point_solid(cell):
					return cell
	return middle

func _wander(dt: float) -> void:
	if dog.position.distance_to(_home) > 3.0:
		_go(_towards(_home), 0.45, dt)
		return
	if _timer <= 0.0:
		_timer = randf_range(4.0, 9.0)
		var stroll := _home + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-0.9, 1.3))
		_goal = stroll if _clear(dog.position, stroll) else Vector3.INF
	_go(_goal, 0.35, dt)

func rock_landed(at: Vector3) -> void:
	if at.distance_to(dog.position) > 2.4:
		return
	main.play("whine", -4.0, randf_range(0.95, 1.1))
	_flee = 1.6
	_wary = 9.0
	_engaged = true
	_goal = _away_from(at)

## Heads for a point; once there (or without one) it stands, looking at `look`.
func _go(goal: Vector3, pace: float, dt: float, look := Vector3.INF) -> void:
	var to := Vector3.ZERO
	if goal != Vector3.INF and dog.position.distance_to(goal) > 0.2:
		to = (goal - dog.position) * Vector3(1, 0, 1)
	dog.move(to.normalized() * pace, dt, main.dog_can_stand, look)

func _clear(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / 0.3)
	for i in range(1, steps + 1):
		var point := from.lerp(to, float(i) / steps)
		point.y = 0.0
		if not main.dog_has_room(point, from if i == 1 else Vector3.INF):
			return false
	return true

## A reachable spot far from `threat`.
func _away_from(threat: Vector3) -> Vector3:
	var best := Vector3.INF
	for i in 40:
		var angle := randf() * TAU
		var point := dog.position + Vector3(cos(angle), 0, sin(angle)) * randf_range(1.5, 4.0)
		if _clear(dog.position, point) and (best == Vector3.INF or point.distance_to(threat) > best.distance_to(threat)):
			best = point
	return best
