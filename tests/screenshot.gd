extends SceneTree
## Renders the world for a moment and saves a PNG, so the slice can be eyeballed
## without a human at the keyboard. Run WITHOUT --headless (needs a real renderer):
##   Godot --path . --script res://tests/screenshot.gd -- <out.png> <frames>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "res://shot.png"
	var frames: int = int(args[1]) if args.size() > 1 else 90

	var mode: String = args[2] if args.size() > 2 else "start"

	var world: Node = load("res://scenes/world.tscn").instantiate()
	get_root().add_child(world)
	await process_frame

	if mode == "sheltered":
		# compose the payoff: the man seated under the placed board, the roof "on".
		var bb: Node = get_root().get_node("Blackboard")
		var man: Node = world.get("_man")
		man.position = Vector2(206, 166)   # the dry doorstep
		man.set("seated", true)
		bb.set_flag("board_placed", true)
		bb.set_flag("man_seated", true)    # -> derives sheltered -> audio + glow

	# let physics/process + a few draws settle
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw

	var img := get_root().get_texture().get_image()
	var err := img.save_png(out)
	if err == OK:
		print("SHOT_OK ", out)
	else:
		printerr("SHOT_FAIL ", err)
	quit(0 if err == OK else 1)
