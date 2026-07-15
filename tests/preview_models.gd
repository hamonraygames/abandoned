extends SceneTree
## Render ONE model auto-framed on a neutral ground; print AABB + animation clips.
##   Godot --path . --script res://tests/preview_models.gd -- <out.png> <file>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var file: String = args[1]
	var root := Node3D.new()
	get_root().add_child(root)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.16, 0.22)
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.8
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(35), 0)
	sun.light_energy = 1.3
	root.add_child(sun)
	var m := (load(file) as PackedScene).instantiate()
	root.add_child(m)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	cam.make_current()
	for i in 6:
		await process_frame
	var ap := _find(m, "AnimationPlayer") as AnimationPlayer
	if ap:
		print("clips: ", ap.get_animation_list())
	var aabb := _aabb(m)
	print("size: ", aabb.size)
	var c := aabb.get_center()
	var r: float = maxf(aabb.size.length(), 0.5)
	cam.size = r * 1.15
	cam.position = c + Vector3(0.5, 0.35, 1).normalized() * r * 2.0
	cam.look_at_from_position(cam.position, c, Vector3.UP)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	get_root().get_texture().get_image().save_png(out)
	print("SHOT_OK ", out)
	quit(0)

func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls: return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r: return r
	return null

func _aabb(node: Node) -> AABB:
	var out := AABB(); var has := false
	for mi in _meshes(node):
		if mi.mesh == null: continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		if not has: out = a; has = true
		else: out = out.merge(a)
	return out

func _meshes(node: Node) -> Array:
	var r := []
	if node is MeshInstance3D: r.append(node)
	for c in node.get_children(): r += _meshes(c)
	return r
