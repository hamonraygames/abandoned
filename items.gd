extends Node
## Rocks, firewood and the lighter: what he can have in his hands.

signal landed(at: Vector3)

const REACH := 0.9
const RANGE := 7.5

var main: Node
var man: Node3D
var held: Node3D             # a rock, in the right hand
var wood: Node3D             # an armful of firewood
var lit := false
var _grip: Node3D            # whatever of the wood or rock his hands are on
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

## Keeps what he holds in his hands, whatever they are doing.
func _process(dt: float) -> void:
	_clock += dt
	if _grip == held and held != null:
		held.global_position = man.hand("R")
	elif _grip == wood and wood != null:
		wood.global_position = man.hand("L").lerp(man.hand("R"), 0.5) + Vector3(0, 0.06, 0)
		wood.rotation.y = man.rotation.y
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

# --- called as his hands get there ---

func grab_rock(rock: Node3D) -> void:
	_rocks.erase(rock)
	held = rock
	_grip = rock
	main.play("step1", -10.0, 1.5)

func grab_wood() -> void:
	if wood == null:
		wood = preload("res://logs.gd").make(4, 0.55)
		main.world.add_child(wood)
	_grip = wood
	main.play("step2", -4.0, 0.5)

## Leaves the armful on the floor where his hands are.
func set_wood_down() -> void:
	_grip = null
	wood.position.y = main.house.height(wood.position) + 0.07
	main.play("step3", -2.0, 0.5)

func burn_wood() -> void:
	_grip = null
	wood.queue_free()
	wood = null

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
	_grip = null
	var from := rock.position
	var arc := 0.15 + far * 0.07
	var fly := func(t: float) -> void:
		rock.position = from.lerp(target, t) + Vector3(0, sin(PI * t) * arc, 0)
		rock.rotation.x += 0.2
	var tween := create_tween()
	tween.tween_method(fly, 0.0, 1.0, 0.2 + far * 0.06)
	await tween.finished
	_rocks.append(rock)
	main.play("step%d" % randi_range(1, 4), -2.0, 0.55)
	landed.emit(target)

func toggle_lighter() -> void:
	if man.acting() or wood != null:
		return
	if lit:
		lit = false
		main.play("lighter", -6.0, 0.8)
		_lighter.visible = false
		_glow.visible = false
		man.carry = ""
		man.pose("idle", 0.6)
		return
	lit = true
	man.carry = "_light"
	man.pose("idle_light", 0.9)      # the hand comes up from his side
	_lighter.visible = true
	_flame.visible = false
	await _wait(0.8)
	if lit:
		main.play("lighter", -2.0, 1.0)
		_flame.visible = true
		_glow.visible = true

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
