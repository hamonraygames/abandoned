extends Node
## Rocks to pick up and throw, and the lighter out of the satchel.

signal landed(at: Vector3)

const REACH := 0.9
const RANGE := 7.5

var main: Node
var man: Node3D
var held: Node3D
var lit := false
var wood: Node3D            # the armful he is carrying
var _rocks: Array[Node3D] = []
var _right: BoneAttachment3D
var _lighter := Node3D.new()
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
	_right = _hand("fore.R")
	var left := _hand("fore.L")
	left.add_child(_lighter)
	_lighter.position = Vector3(0, 0.33, 0)

	var case := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.045, 0.075, 0.025)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.75, 0.56, 0.24)
	brass.metallic = 0.6
	brass.roughness = 0.4
	box.material = brass
	case.mesh = box
	_lighter.add_child(case)

	var flame := Sprite3D.new()
	flame.name = "Flame"
	flame.texture = main.soft_dot()
	flame.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flame.pixel_size = 0.0022
	flame.modulate = Color(1.0, 0.72, 0.3)
	_lighter.add_child(flame)

	_glow.light_color = Color(1.0, 0.6, 0.26)
	_glow.omni_range = 2.3
	_glow.omni_attenuation = 1.7
	_glow.shadow_enabled = true
	man.add_child(_glow)
	_lighter.visible = false
	_glow.visible = false

func _hand(bone: String) -> BoneAttachment3D:
	var hand := BoneAttachment3D.new()
	man.skeleton.add_child(hand)
	hand.bone_name = bone
	return hand

func _process(dt: float) -> void:
	_clock += dt
	if not _lighter.visible:
		return
	var flame: Sprite3D = _lighter.get_node("Flame")
	flame.global_position = _lighter.global_position + Vector3(0, 0.07, 0)
	var flicker := 1.0 + 0.1 * sin(_clock * 17.0) + 0.07 * sin(_clock * 41.0)
	flame.scale = Vector3(1.0, 1.5, 1.0) * flicker
	_glow.global_position = _lighter.global_position + Vector3(0, 0.25, 0)
	_glow.light_energy = 1.1 * flicker

func nearest_rock() -> Node3D:
	var best: Node3D = null
	for rock in _rocks:
		var gap := Vector2(rock.position.x - man.position.x, rock.position.z - man.position.z).length()
		if gap < REACH and (best == null or gap < best.position.distance_to(man.position)):
			best = rock
	return best

func pick_up(rock: Node3D) -> void:
	_rocks.erase(rock)
	held = rock
	man.face(rock.position, 1.0)
	man.act("pickup")
	await _wait(0.55)
	rock.reparent(_right, false)
	rock.position = Vector3(0, 0.34, 0)
	main.play("step1", -10.0, 1.5)

func throw(at: Vector3) -> void:
	if held == null or man.acting():
		return
	var rock := held
	var flat := Vector2(at.x - man.position.x, at.z - man.position.z).limit_length(RANGE)
	var target := Vector3(man.position.x + flat.x, 0, man.position.z + flat.y)
	var from_him := Vector3(man.position.x, 0, man.position.z)
	target = main.house.stop_at_wall(from_him, target)
	# never into something solid, where he could not get it back
	while target.distance_to(from_him) > 0.3 and not main.can_stand(target, 0.1):
		target = target.move_toward(from_him, 0.2)
	flat = Vector2(target.x - from_him.x, target.z - from_him.z)
	target.y = main.house.height(target) + 0.05
	man.face(target, 1.0)
	man.act("throw")
	await _wait(0.44)
	rock.reparent(main.world, true)
	held = null
	var from := rock.global_position
	var arc := 0.35 + flat.length() * 0.09
	var fly := func(t: float) -> void:
		rock.position = from.lerp(target, t) + Vector3(0, sin(PI * t) * arc, 0)
		rock.rotation.x += 0.2
	var tween := create_tween()
	tween.tween_method(fly, 0.0, 1.0, 0.3 + flat.length() * 0.065)
	await tween.finished
	_rocks.append(rock)
	main.play("step%d" % randi_range(1, 4), -2.0, 0.55)
	landed.emit(target)

func take_wood() -> void:
	if lit:
		toggle_lighter()
	man.act("pickup")
	await _wait(0.55)
	wood = preload("res://logs.gd").make(4, 0.55)
	man.add_child(wood)
	wood.position = Vector3(0, 1.08, 0.3)
	man.carry = "_wood"
	main.play("step2", -4.0, 0.5)

func drop_wood() -> void:
	wood.queue_free()
	wood = null
	man.carry = ""

func toggle_lighter() -> void:
	if man.acting() or wood != null:
		return
	if lit:
		lit = false
		main.play("lighter", -6.0, 0.8)
		_lighter.visible = false
		_glow.visible = false
		man.carry = ""
		return
	lit = true
	man.act("take_out")
	await _wait(0.5)
	_lighter.visible = true
	_lighter.get_node("Flame").visible = false
	await _wait(0.6)
	main.play("lighter", -2.0, 1.0)
	_lighter.get_node("Flame").visible = true
	_glow.visible = true
	man.carry = "_light"

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
