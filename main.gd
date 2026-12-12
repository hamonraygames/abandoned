extends Node
## The scene in 3D. Camera values must match blender/lib.py.

const Actor := preload("res://actor.gd")
const House := preload("res://house.gd")
const DogBrain := preload("res://dog_brain.gd")
const Items := preload("res://items.gd")
const Fire := preload("res://fire.gd")
const Chopping := preload("res://chopping.gd")

const SIZE := Vector2i(1670, 941)
const PITCH := 32.0
const FOV := 24.0
const DISTANCE := 26.3
const SHRINK := 3
const ROCKS := [800, 640, 930, 560, 760, 480, 1000, 735, 640, 590, 1130, 545, 420, 560, 860, 760]  # pixels
const FOLLOW_FOV := 19.0
const ROOM_FOV := 14.0
const FOG := Color(0.31, 0.40, 0.60)
const FOLIAGE := ["leaf", "grass", "needles"]

const BOUNDS := Rect2(-17, -16, 34, 27)   # as far as the woods go, (x, z)
const MAN_RADIUS := 0.28
const CELL := 2.0
# the fenced yard the dog keeps to, as pixels on the reference painting
const DIRT := [1000, 452, 1085, 478, 1170, 520, 1105, 600, 1050, 700, 975, 790, 900, 835, 790, 805,
	725, 720, 750, 620, 800, 540, 700, 470, 600, 430, 590, 385, 690, 340, 800, 325, 850, 390, 905, 435]
const TERRITORY := [60, 430, 200, 365, 330, 340, 520, 305, 700, 295, 855, 335, 870, 435, 980, 468,
		1090, 492, 1230, 508, 1400, 505, 1620, 510, 1595, 700, 1500, 850, 1330, 862, 1150, 858,
		975, 826, 850, 790, 728, 765, 520, 712, 362, 668, 240, 622, 145, 588, 60, 525]

var man: Actor
var dog: Actor
var camera := Camera3D.new()
var following := true
var world := Node3D.new()
var house: House
var items: Items
var brain: DogBrain
var fire: Fire
var _mist := ColorRect.new()
var _hint := Label.new()
var _home: Vector3           # camera position that frames the whole painting
var _pan := Vector2.ZERO     # how far it has moved across the ground (x, z)
var _solids := {}            # grid cell -> footprints near it
var _rain: CPUParticles3D
var _territory: PackedVector2Array
var _sounds := {}
var _dirt: PackedVector2Array   # the trodden ground, as painted by blender/world.py
var sleeping := false
var chopping: Node
var shake := 0.0             # the camera is jolted, fading away
var busy := false            # in the middle of doing something
var _seat: Vector3           # where his hips were on the edge of the bed
var _dark := ColorRect.new()
var _dimming: Tween
var _shut_in := 0.0          # 0 in the open, 1 inside with the door closed
var _materials := {}
var _smoke: Array[Sprite3D] = []
var _smoke_base: Vector3

func _ready() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.stretch_shrink = SHRINK
	holder.size = SIZE
	add_child(holder)
	var view := SubViewport.new()
	view.msaa_3d = Viewport.MSAA_DISABLED
	holder.add_child(view)
	view.add_child(world)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_camera()
	_load_solids()
	_mark_territory()   # while the camera still frames the painting
	_build_light()
	var scenery: Node3D = load("res://models/world.glb").instantiate()
	world.add_child(scenery)
	_dress(scenery)

	house = House.new(scenery, world)
	add_child(house)
	fire = Fire.new(world, house.at(4.15, 3.0, 0.52), soft_dot())
	add_child(fire)

	man = Actor.new(load("res://models/man.glb"), 1.15, [["walk", 1.28, INF]])
	dog = Actor.new(load("res://models/dog.glb"), 2.3, [["walk", 0.52, 1.3], ["run", 0.8, INF]])
	world.add_child(man)
	world.add_child(dog)
	man.scale = Vector3.ONE * 0.92
	dog.turn_speed = 2.6
	dog.on_four_legs = true
	man.outline_when_hidden()
	man.footfall.connect(_footstep)
	man.brighten(2.0)   # the painting alone is too dark to read at dusk
	dog.brighten(1.3)
	man.rim()
	dog.rim()
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.6)
	glow.light_energy = 0.35
	glow.omni_range = 3.5
	glow.position.y = 1.5
	man.add_child(glow)
	man.position = ground(Vector2(884, 600))
	man.rotation.y = PI
	dog.position = ground(Vector2(690, 512))
	dog.rotation.y = PI / 2

	items = Items.new(self, man)
	items.place_rocks(world, range(0, ROCKS.size(), 2).map(func(i: int) -> Vector3: return ground(Vector2(ROCKS[i], ROCKS[i + 1]))))
	add_child(items)
	brain = DogBrain.new(self, dog)
	add_child(brain)
	items.landed.connect(brain.rock_landed)
	items.stack_wood(house.at(1.72, -0.55, House.LEVEL + 0.07), house.yaw() - PI / 2)

	chopping = Chopping.new(self)
	chopping.setup(scenery, ground(Vector2(1010, 625)))
	add_child(chopping)

	_build_outline()
	_build_weather(scenery.find_child("SmokePoint", true, false))
	_build_post()
	_build_sound()
	_build_screen()

# --- camera -------------------------------------------------------------------

func _build_camera() -> void:
	camera.fov = FOV
	var back := Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH)))
	world.add_child(camera)
	camera.look_at_from_position(back * DISTANCE, Vector3.ZERO)
	_home = camera.position

## Point seen at a reference pixel, on the ground or on a floor `level` above it.
func ground(pixel: Vector2, level := 0.0) -> Vector3:
	var from := camera.project_ray_origin(pixel / SHRINK)
	var dir := camera.project_ray_normal(pixel / SHRINK)
	return from - dir * ((from.y - level) / dir.y)

## Glides after the man. In the full view it only moves if he leaves the painting.
func _move_camera(dt: float) -> void:
	var at := Vector2(man.position.x, man.position.z)
	var want := at - at.clamp(Vector2(-7, -6), Vector2(7, 4))
	var fov := FOV
	if house.is_under_roof(man.position):
		want = at - Vector2(0, 0.3)
		fov = ROOM_FOV
	elif following:
		want = at - Vector2(0, 0.5)
		fov = FOLLOW_FOV
	var ease := 1.0 - exp(-2.5 * dt)
	_pan = _pan.lerp(want, ease)
	camera.fov = lerpf(camera.fov, fov, ease)
	camera.position = _home + Vector3(_pan.x, 0, _pan.y) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake
	shake = move_toward(shake, 0.0, dt * 0.15)
	_rain.position = Vector3(_pan.x, 12, _pan.y - 2)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# the porch and floor are higher than the ground
		var aim := ground(event.position, House.LEVEL)
		if items.held != null and not busy and not sleeping and not man.acting() and not items.fumbling:
			items.throw(aim if house.height(aim) == House.LEVEL else ground(event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C: following = not following
			KEY_F:
				if not busy and not sleeping:
					items.toggle_lighter()
			KEY_E: _use()

## Whatever is at hand. `busy` until he has finished doing it.
func _use() -> void:
	if busy or man.acting() or house.moving or items.fumbling:
		return
	var rock := items.nearest_rock() if items.held == null and items.wood == null else null
	var action: Callable
	if sleeping:
		action = _get_up
	elif _can_take_wood():
		action = _take_wood
	elif house.is_at_door(man.position):
		action = _push_door
	elif house.is_at_hearth(man.position) and items.wood != null:
		action = _lay_wood
	elif house.is_at_hearth(man.position) and fire.laid and not fire.lit and items.lit:
		action = _light_fire
	elif house.is_at_bed(man.position) and items.wood == null:
		action = _lie_down
	elif chopping.action().is_valid():
		action = chopping.action()
	elif rock != null:
		action = _pick_up.bind(rock)
	if action.is_valid():
		busy = true
		await action.call()
		busy = false

func _can_take_wood() -> bool:
	return house.is_at_woodpile(man.position, man.rotation.y) and items.held == null and items.wood == null and items.stack != null

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _anywhere(_point: Vector3) -> bool:
	return true

func _kneel_down() -> void:
	man.pose("kneel", 0.3)
	await _wait(0.45)

func _stand_up() -> void:
	man.pose("idle" + man.carry, 0.6)
	await _wait(0.65)

func _pick_up(rock: Node3D) -> void:
	var ahead := ((rock.position - man.position) * Vector3(1, 0, 1)).normalized()
	var left := Vector3(ahead.z, 0, -ahead.x)
	if not await man.walk_to(rock.position - ahead * 0.46 + left * 0.15, _man_can_stand):
		return
	await man.turn_to(man.position + ahead)
	await _kneel_down()
	await man.reach("R", func() -> Vector3: return rock.position + Vector3(0, 0.02, 0), 0.45)
	if man.hand("R").distance_to(rock.position) < 0.15:
		items.grab_rock(rock)
	man.let_go("R", 0.7)
	await _stand_up()

## Down on one knee, and up with the wood in his arms.
func _gather(bundle: Node3D) -> void:
	await man.turn_to(bundle.position)
	await _kneel_down()
	await items.lift(bundle)
	man.carry = "_wood"
	await _stand_up()

func _set_down(at: Vector3) -> void:
	await _kneel_down()
	await items.put_down(at)
	man.carry = ""
	await _stand_up()

func _take_wood() -> void:
	if items.lit:
		await items.toggle_lighter()
	var stand := items.stack.position + (house.at(1.0, 0) - house.at(0, 0)) * 0.5
	if await man.walk_to(stand, _man_can_stand):
		await _gather(items.stack)

func _to_the_hearth(back: float) -> bool:
	if not await man.walk_to(house.at(4.15, 3.0 - back), _man_can_stand):
		return false
	await man.turn_to(house.at(4.15, 3.0))
	return true

func _lay_wood() -> void:
	if not await _to_the_hearth(0.52):
		return
	await _set_down(house.at(4.15, 3.0, House.LEVEL + 0.07))
	items.give_up_wood()
	fire.lay()

func _light_fire() -> void:
	if not await _to_the_hearth(0.66):
		return
	await _kneel_down()
	await man.reach("L", func() -> Vector3: return house.at(4.15, 2.9, House.LEVEL + 0.14), 0.6)
	play("lighter", -4.0, 0.9)
	fire.light()
	await _wait(0.3)
	man.let_go("L", 0.6)
	await _stand_up()

## He takes the handle, gets it moving and steps out of its way.
## With an armful he sets it down first and picks it up after.
func _push_door() -> void:
	var inside := house.local(man.position).y > -0.15
	var closing: bool = house.open
	var clear := house.at(2.55, 0.95) if inside else house.at(2.22, -0.55)
	var armful := items.wood != null
	if armful:
		if not await man.walk_to(clear, _man_can_stand):
			return
		var along := house.at(1.0, 0) - house.at(0, 0)
		await man.turn_to(man.position + along)
		await _set_down(Vector3(man.position.x, house.height(man.position) + 0.07, man.position.z) + along * 0.5)

	await _work_door(inside, closing)
	if armful:          # whatever happened at the door, the wood is not left behind
		await man.walk_to(clear, _man_can_stand)
		await _gather(items.wood)

func _work_door(inside: bool, closing: bool) -> void:
	# where he stands, which way he faces, where he ends up
	var stand := house.at(2.2, -0.5)
	var ahead := house.at(2.2, 1.0) - stand
	var after := stand
	if closing:
		stand = house.at(2.13, 0.41)
		ahead = house.at(1.0, 0.57) - stand
		after = house.at(2.7, 0.75) if inside else house.at(2.22, -0.55)
	elif inside:
		stand = house.at(2.54, 0.44)
		ahead = house.at(2.54, -1.0) - stand
		after = house.at(2.55, 0.95)
	if not await man.walk_to(stand, _anywhere if closing else _man_can_stand):
		return
	await man.turn_to(man.position + ahead)
	var side := "L" if items.held != null and not items.lit else "R"
	var room_side := inside and not closing
	await man.reach(side, house.handle.bind(room_side), 0.5)
	play("creak" if closing else "door_open", -8.0, 0.9)
	house.swing()
	_release_door(side)
	if after != stand:
		await man.walk_to(after, _anywhere, man.position + ahead * 20.0)
	while house.moving:
		await get_tree().process_frame

func _release_door(side: String) -> void:
	var closing: bool = not house.open
	await _wait(0.4)
	man.let_go(side, 0.35)
	if closing:
		await _wait(0.5)
		play("door_shut", -7.0, 0.9)      # as it meets the frame
	else:
		play("creak", -11.0, 0.8)

## Sits on the edge of the bed, swings his legs up, and lies back.
func _lie_down() -> void:
	if items.lit:
		await items.toggle_lighter()
	sleeping = true
	await man.walk_to(house.at(1.4, 2.1), _anywhere)
	await man.turn_to(house.at(3.0, 2.1))      # his back to the bed
	man.act("sit_down")
	await _wait(1.2)
	man.pose("sit", 0.15)
	await _wait(0.5)
	_seat = man.hips()
	man.pose("lie_down", 0.8, 0.0)             # sitting up, legs out
	await _carry_hips(_seat, _mattress(), house.yaw(), 1.0)
	man.pose("lie_down", 0.0, 0.45)
	await _carry_hips(_mattress(), _mattress(), house.yaw(), 1.3)
	man.pose("sleep", 0.2)
	await _carry_hips(_mattress(), _mattress(), house.yaw(), 0.3)
	_dim(0.8, 2.5, 0.5)

func _get_up() -> void:
	_dim(0.0, 0.8)
	man.pose("rise", 0.2, 0.45)
	await _carry_hips(_mattress(), _mattress(), house.yaw(), 1.3)
	man.pose("sit", 0.8)
	await _carry_hips(_mattress(), _seat, house.yaw() + PI / 2, 1.0)
	man.act("stand_up")
	await _wait(0.9)
	man.pose("idle", 0.2)
	sleeping = false

func _mattress() -> Vector3:
	return house.at(0.62, 2.3, House.LEVEL + 0.6)

## Turns him while moving his hips from one place to another.
func _carry_hips(from: Vector3, to: Vector3, yaw: float, seconds: float) -> void:
	var start := man.rotation.y
	var t := 0.0
	while t < 1.0:
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / seconds)
		var eased := smoothstep(0.0, 1.0, t)
		man.rotation.y = lerp_angle(start, yaw, eased)
		man.position += from.lerp(to, eased) - man.hips()

func _dim(to: float, seconds: float, delay := 0.0) -> void:
	if _dimming:
		_dimming.kill()
	_dimming = create_tween()
	_dimming.tween_property(_dark, "color:a", to, seconds).set_delay(delay)

# --- where feet can go --------------------------------------------------------

func _load_solids() -> void:
	for s: Array in JSON.parse_string(FileAccess.get_file_as_string("res://models/solids.json")):
		add_solid(Vector2(s[0], s[1]), Vector2(s[2], s[3]), s[4])

func add_solid(from: Vector2, to: Vector2, radius: float) -> Array:
	var line := [from, to, radius]
	for cell in _solid_cells(line):
		_solids.get_or_add(cell, []).append(line)
	return line

func remove_solid(line: Array) -> void:
	for cell in _solid_cells(line):
		_solids[cell].erase(line)

func _solid_cells(line: Array) -> Array[Vector2i]:
	var low: Vector2 = (line[0].min(line[1]) - Vector2.ONE * (line[2] + 0.5)) / CELL
	var high: Vector2 = (line[0].max(line[1]) + Vector2.ONE * (line[2] + 0.5)) / CELL
	var cells: Array[Vector2i] = []
	for x in range(floori(low.x), floori(high.x) + 1):
		for y in range(floori(low.y), floori(high.y) + 1):
			cells.append(Vector2i(x, y))
	return cells

func _mark_territory() -> void:
	for i in range(0, DIRT.size(), 2):
		var spot := ground(Vector2(DIRT[i], DIRT[i + 1]))
		_dirt.append(Vector2(spot.x, spot.z))
	var outline := PackedVector2Array()
	for i in range(0, TERRITORY.size(), 2):
		var point := ground(Vector2(TERRITORY[i], TERRITORY[i + 1]))
		outline.append(Vector2(point.x, point.z))
	_territory = Geometry2D.offset_polygon(outline, 0.4)[0]

func in_territory(point: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), _territory)

## The point itself if the dog may go there, else the nearest spot just inside.
func nearest_in_territory(point: Vector3) -> Vector3:
	if in_territory(point):
		return point
	var flat := Vector2(point.x, point.z)
	var best := Vector2.INF
	for i in _territory.size():
		var on_edge := Geometry2D.get_closest_point_to_segment(flat, _territory[i], _territory[(i + 1) % _territory.size()])
		if flat.distance_to(on_edge) < flat.distance_to(best):
			best = on_edge
	best += (best - flat).normalized() * 0.4
	return Vector3(best.x, 0, best.y)

## Room for a body of this radius? Given `from`, something it already touches only
## stops it going further in, so nothing can ever trap it.
func can_stand(point: Vector3, radius: float, from := Vector3.INF) -> bool:
	var flat := Vector2(point.x, point.z)
	if not BOUNDS.has_point(flat):
		return false
	var near: Array = _solids.get(Vector2i((flat / CELL).floor()), [])
	for line: Array in near + [house.door_line()] + (items.footprints() if items else []):
		var gap := flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, line[0], line[1]))
		if gap >= radius + line[2]:
			continue
		var was := Vector2(from.x, from.z)
		if from == Vector3.INF or gap < was.distance_to(Geometry2D.get_closest_point_to_segment(was, line[0], line[1])):
			return false
	return true

## Neither may walk into the other, only away.
func _apart(point: Vector3, mover: Actor, other: Actor) -> bool:
	var gap := point.distance_to(other.position)
	return gap > 0.75 or gap > mover.position.distance_to(other.position)

func _man_can_stand(point: Vector3) -> bool:
	# his leading foot and hand reach further than his body
	var ahead := (point - man.position).normalized() * 0.2
	return can_stand(point, MAN_RADIUS, man.position) and can_stand(point + ahead, 0.2, man.position + ahead) \
			and _apart(point, man, dog)

## The dog stays in its yard, off the porch and out of the house.
func dog_has_room(point: Vector3, from := Vector3.INF) -> bool:
	return house.height(point) == 0.0 and in_territory(point) and can_stand(point, 0.28, from)

func dog_can_stand(point: Vector3) -> bool:
	# its head is well ahead of its middle
	var nose := point + (point - dog.position).normalized() * 0.42
	var head := dog.position + (point - dog.position).normalized() * 0.42
	return dog_has_room(point, dog.position) and can_stand(nose, 0.14, head) and _apart(point, dog, man)

# --- look ---------------------------------------------------------------------

func _build_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.59, 0.86)
	env.ambient_light_energy = 0.88
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = FOG
	env.fog_depth_begin = DISTANCE - 1.0
	env.fog_depth_end = DISTANCE + 32.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.0
	var holder := WorldEnvironment.new()
	holder.environment = env
	world.add_child(holder)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.94, 0.86, 0.90)
	moon.light_energy = 0.88
	moon.rotation_degrees = Vector3(-46, -38, 0)
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.directional_shadow_max_distance = 60.0
	world.add_child(moon)

	# a faint sky fill from the right, so walls facing that way still read
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 1.0)
	fill.light_energy = 0.28
	fill.rotation_degrees = Vector3(-25, 65, 0)
	fill.light_cull_mask = 1   # it casts no shadow, so keep it off the furniture
	world.add_child(fill)

## Swap the imported materials for the pixel-art ones, shared by name.
func _dress(node: Node) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(i) as BaseMaterial3D
			mi.set_surface_override_material(i, _material(source))

func _material(source: BaseMaterial3D) -> Material:
	var name := source.resource_name
	if _materials.has(name):
		return _materials[name]
	var result: Material
	if name in FOLIAGE:
		var foliage := ShaderMaterial.new()
		foliage.shader = load("res://foliage.gdshader")
		foliage.set_shader_parameter("picture", source.albedo_texture)
		foliage.set_shader_parameter("variety", 1.0 if name == "needles" else 0.0)
		foliage.set_shader_parameter("sway", {"leaf": 0.035, "grass": 0.05, "needles": 0.02}[name])
		result = foliage
	elif name == "ground":
		var soil := ShaderMaterial.new()
		soil.shader = load("res://ground.gdshader")
		result = soil
	else:
		var solid: BaseMaterial3D = source.duplicate()
		solid.vertex_color_use_as_albedo = true
		solid.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		solid.roughness = 1.0
		solid.metallic_specular = 0.0
		if name in ["wood", "post"]:
			solid.albedo_color = Color(1.24, 1.24, 1.34)
		elif name in ["shingle", "bark"]:
			solid.albedo_color = Color(1.22, 1.22, 1.3)
		result = solid
	_materials[name] = result
	return result

func _build_outline() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var material := ShaderMaterial.new()
	material.shader = load("res://outline.gdshader")
	material.render_priority = -100   # draw before smoke and rain, or it erases them
	var screen := MeshInstance3D.new()
	screen.mesh = quad
	screen.material_override = material
	screen.extra_cull_margin = 16384.0
	world.add_child(screen)

func _build_post() -> void:
	_mist.size = SIZE
	var material := ShaderMaterial.new()
	material.shader = load("res://fog.gdshader")
	material.set_shader_parameter("grid", Vector2(SIZE / SHRINK))
	_mist.material = material
	_mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mist)

# --- weather ------------------------------------------------------------------

func _particles(at: Vector3, amount: int, lifetime: float, mesh: Mesh, colour: Color) -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	var particles := CPUParticles3D.new()
	particles.position = at   # before entering the tree, or preprocess emits at the origin
	particles.local_coords = true
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.mesh = mesh
	particles.material_override = material
	particles.color = colour
	particles.gravity = Vector3.ZERO
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(particles)
	return particles

func _fade(colour: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	gradient.colors = PackedColorArray([Color(colour, 0), colour, Color(colour, 0)])
	return gradient

func _build_weather(smoke_point: Node3D) -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.01, 0.26, 0.01)
	var rain := _particles(Vector3(0, 12, -2), 650, 1.1, streak, Color(0.66, 0.74, 0.98, 0.13))
	_rain = rain
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(15, 0.5, 12)
	rain.direction = Vector3(-0.08, -1, 0)
	rain.spread = 1.0
	rain.initial_velocity_min = 11.0
	rain.initial_velocity_max = 14.0

	_smoke_base = smoke_point.global_position
	for i in 12:
		var puff := Sprite3D.new()
		puff.texture = soft_dot()
		puff.pixel_size = 0.01
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		world.add_child(puff)
		_smoke.append(puff)

	var flake := BoxMesh.new()
	flake.size = Vector3(0.1, 0.015, 0.07)
	var leaves := _particles(ground(Vector2(400, 470)) + Vector3(0, 3.2, 0), 14, 7.0, flake, Color.WHITE)
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(2.4, 0.5, 1.4)
	leaves.gravity = Vector3(0.05, -0.12, 0)
	leaves.angular_velocity_max = 120.0
	leaves.color_ramp = _fade(Color(0.72, 0.46, 0.2))

## Each puff rises, drifts, swells and fades, then starts over.
func _drift_smoke() -> void:
	for i in _smoke.size():
		var age := fposmod(Time.get_ticks_msec() * 0.00018 + float(i) / _smoke.size(), 1.0)
		_smoke[i].position = _smoke_base + Vector3(age * 1.9, age * 1.5 + sin(age * 9.0 + i) * 0.08, 0)
		_smoke[i].scale = Vector3.ONE * (0.45 + age * 1.1)
		_smoke[i].modulate = Color(0.66, 0.70, 0.86, 0.42 * minf(age * 6.0, 1.0) * (1.0 - age) * fire.strength)

func soft_dot() -> GradientTexture2D:
	var dot := GradientTexture2D.new()
	dot.gradient = Gradient.new()
	dot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	return dot

# --- sound --------------------------------------------------------------------

func _build_sound() -> void:
	_add_bus("Outdoors", AudioEffectLowPassFilter.new())
	var echo := AudioEffectReverb.new()
	echo.room_size = 0.25
	echo.damping = 0.7
	echo.wet = 0.0
	_add_bus("Steps", echo)
	_hear(1.0)
	for track: Array in [["rain_main.ogg", -9.0], ["rain_bed.ogg", -16.0], ["music_lonely.ogg", -6.0]]:
		var stream: AudioStream = load("res://audio/" + track[0])
		stream.set("loop", true)
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = track[1]
		if track[0].begins_with("rain"):
			player.bus = "Outdoors"
		add_child(player)
		player.play()

func _add_bus(name: String, effect: AudioEffect) -> void:
	if AudioServer.get_bus_index(name) != -1:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, effect)

## Fades between the open air and the inside of the house, more muffled with the door shut.
func _hear(dt: float) -> void:
	var want := 0.0
	if house.is_indoors(man.position):
		want = 0.75 if house.open else 1.0
	elif house.is_under_roof(man.position):
		want = 0.3
	_shut_in = move_toward(_shut_in, want, dt * 1.1)
	var outdoors := AudioServer.get_bus_index("Outdoors")
	(AudioServer.get_bus_effect(outdoors, 0) as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(450.0 / 20000.0, _shut_in)
	AudioServer.set_bus_volume_db(outdoors, -7.0 * _shut_in)
	(AudioServer.get_bus_effect(AudioServer.get_bus_index("Steps"), 0) as AudioEffectReverb).wet = 0.35 * _shut_in

## A one-off sound from audio/. The dog's go through the walls like the rain does.
func play(name: String, volume: float, pitch: float, bus := "") -> void:
	var player := AudioStreamPlayer.new()
	player.bus = bus if bus else ("Outdoors" if name.begins_with("bark") or name in ["growl", "whine"] else "Master")
	player.stream = _variants(name)
	player.volume_db = volume
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()

## Every take of a sound (name_1, name_2...), never the same one twice running
## and never quite at the same pitch or loudness.
func _variants(name: String) -> AudioStreamRandomizer:
	if not _sounds.has(name):
		var takes := AudioStreamRandomizer.new()
		takes.random_pitch = 1.08
		takes.random_volume_offset_db = 2.0
		var i := 1
		while ResourceLoader.exists("res://audio/%s_%d.wav" % [name, i]):
			takes.add_stream(-1, load("res://audio/%s_%d.wav" % [name, i]))
			i += 1
		if i == 1:
			takes.add_stream(-1, load("res://audio/%s.%s" % [name, "wav" if ResourceLoader.exists("res://audio/%s.wav" % name) else "ogg"]))
		_sounds[name] = takes
	return _sounds[name]

## What is underfoot.
func surface(point: Vector3) -> String:
	if house.is_under_roof(point):
		return "wood"
	if house.height(point) > 0.0:
		return "stone"
	return "dirt" if Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), _dirt) else "grass"

func _footstep() -> void:
	var under := surface(man.position)
	play(under, {"wood": -9.0, "stone": -13.0, "dirt": -14.0, "grass": -11.0}[under], 1.0, "Steps")

# --- movement -----------------------------------------------------------------

func _process(dt: float) -> void:
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	input += Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	input = input.limit_length()
	if not busy and not sleeping:
		man.move(Vector3(input.x, 0, input.y), dt, _man_can_stand)
	if not sleeping:
		man.position.y = move_toward(man.position.y, house.height(man.position), dt * 3.0)
	brain.think(dt)
	house.fade(man.position, dt)
	_hear(dt)
	_drift_smoke()
	_move_camera(dt)
	_hint.text = _what_can_he_do()

func _what_can_he_do() -> String:
	if sleeping:
		return "E   get up"
	if _can_take_wood():
		return "E   take an armful of wood"
	if house.is_at_door(man.position):
		return "E   close the door" if house.open else "E   open the door"
	if house.is_at_hearth(man.position) and not fire.lit:
		if items.wood != null:
			return "E   lay the wood"
		if not fire.laid:
			return "the hearth is empty. there is wood on the porch"
		return "E   light the fire" if items.lit else "F   you need a flame"
	if house.is_at_bed(man.position) and items.wood == null:
		return "E   sleep"
	if chopping.hint() != "":
		return chopping.hint()
	if items.held != null:
		return "click   throw the rock"
	if items.nearest_rock() != null:
		return "E   pick up the rock"
	return ""

# --- screen -------------------------------------------------------------------

func _build_screen() -> void:
	_dark.size = SIZE
	_dark.color = Color(0.01, 0.01, 0.04, 0.0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	_label(_hint, Vector2(0, SIZE.y - 100), 30)
	var keys := Label.new()
	_label(keys, Vector2(0, SIZE.y - 50), 20)
	keys.text = "WASD move    E use    click throw    F lighter    C camera"
	keys.modulate.a = 0.6

func _label(label: Label, at: Vector2, size: int) -> void:
	label.position = at
	label.size = Vector2(SIZE.x, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(label)
