extends SceneTree
## Exercise the pick-up + charge-throw mechanic headlessly: pick up a stone, charge
## a throw aimed at the dog, release, and confirm the projectile flies, hits, and
## spooks the dog into fleeing.

func _initialize() -> void:
	var game: Node = load("res://scenes/game.tscn").instantiate()
	get_root().add_child(game)
	await process_frame
	await process_frame

	var man: Node = game.get("_man")
	var dog: Node = game.get("_dog")
	man.set("locked", false)
	# stand him on the shelter spot, next to the loose stones
	man.position = man.get("corner")
	await process_frame

	man.call("_try_pickup")
	var held = man.get("_held")
	print("picked up: ", held.name if held else "NOTHING")

	# aim at the dog and charge a real throw
	var to = dog.get("position") - man.position
	man.set("_face", atan2(to.x, to.z))
	man.set("_charging", true)
	man.set("_charge_t", 0.6)
	man.call("_e_release")
	print("after release: held=", man.get("_held"),
		"  projectiles=", (game.get("_projectiles") as Array).size())

	# let the projectile fly and land
	for i in 120:
		await process_frame
		if int(dog.get("state")) >= 2:
			print("dog spooked at frame ", i, "  state=", dog.get("state"), " fled=", dog.get("fled"))
			break
	print("final dog state=", dog.get("state"), " (2=FLEE 3=GONE)  fled=", dog.get("fled"))
	quit(0)
