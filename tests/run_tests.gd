extends SceneTree
## Headless logic tests. Run:
##   Godot --headless --script res://tests/run_tests.gd
##
## Verifies the core rule of the slice — that `sheltered` is derived correctly
## from the two verbs — without needing a display or audio device.

var _fails := 0

func _initialize() -> void:
	var bb: Node = load("res://scripts/blackboard.gd").new()

	# 1. Fresh world: exposed.
	_check(bb.get_flag("sheltered") == false, "starts exposed")

	# 2. Board placed but not seated -> still exposed. (A roof over an empty
	#    corner isn't shelter until he sits under it.)
	bb.set_flag("board_placed", true)
	_check(bb.get_flag("sheltered") == false, "board alone is not shelter")

	# 3. Seated under the placed board -> sheltered. This is the beat.
	bb.set_flag("man_seated", true)
	_check(bb.get_flag("sheltered") == true, "seated + board = sheltered")

	# 4. Standing back up -> exposed again (regression, not death).
	bb.set_flag("man_seated", false)
	_check(bb.get_flag("sheltered") == false, "standing up ends shelter")

	# 5. `changed` fires exactly once for a real change, never for a no-op.
	var count := {"n": 0}
	bb.changed.connect(func(k, _v, _o): if k == "man_ease": count.n += 1)
	bb.set_flag("man_ease", 0.5)
	bb.set_flag("man_ease", 0.5)   # no-op, must not fire
	bb.set_flag("man_ease", 0.9)
	_check(count.n == 2, "changed fires only on real changes")

	# 6. approach() eases toward target and snaps when close.
	bb.set_flag("man_ease", 0.0)
	for i in 500:
		bb.approach("man_ease", 1.0, 2.0, 0.016)
	_check(bb.get_flag("man_ease") == 1.0, "approach converges to target")

	bb.free()

	if _fails == 0:
		print("ALL TESTS PASSED")
		quit(0)
	else:
		printerr("%d TEST(S) FAILED" % _fails)
		quit(1)

func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok  - ", label)
	else:
		_fails += 1
		printerr("  FAIL - ", label)
