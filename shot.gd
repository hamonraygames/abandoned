extends SceneTree
## Godot --path . --script res://shot.gd -- <out.png: painting on top, scene below> [arrow actions to hold, 2s each]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	get_root().size = Vector2i(1670, 941)
	var main: Node = load("res://main.tscn").instantiate()
	get_root().add_child(main)
	main.following = false   # frame it like the painting
	await create_timer(1.0).timeout
	for action in args.slice(1):
		Input.action_press(action)
		await create_timer(2.0).timeout
		Input.action_release(action)
		print(action, " -> man at pixel ", (main.camera.unproject_position(main.man.position) * main.SHRINK).round(), "  dog ", (main.camera.unproject_position(main.dog.position) * main.SHRINK).round())
	await RenderingServer.frame_post_draw
	var shot := get_root().get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	shot.resize(1670, 941)
	var ref := Image.load_from_file(ProjectSettings.globalize_path("res://ref/chapter1.png"))
	ref.convert(Image.FORMAT_RGBA8)
	var both := Image.create(1670, 1892, false, Image.FORMAT_RGBA8)
	both.blit_rect(ref, Rect2i(0, 0, 1670, 941), Vector2i.ZERO)
	both.blit_rect(shot, Rect2i(0, 0, 1670, 941), Vector2i(0, 951))
	both.save_png(args[0])
	print("SHOT_OK ", args[0], "  fps ", Engine.get_frames_per_second())
	quit()
