extends Control
## The 3D pivot. Everything renders into a 480x270 SubViewport and is upscaled
## with nearest-neighbour + a palette/dither post-shader (see game.tscn) — the
## "A Short Hike" pixel-3D look. The world is built here in code, the same way the
## 2D slice built its layers: a lone hooded figure between a wrecked shelter and an
## old autumn tree, at blue dusk, in cold fog. Light does the narration now —
## DirectionalLight3D as the moon, one held-back warm lamp for the shelter.

const MODELS := "res://assets/models/world/"

# composition (world units, XZ plane; camera looks down -Z)
const BARN_POS := Vector3(-4.6, 0, -2.6)     # the big barn — a landmark wreck, off left
const BARN_YAW := 0.0
const BARN_SCALE := 1.0
const TREE_POS := Vector3(4.8, 0, -1.4)      # the old willow — its canopy is the shelter
const CORNER := Vector3(4.6, 0, 0.7)         # the dry patch UNDER the tree — shelter spot
const MAN_START := Vector3(3.6, 0, 6.2)     # out in the field — he walks in
const WP_APPROACH := Vector3(4.2, 0, 3.7)   # auto-walk ends here; player takes over
const BOARD_START := Vector3(-2.4, 0, 0.4)   # debris, near the barn
const DOG_START := Vector3(4.0, 0, 1.5)     # the dry spot under the tree is HIS
const STICK_POS := Vector3(4.0, 0, 1.7)     # the discarded thing he leaves behind
const CAM_OFFSET := Vector3(0, 7.0, 14.0)     # lower, obliquer 3/4 view (~26 deg)
const CAM_SIZE := 7.0                          # orthographic view height (world units) — closer

enum Phase { WALK_IN, CONTROL, SETTLED }

var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _man: Node3D
var _dog: Node3D
var _stick: Node3D
var _lamp: OmniLight3D
var _hint: Label
var _hint_t := 0.0
var _fade: ColorRect
var _phase := Phase.WALK_IN
var _projectiles: Array = []   # thrown objects mid-flight (ballistic)

func _ready() -> void:
	_vp = $View/SubViewport
	_world = Node3D.new()
	_vp.add_child(_world)

	_build_environment()
	_build_ground()
	_build_shelter()
	_build_tree()
	_scatter_nature()
	_build_props()
	_spawn_actors()
	_build_rain()
	_build_camera()
	_setup_hint()
	_begin_intro()

# --- helpers -----------------------------------------------------------------

func _model(file: String) -> Node3D:
	var ps := load(MODELS + file) as PackedScene
	return ps.instantiate() if ps else Node3D.new()

## Age a model: desaturate + darken each surface so a too-clean pack model reads
## weathered and abandoned, without flattening its per-part colours to one blob.
func _weather(node: Node) -> void:
	for mi in _meshes_of(node):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m = mi.get_active_material(si)
			if m is StandardMaterial3D:
				var dup: StandardMaterial3D = m.duplicate()
				var c := dup.albedo_color
				var l := (c.r + c.g + c.b) / 3.0
				dup.albedo_color = c.lerp(Color(l, l, l), 0.5) * 0.7
				dup.roughness = 1.0
				dup.metallic = 0.0
				mi.set_surface_override_material(si, dup)

func _meshes_of(node: Node) -> Array:
	var r := []
	if node is MeshInstance3D:
		r.append(node)
	for c in node.get_children():
		r += _meshes_of(c)
	return r

func _place(file: String, pos: Vector3, rot_y := 0.0, scl := 1.0, parent: Node = null) -> Node3D:
	var n := _model(file)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scl
	(parent if parent else _world).add_child(n)
	return n

# --- world -------------------------------------------------------------------

func _build_environment() -> void:
	var wenv := WorldEnvironment.new()
	var env := Environment.new()

	# dusk sky — deep blue overhead sinking to a dim cold horizon
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.09, 0.13, 0.24)
	sky_mat.sky_horizon_color = Color(0.20, 0.24, 0.34)
	sky_mat.ground_bottom_color = Color(0.05, 0.06, 0.10)
	sky_mat.ground_horizon_color = Color(0.14, 0.17, 0.24)
	sky_mat.sun_angle_max = 30.0
	sky_mat.energy_multiplier = 0.6
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.52

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15

	# cold depth fog — the world dissolves into haze, silhouettes bitten out of it
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.28, 0.40)
	env.fog_light_energy = 0.7
	env.fog_density = 0.045
	env.fog_sky_affect = 0.5
	env.fog_aerial_perspective = 0.4

	# volumetric fog — real god-ray-able haze the moon can rake through
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_albedo = Color(0.5, 0.58, 0.72)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_length = 48.0

	wenv.environment = env
	_world.add_child(wenv)

	# the moon — cold, low, raking from behind-left so figures are rim-lit
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.68, 0.77, 0.98)
	moon.light_energy = 1.3
	moon.rotation = Vector3(deg_to_rad(-32), deg_to_rad(38), 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	moon.light_angular_distance = 1.2
	_world.add_child(moon)

func _build_ground() -> void:
	# one large muted plane; the detail is the scattered models + fog + light
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	pm.subdivide_width = 32
	pm.subdivide_depth = 32
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.5, 0.4)     # multiplied down by the noise below
	mat.roughness = 0.98
	mat.metallic = 0.0
	# mottled damp earth — noise breaks the dead-flat plane from the top-down view
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.9
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = noise
	mat.albedo_texture = nt
	mat.uv1_scale = Vector3(10, 10, 10)
	mi.material_override = mat
	_world.add_child(mi)

func _build_shelter() -> void:
	# the big weathered barn — a leaning, half-fallen landmark of the abandoned
	# place (not the shelter; the tree is). It's SOLID: a static body blocks it.
	var body := StaticBody3D.new()
	body.position = BARN_POS
	_world.add_child(body)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(7.4, 6.0, 7.8)
	cs.shape = box
	cs.position = Vector3(0, 3.0, 0)
	body.add_child(cs)

	var barn := _place("barn.glb", Vector3.ZERO, deg_to_rad(BARN_YAW), BARN_SCALE, body)
	barn.rotation.z = deg_to_rad(5)                 # subsidence — it leans
	_weather(barn)
	# wreckage strewn around it
	_place("resource-planks.glb", BARN_POS + Vector3(2.6, 0, 2.4), deg_to_rad(52), 1.0)
	_place("resource-planks.glb", BARN_POS + Vector3(1.7, 0, 3.0), deg_to_rad(18), 1.0)
	_place("fence_bend.glb", BARN_POS + Vector3(3.4, 0, 2.0), deg_to_rad(20), 1.0)
	_place("log.glb", BARN_POS + Vector3(3.0, 0, 3.2), deg_to_rad(80), 1.0)

func _build_tree() -> void:
	# the old weeping willow — sad, drooping, but alive: the one thing that never
	# abandoned anything. It looms, apart from the dead trees of the treeline.
	var w := _place("Willow_Autumn_3.fbx", TREE_POS, deg_to_rad(20), 2.7)
	w.scale.y *= 1.15                               # taller, heavier
	# a gnarled dead tree + old stump beside it for the weathered, abandoned read
	_place("CommonTree_Dead_3.fbx", TREE_POS + Vector3(2.4, 0, -0.6), deg_to_rad(-50), 2.0)
	_place("stump_oldTall.glb", TREE_POS + Vector3(-1.7, 0, 0.4), 0.6, 1.1)
	# the trunk is solid — you can lean under the canopy but not walk through it
	var trunk := StaticBody3D.new()
	trunk.position = TREE_POS
	_world.add_child(trunk)
	var tcs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 4.0
	tcs.shape = cyl
	tcs.position = Vector3(0, 2.0, 0)
	trunk.add_child(tcs)

func _scatter_nature() -> void:
	# a bleak, dissolving treeline of DEAD and bare trees + rocks. Seeded so it's the
	# same frame every run (this is a composed shot, not a random field).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var trees := ["CommonTree_Dead_1.fbx", "CommonTree_Dead_5.fbx", "BirchTree_Dead_2.fbx",
		"BirchTree_Dead_4.fbx", "BirchTree_2.fbx", "BirchTree_4.fbx", "CommonTree_4.fbx"]
	for i in 22:
		var f: String = trees[rng.randi() % trees.size()]
		var x := rng.randf_range(-24, 24)
		var z := rng.randf_range(-20, -7)
		_place(f, Vector3(x, 0, z), rng.randf_range(0, TAU), rng.randf_range(1.6, 3.0))
	var rocks := ["rock_largeA.glb", "rock_largeC.glb", "rock_tallD.glb",
		"rock_smallA.glb", "rock_smallB.glb", "rock_smallE.glb", "rock_smallFlatA.glb"]
	for i in 14:
		var f: String = rocks[rng.randi() % rocks.size()]
		var x := rng.randf_range(-14, 14)
		var z := rng.randf_range(-9, 5)
		var r := _place(f, Vector3(x, 0, z), rng.randf_range(0, TAU), rng.randf_range(0.6, 1.3))
		if f.begins_with("rock_small"):
			r.add_to_group("pickable")     # loose stones can be picked up anywhere
	var flora := ["grass.glb", "grass_large.glb", "grass_leafs.glb",
		"plant_bush.glb", "plant_bushSmall.glb", "plant_bushDetailed.glb",
		"mushroom_tanGroup.glb", "flower_yellowA.glb"]
	for i in 40:
		var f: String = flora[rng.randi() % flora.size()]
		var x := rng.randf_range(-12, 12)
		var z := rng.randf_range(-6, 5)
		_place(f, Vector3(x, 0, z), rng.randf_range(0, TAU), rng.randf_range(0.7, 1.2))

var _board: Node3D

func _build_props() -> void:
	# debris of the wrecked place: a fallen plank, a cold campfire ring, old logs
	_board = _place("resource-planks.glb", BOARD_START, deg_to_rad(15), 1.0)
	_place("campfire_stones.glb", CORNER + Vector3(0.7, 0, 0.3), 0, 1.0)
	_place("log.glb", Vector3(-6.5, 0, 1.5), deg_to_rad(70), 1.0)
	_place("log_stack.glb", Vector3(-6.2, 0, 0.4), deg_to_rad(10), 1.0)
	_place("fence_simple.glb", Vector3(2.6, 0, 3.0), 0, 1.0)
	_place("fence_corner.glb", Vector3(3.6, 0, 3.0), 0, 1.0)

func _spawn_actors() -> void:
	# the man — the hooded wanderer (CharacterBody3D; instance the script directly
	# so it gets the right native base type)
	_man = (load("res://scripts/man3d.gd") as GDScript).new()
	_man.position = MAN_START
	_world.add_child(_man)
	_man.set("corner", CORNER)
	_man.connect("thrown", _on_thrown)

	# the stray dog — on the porch, his spot
	_dog = Node3D.new()
	_dog.set_script(load("res://scripts/dog3d.gd"))
	_dog.position = DOG_START
	_world.add_child(_dog)
	_dog.set("man", _man)
	_dog.set("home", DOG_START)

	# the discarded thing he leaves behind — a chewed stick (a small log)
	_stick = _place("log.glb", STICK_POS, deg_to_rad(35), 0.5)
	_stick.add_to_group("pickable")
	# loose stones near the tree — ammo to drive the dog off (or anything you pick up)
	_place("rock_smallA.glb", CORNER + Vector3(1.1, 0, 0.9), 0.4, 0.4).add_to_group("pickable")
	_place("rock_smallB.glb", CORNER + Vector3(-0.9, 0, 1.2), 1.2, 0.4).add_to_group("pickable")
	_place("rock_smallE.glb", CORNER + Vector3(0.3, 0, 1.6), 2.1, 0.4).add_to_group("pickable")

	# the one warm thing — a small fire by the dry spot under the tree, held dark
	# until he settles (he lights it when he stays)
	_lamp = OmniLight3D.new()
	_lamp.position = CORNER + Vector3(0.7, 0.5, 0.3)
	_lamp.light_color = Color(1.0, 0.62, 0.28)
	_lamp.light_energy = 0.0
	_lamp.omni_range = 8.5
	_lamp.shadow_enabled = true
	_world.add_child(_lamp)

func _build_rain() -> void:
	# cold rain over the whole scene — the opening "it's raining". The design's
	# shelter beat is carried by the audio (rain-on-roof vs rain-on-ground keyed
	# off `sheltered`), so the visible rain stays constant here.
	var rain := GPUParticles3D.new()
	rain.position = Vector3(0.5, 9, 3)
	rain.amount = 1400
	rain.lifetime = 1.1
	rain.visibility_aabb = AABB(Vector3(-20, -12, -20), Vector3(40, 24, 40))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.2, 11)
	pm.direction = Vector3(0.06, -1, 0.0)
	pm.spread = 2.0
	pm.gravity = Vector3(0, -30, 0)
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 12.0
	rain.process_material = pm

	# thin vertical streak, unshaded cold blue-white
	var streak := BoxMesh.new()
	streak.size = Vector3(0.012, 0.42, 0.012)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.62, 0.72, 0.9, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = mat
	rain.draw_pass_1 = streak
	_world.add_child(rain)

func _build_camera() -> void:
	# steep orthographic top-down — the 2.5D pixel-art frame. Orthographic (no
	# perspective convergence) is what makes the world read as a flat pixel plane
	# with depth, not a 3D render.
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = CAM_SIZE
	_cam.far = 300.0
	_cam.position = CAM_OFFSET
	_cam.look_at_from_position(_cam.position, Vector3(0, 0.4, 0), Vector3.UP)
	_world.add_child(_cam)
	_cam.make_current()

func _process(dt: float) -> void:
	_step_intro(dt)
	_step_projectiles(dt)

	# the warm lamp eases up only once he's sheltered (mirrors glow.gd)
	var target := 3.8 if Blackboard.get_flag("sheltered") else 0.0
	_lamp.light_energy = lerpf(_lamp.light_energy, target, minf(1.0, 2.0 * dt))

	# top-down follow — the man drifts toward centre-frame, keeping the fixed angle
	if _man:
		# follow him; drift slightly toward the tree so the destination stays in frame
		var focus: Vector3 = _man.position.lerp(CORNER, 0.25)
		var want := focus + CAM_OFFSET
		_cam.position = _cam.position.lerp(want, minf(1.0, 2.0 * dt))
		_cam.look_at(focus + Vector3(0, 0.4, 0), Vector3.UP)

	if _hint_t > 0.0:
		_hint_t -= dt
		_hint.modulate.a = clampf(_hint_t / 3.0, 0.0, 0.6)

# --- the opening -------------------------------------------------------------
# Black + rain + a soft sad song + footsteps. He walks in out of the dark, reaches
# the old house, takes the one dry spot on the porch — the dog's spot — and sits.
# The dog, displaced, barks and flees into the rain; the barking thins away, the
# rain muffles under the roof, the song lifts. You took his place. That is the
# whole game in ninety seconds, and it hands you its one rule: leave the door open.

func _begin_intro() -> void:
	_man.set("locked", true)                     # he auto-walks in; no control yet
	Audio.music_floor = -22.0                    # the soft sad song, from the first frame
	# black, holding, then a slow reveal
	_fade.color = Color(0, 0, 0, 1)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_fade, "color:a", 0.0, 2.6)

func _step_intro(dt: float) -> void:
	match _phase:
		Phase.WALK_IN:
			# he trudges in from the dark — slow, heavy — then hands over control
			var to := WP_APPROACH - _man.position
			to.y = 0.0
			if to.length() < 0.3:
				_man.set("locked", false)
				_phase = Phase.CONTROL
				_hint.text = "WASD  move     E  pick up a stone,  hold E  to throw it     Space  sit"
				_hint_t = 9.0
			else:
				_man.position += to.normalized() * 1.5 * dt
		Phase.CONTROL:
			# the dog defends the tree, aggressive; you drive it off (throw a stone,
			# or push into it) then take the dry spot and sit
			if _man.get("seated"):
				_phase = Phase.SETTLED
				_on_settled()
		Phase.SETTLED:
			pass

func _on_settled() -> void:
	# he took the spot, drove the dog off, and now sits alone in the dark with the
	# song. No prompt — the opening ends in stillness. The rain/music crossfade is
	# driven by the `sheltered` flag in audio.gd; the song lingers a little after.
	Audio.music_floor = -16.0
	Audio.refresh()
	_hint.text = ""
	_hint_t = 0.0

# --- pick up / throw ---------------------------------------------------------

## The man released a held object (man3d `thrown`): power 0 = a drop, else a throw.
func _on_thrown(obj: Node3D, from_pos: Vector3, dir: Vector3, power: float) -> void:
	if not is_instance_valid(obj):
		return
	obj.reparent(_world)
	obj.global_position = from_pos
	if power <= 0.0:
		obj.global_position.y = 0.06        # set it down at his feet
		obj.add_to_group("pickable")
		return
	var vel := dir * power + Vector3(0, power * 0.5, 0)   # ballistic arc
	_projectiles.append({"node": obj, "vel": vel, "hit": false})

func _step_projectiles(dt: float) -> void:
	for p in _projectiles.duplicate():
		var n: Node3D = p["node"]
		if not is_instance_valid(n):
			_projectiles.erase(p)
			continue
		p["vel"] += Vector3(0, -20.0, 0) * dt
		n.global_position += p["vel"] * dt
		# a thrown thing that passes over or lands near the dog drives it off
		# (horizontal distance — the arc flies above the small dog)
		if not p["hit"] and _dog and int(_dog.get("state")) < 2:
			var a := n.global_position
			var b: Vector3 = _dog.global_position
			var xz := Vector2(a.x - b.x, a.z - b.z).length()
			if xz < 1.6:
				p["hit"] = true
				Audio.play_yelp()
				_dog.call("spook")
		if n.global_position.y <= 0.06:
			n.global_position.y = 0.06
			n.add_to_group("pickable")            # it can be picked up again
			_projectiles.erase(p)

func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)

func _setup_hint() -> void:
	_build_fade()
	_hint = Label.new()
	_hint.text = ""
	_hint.position = Vector2(12, 250)
	_hint.modulate = Color(1, 1, 1, 0.6)
	_hint.add_theme_font_size_override("font_size", 9)
	add_child(_hint)
