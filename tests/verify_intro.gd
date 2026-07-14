extends SceneTree
## Headless logic check for the opening: drive the man to the porch and confirm
## the dog guards → flees (displacement), then that sitting sets `sheltered`.

func _initialize() -> void:
	var game: Node = load("res://scenes/game.tscn").instantiate()
	get_root().add_child(game)
	await process_frame
	await process_frame

	var bb: Node = get_root().get_node("Blackboard")
	var man: Node = game.get("_man")
	var dog: Node = game.get("_dog")
	var corner: Vector3 = man.get("corner")

	# take over from the intro and walk him to the porch by hand
	game.set("_phase", 1)          # Phase.CONTROL
	man.set("locked", false)
	var last_state := -1
	for i in 240:
		var to: Vector3 = corner - man.position
		to.y = 0.0
		if to.length() > 0.05:
			man.position += to.normalized() * 0.05
		var st: int = dog.get("state")
		if st != last_state:
			print("frame ", i, "  dog.state -> ", st, "  fled=", dog.get("fled"),
				"  man->dog=", "%.2f" % man.position.distance_to(dog.position))
			last_state = st
		await process_frame

	# now sit
	man.call("_toggle_sit")
	await process_frame
	print("after sit: seated=", man.get("seated"),
		"  sheltered=", bb.get_flag("sheltered"),
		"  dog.fled=", dog.get("fled"),
		"  dog.state=", dog.get("state"))
	quit(0)
