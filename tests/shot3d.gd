extends SceneTree
## Renders the 3D game for a moment and saves a PNG, so the pixel-3D look can be
## eyeballed without a human at the keyboard. Run WITHOUT --headless (needs a real
## renderer + the SubViewport):
##   Godot --path . --script res://tests/shot3d.gd -- <out.png> <frames> [sheltered]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "res://shot3d.png"
	var frames: int = int(args[1]) if args.size() > 1 else 90
	var mode: String = args[2] if args.size() > 2 else "start"

	var game: Node = load("res://scenes/game.tscn").instantiate()
	get_root().add_child(game)
	await process_frame
	await process_frame

	# skip the black fade so screenshots show the scene
	var fade = game.get("_fade")
	if fade:
		fade.color = Color(0, 0, 0, 0)

	if mode == "sheltered":
		# jump past the intro to the settled payoff
		var bb: Node = get_root().get_node("Blackboard")
		var man: Node = game.get("_man")
		game.set("_phase", 2)                  # Phase.SETTLED
		if man:
			man.set("locked", false)
			man.position = man.get("corner")   # the dry doorway
			man.set("seated", true)
		bb.set_flag("board_placed", true)
		bb.set_flag("man_seated", true)

	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	await process_frame

	var img := get_root().get_texture().get_image()
	var err := img.save_png(out)
	if err == OK:
		print("SHOT_OK ", out)
	else:
		printerr("SHOT_FAIL ", err)
	quit(0 if err == OK else 1)
