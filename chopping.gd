extends Node
## The axe and the trees: felling, trimming, cutting into logs, and the pile by the house.

const Logs := preload("res://logs.gd")
const SAVE := "user://woods.json"
const LOG_LENGTH := 0.6
const CUT_Y := 0.7                  # the tree breaks off here, and the stump stays
const TIP_AHEAD := 0.93             # where the blade stops in front of him at the end of a swing
const TIP_RIGHT := 0.17             # and how far right of his middle
const HELD := 1.15                   # the axe is a little bigger in his hands
const GRIP := 0.45                   # where along the haft the right hand holds
const STRIKE := 0.74                 # how high the blade lands, measured from the captured swing
const LYING := PI / 2 - 0.1          # how far over a felled tree ends up; its crown rests on its branches
const HIT_HIGH := 1.25              # the swing counts once the hand has been this high

enum { STANDING, FELLED, LIMBED, CUT }

var main: Node
var man: Node3D
var has_axe := false
var stock := 0
var _scenery: Node3D
var _trees: Array[Dictionary] = []
var _loose: Array[Node3D] = []
var _pile: Array[Node3D] = []
var _block: Node3D
var _axe := Logs.axe()
var _drawn := false
var _swinging := false
var _grip_left := Vector3.ZERO
var _axe_turn := Quaternion.IDENTITY
var _label := Label.new()
var _icon := TextureRect.new()
var _bark: Material

func _init(owner_main: Node) -> void:
	main = owner_main
	man = main.man

func setup(scenery: Node3D, block_at: Vector3) -> void:
	_scenery = scenery
	_bark = main._materials.get("bark")
	for t: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://models/trees.json")):
		var oak: bool = t.kind == "oak"
		_trees.append({kind = t.kind, tall = t.tall, radius = t.radius, stage = STANDING, meshes = [],
				pos = Vector3(t.x, 0, t.z), reach = t.radius * (1.0 if oak else 0.7), dir = Vector3.ZERO,
				solids = [], pivot = null, stump = [], trunk = [], crown = []})
	for node in scenery.get_children():
		var name := String(node.name).split("_")
		if name[0] == "Tree" and name.size() > 2:
			var tree := _trees[int(name[1])]
			tree.meshes.append(node)
			tree[name[2]].append(node)
			if name[2] == "stump":
				tree.pos.y = node.position.y
	for tree in _trees:
		tree.solids.append(main.add_solid(Vector2(tree.pos.x, tree.pos.z), Vector2(tree.pos.x, tree.pos.z), tree.reach))
	_block = Logs.chopping_block()
	_block.position = block_at
	main.world.add_child(_block)
	main.world.add_child(_axe)
	_axe.visible = false
	_label.position = Vector2(30, 22)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_constant_override("outline_size", 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	main.add_child(_label)
	_icon.position = Vector2(30, 22)
	_icon.texture = _axe_icon()
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.size = Vector2(96, 96)
	_icon.visible = false
	main.add_child(_icon)
	_load()

func _process(dt: float) -> void:
	if _drawn:
		var hand: Vector3 = man.hand("R")
		var ahead := Vector3(sin(man.rotation.y), 0, cos(man.rotation.y))
		var along: Vector3
		var edge: Vector3
		var origin: Vector3
		if _swinging:
			along = (man.animated_hand("R") - man.animated_hand("L")).normalized()
			var level := Vector3(along.x, 0, along.z)
			var forward := level.normalized() if level.length() > 0.05 else ahead
			edge = (forward * along.y - Vector3.UP * level.length()).normalized()
			origin = hand - along * GRIP * HELD
			_grip_left = hand - along * 0.5
		else:
			var bone: int = man.skeleton.find_bone("fore.R")
			var elbow: Vector3 = (man.skeleton.global_transform * man.skeleton.get_bone_global_pose(bone)).origin
			along = (hand - elbow).normalized()
			edge = (ahead - along * ahead.dot(along)).normalized()
			origin = hand
		var wanted := Basis(edge, along, edge.cross(along)).get_rotation_quaternion()
		_axe_turn = wanted if _axe.visible == false else _axe_turn.slerp(wanted, 1.0 - exp(-18.0 * dt))
		_axe.global_transform = Transform3D(Basis(_axe_turn) * Basis.from_scale(Vector3.ONE * HELD), origin)
	_axe.visible = _drawn
	_icon.visible = has_axe
	_label.position.x = 140 if has_axe else 30
	_label.position.y = 50 if has_axe else 22
	_label.text = "logs piled: %d" % stock if stock > 0 else ""

func _axe_icon() -> ImageTexture:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for i in 11:
		image.set_pixel(2 + i, 13 - i, Color(0.55, 0.38, 0.22))
		image.set_pixel(3 + i, 13 - i, Color(0.38, 0.25, 0.15))
	for x in range(8, 14):
		for y in range(1, 7):
			if (x - 8) + (y - 1) < 8 and not (x < 9 and y > 4):
				image.set_pixel(x, y, Color(0.72, 0.78, 0.86) if y < 4 else Color(0.5, 0.56, 0.66))
	return ImageTexture.create_from_image(image)

# --- what he can do here -------------------------------------------------------

func hint() -> String:
	var it := _choice()
	return it.text if it.has("text") else ""

func action() -> Callable:
	var it := _choice()
	return it.run if it.has("run") else Callable()

func _choice() -> Dictionary:
	var items: Node = main.items
	if items.held != null or man.acting():
		return {}
	if items.wood != null:
		if items.wood.has_meta("logs") and _near_pile():
			return {text = "E   stack the logs", run = _stack}
		return {}
	if not has_axe and _flat(man.position, _block.position) < 1.6:
		return {text = "E   take the axe", run = _take_axe}
	var logs := _nearest_log()
	if logs != null:
		return {text = "E   pick up the logs", run = _pick_up_logs.bind(logs)}
	if stock > 0 and _near_pile() and items.stack == null:
		return {text = "E   take logs from the pile", run = _take_from_pile}
	if not has_axe:
		return {}
	var tree := _tree_in_reach()
	if tree.is_empty():
		return {}
	match tree.stage:
		STANDING: return {text = "E   chop the tree down", run = _chop_down.bind(tree)}
		FELLED: return {text = "E   trim the branches", run = _trim.bind(tree)}
		LIMBED: return {text = "E   cut it into logs", run = _buck.bind(tree)}
	return {}

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _tree_in_reach() -> Dictionary:
	var best := {}
	var best_gap := 1.4
	for tree in _trees:
		if tree.stage == CUT or _flat(tree.pos, man.position) > tree.tall + 2.0:
			continue
		var gap: float
		if tree.stage == STANDING:
			gap = _flat(tree.pos, man.position) - tree.reach
		else:
			var a := Vector2(tree.pos.x, tree.pos.z)
			var b: Vector2 = a + Vector2(tree.dir.x, tree.dir.z) * float(tree.tall) * 0.85
			var me := Vector2(man.position.x, man.position.z)
			gap = me.distance_to(Geometry2D.get_closest_point_to_segment(me, a, b)) - float(tree.reach) * 0.5
		if gap < best_gap:
			best = tree
			best_gap = gap
	return best

# --- the axe -------------------------------------------------------------------

func _take_axe() -> void:
	var stuck := _block.get_node("Axe")
	await man.walk_to(_block.position + (man.position - _block.position).normalized() * 0.75, main._man_can_stand)
	await man.turn_to(_block.position)
	var grip := func() -> Vector3: return stuck.to_global(Vector3(0, 0.45, 0))
	await man.reach("R", grip, 0.7)
	await _wait(0.25)
	var lift := func() -> Vector3: return stuck.to_global(Vector3(0, 0.45, 0)) + Vector3(0, 0.35, 0)
	man.reach("R", lift, 0.45)
	main.play("wood", -6.0, 0.8)
	await _wait(0.2)
	stuck.visible = false
	_drawn = true
	await _wait(0.3)
	has_axe = true
	await _stow()
	_save()

func _draw() -> void:
	if main.items.lit:
		await main.items.toggle_lighter()
	await man.reach("R", func() -> Vector3: return man.on_bone("hips", Vector3(-0.25, 1.0, -0.1)), 0.45)
	_drawn = true
	man.let_go("R", 0.4)
	await _wait(0.3)

func _stow() -> void:
	await man.reach("R", func() -> Vector3: return man.on_bone("hips", Vector3(-0.25, 1.0, -0.1)), 0.45)
	_drawn = false
	man.let_go("R", 0.4)
	man.pose("idle" + man.carry, 0.3)
	await _wait(0.4)

## Swings until the axe has struck `count` times, once per real blow of the swing.
func _swing(count: int, on_hit: Callable) -> void:
	man.pose("chop", 0.3)
	_swinging = true
	man.lean_in(false)
	man.reach("L", func() -> Vector3: return _grip_left, 0.25)
	var hits := 0
	var armed := false
	var since := 0.0
	while hits < count:
		await get_tree().process_frame
		since += get_process_delta_time()
		var up: float = man.hand("R").y - man.position.y
		var ahead := Vector3(sin(man.rotation.y), 0, cos(man.rotation.y))
		var tip: Vector3 = _axe.global_position + (_axe.global_basis.y * 0.62 + _axe.global_basis.x * 0.19) * HELD
		if up > HIT_HIGH:
			armed = true
		elif armed and (tip - man.position).dot(ahead) > TIP_AHEAD - 0.05 and since > 0.4:
			armed = false
			since = 0.0
			hits += 1
			on_hit.call(hits)
	_swinging = false
	man.lean_in(true)
	man.let_go("L", 0.3)
	await _wait(0.35)
	man.pose("idle" + man.carry, 0.35)

func _strike(at: Vector3, towards: Vector3, sound: String, colour: Color, amount := 7) -> void:
	main.play(sound, -4.0, randf_range(0.85, 1.12))
	_burst(at, towards + Vector3.UP * 0.6, colour, amount, 2.4, 0.035)

func _burst(at: Vector3, direction: Vector3, colour: Color, amount: int, speed: float, size: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * size
	bit.material = material
	var puff := CPUParticles3D.new()
	puff.mesh = bit
	puff.amount = amount
	puff.lifetime = 0.8
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.direction = direction.normalized()
	puff.spread = 45.0
	puff.initial_velocity_min = speed * 0.5
	puff.initial_velocity_max = speed
	puff.gravity = Vector3(0, -7.0, 0)
	puff.position = at
	main.world.add_child(puff)
	puff.emitting = true
	get_tree().create_timer(1.5).timeout.connect(puff.queue_free)

# --- felling -------------------------------------------------------------------

func _chop_down(tree: Dictionary) -> void:
	await _draw()
	var dir: Vector3 = ((tree.pos - man.position) * Vector3(1, 0, 1)).normalized()
	var stand: Vector3 = tree.pos - dir * (TIP_AHEAD - 0.06 + _radius_at(tree, STRIKE)) - dir.cross(Vector3.UP) * TIP_RIGHT
	if not await man.walk_to(stand, main._man_can_stand):
		await _stow()
		return
	await man.turn_to(man.position + dir)
	tree.dir = dir
	_pivot(tree)
	var notch := _notch(tree)
	var need := 3 + int(tree.radius * 22)
	await _swing(need, func(hit: int) -> void:
		notch.mesh.size.y = 0.08 + 0.14 * hit / need
		_strike(tree.pos + Vector3(0, STRIKE, 0) - dir * _radius_at(tree, STRIKE), -dir, "chop", Color(0.85, 0.68, 0.45)))
	await _topple(tree)
	await _stow()
	_save()

func _pivot(tree: Dictionary) -> void:
	if tree.pivot != null:
		return
	var pivot := Node3D.new()
	_scenery.add_child(pivot)
	pivot.position = tree.pos + Vector3(0, CUT_Y, 0)
	for mesh: Node3D in tree.trunk + tree.crown:
		mesh.reparent(pivot)
	tree.pivot = pivot

func _notch(tree: Dictionary) -> MeshInstance3D:
	var cut := BoxMesh.new()
	cut.size = Vector3(_radius_at(tree, STRIKE) * 1.1, 0.08, 0.03)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.68, 0.45)
	cut.material = material
	var notch := MeshInstance3D.new()
	notch.mesh = cut
	notch.position = Vector3(0, STRIKE - CUT_Y, 0) - tree.dir * _radius_at(tree, STRIKE) * 0.97
	notch.rotation.y = atan2(tree.dir.x, tree.dir.z)
	tree.pivot.add_child(notch)
	tree.notch = notch
	return notch

## A rod hinged at its foot: it creaks, leans slowly, then gathers speed and lands.
func _topple(tree: Dictionary) -> void:
	tree.notch.visible = false
	_outline_wood(tree)
	var pivot: Node3D = tree.pivot
	var axis: Vector3 = Vector3.UP.cross(tree.dir).normalized()
	var length: float = tree.tall * 0.9 - CUT_Y
	main.play("crack", -2.0, randf_range(0.9, 1.05))
	var t := 0.0
	while t < 1.1:
		await get_tree().process_frame
		t += get_process_delta_time()
		pivot.basis = Basis(axis, 0.012 * sin(t * 25.0) * t)
	var angle := 0.0
	var speed := 0.06
	var bounces := 0
	var rustled := false
	while true:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		speed += 1.5 * 9.8 / length * sin(angle + 0.12) * dt
		angle += speed * dt
		if angle > 0.7 and not rustled:
			rustled = true
			main.play("leaves", -3.0, randf_range(0.9, 1.1))
		if angle >= LYING:
			angle = LYING
			main.play("thud", -2.0 - bounces * 5.0, randf_range(0.9, 1.1) + bounces * 0.1)
			main.shake = maxf(main.shake, 0.05 * (1.0 - bounces * 0.5) * clampf(tree.tall / 5.0, 0.5, 1.3))
			_burst(tree.pos + tree.dir * length * 0.9, Vector3.UP, Color(0.18, 0.3, 0.26), 22, 3.0, 0.05)
			if bounces < 2 and speed > 0.9:
				speed = -speed * 0.2 / (bounces + 1)
				bounces += 1
			else:
				pivot.basis = Basis(axis, angle)
				break
		pivot.basis = Basis(axis, angle)
	var slide := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slide.tween_property(pivot, "position", _resting(tree), 0.3)
	await slide.finished
	tree.stage = FELLED
	_leave_stump(tree)
	tree.solids.append(main.add_solid(Vector2(tree.pos.x, tree.pos.z),
			Vector2(tree.pos.x, tree.pos.z) + Vector2(tree.dir.x, tree.dir.z) * length * 0.8, tree.reach * 0.45))

func _leave_stump(tree: Dictionary) -> void:
	for line: Array in tree.solids:
		main.remove_solid(line)
	tree.solids.clear()
	tree.solids.append(main.add_solid(Vector2(tree.pos.x, tree.pos.z), Vector2(tree.pos.x, tree.pos.z), tree.radius * 0.8))

## The felled trunk's foot rests just beyond the stump, on the ground.
func _kick(tree: Dictionary) -> float:
	return _radius_at(tree, CUT_Y) + 0.06

func _resting(tree: Dictionary) -> Vector3:
	return tree.pos + tree.dir * _kick(tree) + Vector3(0, _radius_at(tree, CUT_Y), 0)

func _plain(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	return material

# --- trimming ------------------------------------------------------------------

## Where along a felled tree, `d` metres from its foot, in the world.
func _along(tree: Dictionary, d: float) -> Vector3:
	var s := d - CUT_Y
	return tree.pos + tree.dir * (_kick(tree) + s * cos(PI / 2 - LYING)) + Vector3(0, _radius_at(tree, CUT_Y) + s * sin(PI / 2 - LYING), 0)

func _side(tree: Dictionary) -> float:
	return signf(tree.dir.cross(Vector3.UP).dot(man.position - tree.pos)) if absf(tree.dir.cross(Vector3.UP).dot(man.position - tree.pos)) > 0.01 else 1.0

## Walks beside the trunk at `d` and turns to it.
func _beside(tree: Dictionary, d: float, side: float) -> bool:
	var out: Vector3 = tree.dir.cross(Vector3.UP) * side
	var spot: Vector3 = _along(tree, d) + out * (tree.reach * 0.45 + 0.85)
	spot.y = 0.0
	if not await man.walk_to(spot, main._man_can_stand):
		return false
	await man.turn_to(_along(tree, d))
	return true

func _trim(tree: Dictionary) -> void:
	await _draw()
	var side := _side(tree)
	var step := 1.3
	var d := 0.9
	var top: float = tree.tall * 0.88
	while d < top + step:
		if not await _beside(tree, minf(d, top), side):
			_clear(tree, 0.0)
			await _stow()
			return
		await _swing(3, func(_hit: int) -> void:
			_strike(_along(tree, minf(d, top)) + Vector3(0, 0.2, 0), Vector3.UP, "leaves", Color(0.2, 0.36, 0.28), 12))
		_clear(tree, d)
		d += step
		if d >= top + step:
			_clear(tree, 100.0)
	tree.stage = LIMBED
	await _stow()
	_save()

## The branches and needles up to `height` along the trunk are gone.
func _clear(tree: Dictionary, height: float) -> void:
	for mesh: MeshInstance3D in tree.meshes:
		var part := String(mesh.name)
		if part.ends_with("crown_bark"):
			mesh.visible = height < 1.5
		elif part.ends_with("needles") or part.ends_with("leaf"):
			mesh.set_instance_shader_parameter("cleared", height - CUT_Y)
		elif part.ends_with("paint"):
			mesh.visible = height < 1.0

# --- cutting into logs ---------------------------------------------------------

func _radius_at(tree: Dictionary, d: float) -> float:
	if tree.kind == "oak":
		return tree.radius * (1.0 - 0.5 * d / tree.tall)
	var scale: float = tree.radius / 0.36
	var z := d / scale
	var r := 0.36 if z <= 0.0 else (0.36 + (0.2 - 0.36) * z / 0.4 if z < 0.4 else (0.2 + (0.15 - 0.2) * (z - 0.4) / 1.2 if z < 1.6 else 0.15 - 0.13 * (z - 1.6) / 4.05))
	return maxf(r * scale, 0.02)

func _make_log(radius_a: float, radius_b: float, length: float) -> Node3D:
	var log := Node3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius_a
	shape.top_radius = radius_b
	shape.height = length
	shape.radial_segments = 8
	shape.material = _bark if _bark else _plain(Color(0.36, 0.24, 0.18))
	var body := MeshInstance3D.new()
	body.mesh = shape
	body.rotation.z = -PI / 2
	log.add_child(body)
	for end in [-1.0, 1.0]:
		var face := CylinderMesh.new()
		face.top_radius = (radius_b if end > 0 else radius_a) * 0.96
		face.bottom_radius = face.top_radius
		face.height = 0.02
		face.material = _plain(Color(0.85, 0.68, 0.45))
		var disc := MeshInstance3D.new()
		disc.mesh = face
		disc.rotation.z = -PI / 2
		disc.position.x = end * (length / 2 + 0.002)
		log.add_child(disc)
	for part in log.get_children():
		_outlined(part)
	log.set_meta("radius", (radius_a + radius_b) / 2)
	log.set_meta("length", length)
	return log

func _outline_wood(tree: Dictionary) -> void:
	for mesh: MeshInstance3D in tree.trunk:
		_outlined(mesh)

## A light edge all round, and a stroke wherever something in front hides it, as on the man.
func _outlined(mesh: MeshInstance3D) -> void:
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://hidden_mask.gdshader")
	mask.render_priority = 1
	var rim := ShaderMaterial.new()
	rim.shader = preload("res://hidden_outline.gdshader")
	rim.render_priority = 2
	var edge := ShaderMaterial.new()
	edge.shader = preload("res://actor_rim.gdshader")
	rim.next_pass = edge
	mask.next_pass = rim
	mesh.material_overlay = mask

func _lying(tree: Dictionary, d: float, elevated: bool) -> Transform3D:
	var tilt := (PI / 2 - LYING) if elevated else 0.0
	var along := Vector3(tree.dir.x * cos(tilt), sin(tilt), tree.dir.z * cos(tilt))
	var up := (Vector3.UP - along * Vector3.UP.dot(along)).normalized()
	var r := _radius_at(tree, d)
	var s := d - CUT_Y
	var at: Vector3 = tree.pos + tree.dir * (_kick(tree) + s * cos(tilt)) + Vector3(0, _radius_at(tree, CUT_Y) + s * sin(tilt) if elevated else r, 0)
	return Transform3D(Basis(along, up, along.cross(up)), at)

func _buck(tree: Dictionary) -> void:
	await _draw()
	var side := _side(tree)
	var top: float = tree.tall * 0.9
	var starts: Array[float] = []
	var logs: Array[Node3D] = []
	var d0 := CUT_Y
	while top - d0 > 0.25:
		var length := minf(LOG_LENGTH, top - d0)
		var piece := _make_log(_radius_at(tree, d0), maxf(_radius_at(tree, d0 + length), 0.03), length - 0.02)
		main.world.add_child(piece)
		piece.transform = _lying(tree, d0 + length / 2, true)
		piece.set_meta("rest", _lying(tree, d0 + length / 2, false))
		starts.append(d0)
		logs.append(piece)
		_loose.append(piece)
		d0 += length
	for mesh: MeshInstance3D in tree.trunk:
		mesh.visible = false
	tree.pivot.visible = false
	tree.stage = CUT
	_save()
	var reachable := true
	for k in logs.size():
		var piece := logs[k]
		var length: float = piece.get_meta("length") + 0.02
		var mid := starts[k] + length / 2
		reachable = reachable and await _beside(tree, mid, side)
		if reachable:
			await _swing(2 + int(piece.get_meta("radius") * 10), func(_hit: int) -> void:
				_strike(_along(tree, starts[k] + length - 0.1), -tree.dir.cross(Vector3.UP) * side, "chop", Color(0.85, 0.68, 0.45)))
		var from := piece.transform
		var to: Transform3D = piece.get_meta("rest")
		to.origin -= tree.dir * 0.12 * (logs.size() - k) * 0.25
		piece.set_meta("rest", to)
		var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_method(func(t: float) -> void: piece.transform = from.interpolate_with(to, t), 0.0, 1.0, 0.3)
		await tween.finished
		main.play("thud", -9.0, randf_range(1.3, 1.6))
		piece.remove_meta("rest")
		_save()
	for line: Array in tree.solids.slice(1):
		main.remove_solid(line)
	tree.solids = tree.solids.slice(0, 1)
	await _stow()
	_save()

# --- carrying and stacking -----------------------------------------------------

func _nearest_log() -> Node3D:
	if main.items.wood != null:
		return null
	var best: Node3D = null
	for piece in _loose:
		var gap := _flat(piece.position, man.position)
		if gap < 1.2 and (best == null or gap < _flat(best.position, man.position)):
			best = piece
	return best

func _bundle(pieces: Array[Node3D]) -> Node3D:
	var bundle := Node3D.new()
	var x: Vector3 = pieces[0].global_basis.x
	bundle.rotation.y = atan2(-x.z, x.x)
	bundle.position = pieces[0].position
	main.world.add_child(bundle)
	bundle.set_meta("logs", true)
	var slots := [Vector3(0, 0, -0.1), Vector3(0, 0, 0.1), Vector3(0, 0.15, 0)]
	for i in pieces.size():
		var piece := pieces[i]
		piece.reparent(bundle)
		piece.transform = Transform3D(Basis.IDENTITY, slots[i] * maxf(1.0, piece.get_meta("radius") * 7.0))
	return bundle

func _pick_up_logs(first: Node3D) -> void:
	var near: Array[Node3D] = []
	for piece in _loose:
		if piece != first and _flat(piece.position, first.position) < 1.4:
			near.append(piece)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _flat(a.position, first.position) < _flat(b.position, first.position))
	var pieces: Array[Node3D] = [first]
	pieces.append_array(near.slice(0, 2))
	for piece in pieces:
		_loose.erase(piece)
	await main._gather(_bundle(pieces))
	_save()

func _pile_slot(k: int) -> Transform3D:
	var layer := k / 6
	var col := k % 6
	var at: Vector3 = main.house.at(0.25 + col * 0.27 + (0.13 if layer % 2 else 0.0), -1.65, layer * 0.2 + 0.12)
	return Transform3D(Basis(Vector3.UP, main.house.yaw() + PI / 2), at)

func _near_pile() -> bool:
	return _flat(man.position, main.house.at(0.9, -1.65, 0.0)) < 1.5 or _flat(man.position, main.house.at(0.9, -2.3, 0.0)) < 1.0

func _stack() -> void:
	var bundle: Node3D = main.items.wood
	var pieces: Array[Node3D] = []
	for child in bundle.get_children():
		pieces.append(child)
	if not await man.walk_to(main.house.at(0.9, -2.35, 0.0), main._man_can_stand):
		return
	await man.turn_to(main.house.at(0.9, -1.65, 0.0))
	await main._set_down(main.house.at(0.9, -2.0, 0.0) + Vector3(0, 0.1, 0))
	main.items.give_up_wood()
	for piece in pieces:
		piece.reparent(main.world)
		piece.transform = _pile_slot(_pile.size())
		_pile.append(piece)
		stock += 1
	bundle.queue_free()
	main.play("wood", -4.0, 0.6)
	_save()

func _take_from_pile() -> void:
	if not await man.walk_to(main.house.at(0.9, -2.35, 0.0), main._man_can_stand):
		return
	await man.turn_to(main.house.at(0.9, -1.65, 0.0))
	var pieces: Array[Node3D] = []
	for i in mini(3, _pile.size()):
		pieces.append(_pile.pop_back())
		stock -= 1
	await main._gather(_bundle(pieces))
	_save()

# --- what stays done -----------------------------------------------------------

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()

func _save() -> void:
	var trees := {}
	for i in _trees.size():
		var tree := _trees[i]
		if tree.stage != STANDING:
			trees[str(i)] = {stage = tree.stage, dir = [tree.dir.x, tree.dir.z]}
	var loose := []
	var lying: Array[Node3D] = _loose.duplicate()
	var carried: Node3D = main.items.wood
	if carried != null and carried.has_meta("logs"):
		for child in carried.get_children():
			if child.has_meta("radius"):
				lying.append(child)
	for piece in lying:
		var at: Transform3D = piece.get_meta("rest") if piece.has_meta("rest") else piece.global_transform
		if piece.get_parent() == carried and carried != null:
			at = Transform3D(Basis(Vector3.UP, man.rotation.y + PI / 2), man.position + Vector3(0, 0.1, 0) + Basis(Vector3.UP, man.rotation.y) * Vector3(0.25 * loose.size() - 0.25, 0, 0.6))
		var x := at.basis.x
		loose.append([at.origin.x, at.origin.y, at.origin.z, atan2(-x.z, x.x), piece.get_meta("radius"), piece.get_meta("length")])
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({axe = has_axe, stock = stock, trees = trees, loose = loose}))

func _load() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	has_axe = saved.get("axe", false)
	_block.get_node("Axe").visible = not has_axe
	for key: String in saved.get("trees", {}):
		var tree := _trees[int(key)]
		var info: Dictionary = saved.trees[key]
		tree.dir = Vector3(info.dir[0], 0, info.dir[1])
		tree.stage = int(info.stage)
		_pivot(tree)
		_leave_stump(tree)
		_outline_wood(tree)
		tree.pivot.basis = Basis(Vector3.UP.cross(tree.dir).normalized(), LYING)
		tree.pivot.position = _resting(tree)
		match tree.stage:
			FELLED:
				tree.solids.append(main.add_solid(Vector2(tree.pos.x, tree.pos.z),
						Vector2(tree.pos.x, tree.pos.z) + Vector2(tree.dir.x, tree.dir.z) * tree.tall * 0.72, tree.reach * 0.45))
			LIMBED:
				_clear(tree, 100.0)
				tree.solids.append(main.add_solid(Vector2(tree.pos.x, tree.pos.z),
						Vector2(tree.pos.x, tree.pos.z) + Vector2(tree.dir.x, tree.dir.z) * tree.tall * 0.72, tree.reach * 0.45))
			CUT:
				tree.pivot.visible = false
	for l: Array in saved.get("loose", []):
		var piece := _make_log(l[4], l[4], l[5])
		main.world.add_child(piece)
		piece.transform = Transform3D(Basis(Vector3.UP, l[3]), Vector3(l[0], l[1], l[2]))
		_loose.append(piece)
	for i in int(saved.get("stock", 0)):
		var piece := _make_log(0.1, 0.1, 0.55)
		main.world.add_child(piece)
		piece.transform = _pile_slot(_pile.size())
		_pile.append(piece)
		stock += 1
