extends Node
## Rocks, firewood and the lighter: what he can have in his hands.

signal landed(at: Vector3)

const REACH := 0.9
const RANGE := 7.5

var main: Node
var man: Node3D
var held: Node3D             # a rock, in the right hand
var wood: Node3D             # his armful of firewood, in his arms or set down
var stack: Node3D            # the armful still waiting on the porch
var fumbling := false        # busy with the lighter
var lit := false
var _carried := false        # the wood is in his hands
var _up := 0.0               # how far from the floor to his chest
var _floor: Vector3
var _floor_yaw := 0.0
var _rocks: Array[Node3D] = []
var _lighter := Node3D.new()
var _flame := Sprite3D.new()
var _glow := OmniLight3D.new()
var _clock := 0.0

func _init(owner_main: Node, the_man: Node3D) -> void:
	main = owner_main
	man = the_man

func place_rocks(world: Node3D, spots: Array) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.27, 0.28, 0.36)
	stone.roughness = 1.0
	for spot: Vector3 in spots:
		var shape := SphereMesh.new()
		shape.radius = 0.09
		shape.height = 0.14
		shape.radial_segments = 7
		shape.rings = 3
		var rock := MeshInstance3D.new()
		rock.mesh = shape
		rock.material_override = stone
		rock.position = spot + Vector3(0, 0.05, 0)
		rock.rotation.y = randf() * TAU
		rock.scale = Vector3(randf_range(0.9, 1.3), 1.0, randf_range(0.8, 1.1))
		world.add_child(rock)
		_rocks.append(rock)

func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.045, 0.075, 0.025)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.75, 0.56, 0.24)
	brass.metallic = 0.6
	brass.roughness = 0.4
	box.material = brass
	var case := MeshInstance3D.new()
	case.mesh = box
	_lighter.add_child(case)

	_flame.texture = main.soft_dot()
	_flame.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_flame.pixel_size = 0.0022
	_flame.modulate = Color(1.0, 0.72, 0.3)
	_flame.position = Vector3(0, 0.07, 0)
	_lighter.add_child(_flame)
	main.world.add_child(_lighter)

	_glow.light_color = Color(1.0, 0.6, 0.26)
	_glow.omni_range = 2.3
	_glow.omni_attenuation = 1.7
	_glow.shadow_enabled = true
	main.world.add_child(_glow)
	_lighter.visible = false
	_glow.visible = false

## Keeps what he holds with him, whatever he is doing.
func _process(dt: float) -> void:
	_clock += dt
	if held != null:
		held.global_position = man.hand("R")
	if _carried:
		var chest: Vector3 = man.on_bone("chest", Vector3(0, 1.1, 0.31))
		var turned: float = man.rotation.y
		if absf(angle_difference(_floor_yaw, turned)) > PI / 2:
			turned += PI                   # the bundle has no front
		wood.position = _floor.lerp(chest, _up)
		wood.rotation.y = lerp_angle(_floor_yaw, turned, _up)
	if not _lighter.visible:
		return
	_lighter.global_position = man.hand("L")
	var flicker := 1.0 + 0.1 * sin(_clock * 17.0) + 0.07 * sin(_clock * 41.0)
	_flame.scale = Vector3(1.0, 1.5, 1.0) * flicker
	_glow.global_position = _lighter.global_position + Vector3(0, 0.25, 0)
	_glow.light_energy = 1.1 * flicker

func nearest_rock() -> Node3D:
	var best: Node3D = null
	for rock in _rocks:
		var gap := Vector2(rock.position.x - man.position.x, rock.position.z - man.position.z).length()
		if gap < REACH and (best == null or gap < best.position.distance_to(man.position)):
			best = rock
	return best

# --- called once his hands can get there ---

func grab_rock(rock: Node3D) -> void:
	_rocks.erase(rock)
	held = rock
	main.play("stone", -16.0, 1.5)

## The armful waiting at the end of the woodpile.
func stack_wood(at: Vector3, yaw: float) -> void:
	stack = preload("res://logs.gd").make(4, 0.55)
	stack.position = at
	stack.rotation.y = yaw
	main.world.add_child(stack)

## What an armful lying about takes up, like the other solids: [from, to, radius].
func footprints() -> Array:
	var lying: Array = [stack, null if _carried else wood]
	var lines := []
	for bundle in lying:
		if bundle != null:
			var half: Vector3 = bundle.basis.x * 0.2
			var a: Vector3 = bundle.position - half
			var b: Vector3 = bundle.position + half
			lines.append([Vector2(a.x, a.z), Vector2(b.x, b.z), 0.08])
	return lines

## He is down beside it: both hands under it, then it comes up with him.
func lift(bundle: Node3D) -> void:
	for side: String in ["L", "R"]:
		man.reach(side, _grip_point.bind(bundle, 1.0 if side == "L" else -1.0), 0.45)
	await _wait(0.45)
	wood = bundle
	if bundle == stack:
		stack = null
	_floor = wood.position
	_floor_yaw = wood.rotation.y
	_up = 0.0
	_carried = true
	main.play("wood", -6.0, 0.7)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_up", 1.0, 0.8)

## Lowers it to `at` in his hands, then lets go.
func put_down(at: Vector3) -> void:
	_floor = at
	_floor_yaw = man.rotation.y
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_up", 0.0, 0.8)
	await _wait(0.85)
	_carried = false
	main.play("wood", -4.0, 0.55)
	man.let_go("L", 0.45)
	man.let_go("R", 0.45)

## It stays where he put it, in the hearth, and is no longer his.
func give_up_wood() -> void:
	wood = null

func _grip_point(bundle: Node3D, side: float) -> Vector3:
	var same := signf(bundle.global_basis.x.dot(man.global_basis.x))
	return bundle.global_transform * Vector3(side * (same if same != 0.0 else 1.0) * 0.2, -0.05, -0.03)

func throw(at: Vector3) -> void:
	var rock := held
	var from_him := Vector3(man.position.x, 0, man.position.z)
	var flat := Vector2(at.x - man.position.x, at.z - man.position.z).limit_length(RANGE)
	var target := from_him + Vector3(flat.x, 0, flat.y)
	target = main.house.stop_at_wall(from_him, target)
	# never into something solid, where he could not get it back
	while target.distance_to(from_him) > 0.3 and not main.can_stand(target, 0.1):
		target = target.move_toward(from_him, 0.2)
	var far := target.distance_to(from_him)
	target.y = main.house.height(target) + 0.05
	main.busy = true
	await man.turn_to(target)
	man.act("throw")
	main.busy = false
	await _wait(0.35)
	held = null
	var from := rock.position
	var arc := 0.15 + far * 0.07
	var fly := func(t: float) -> void:
		rock.position = from.lerp(target, t) + Vector3(0, sin(PI * t) * arc, 0)
		rock.rotation.x += 0.2
	var tween := create_tween()
	tween.tween_method(fly, 0.0, 1.0, 0.2 + far * 0.06)
	await tween.finished
	_rocks.append(rock)
	main.play(main.surface(target), -4.0, 0.6)
	landed.emit(target)

## Into the satchel for it, and back there to put it away.
func toggle_lighter() -> void:
	if fumbling or man.acting() or wood != null:
		return
	fumbling = true
	await man.reach("L", func() -> Vector3: return man.on_bone("hips", Vector3(0.25, 1.02, -0.1)), 0.45)
	lit = not lit
	man.carry = "_light" if lit else ""
	_lighter.visible = lit
	_flame.visible = false
	_glow.visible = false
	if not lit:
		main.play("lighter", -6.0, 0.8)
	if man.standing_still():
		man.pose("idle" + man.carry, 0.4)
	man.let_go("L", 0.7)
	await _wait(0.7)
	if lit:
		main.play("lighter", -2.0, 1.0)
		_flame.visible = true
		_glow.visible = true
	fumbling = false

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
