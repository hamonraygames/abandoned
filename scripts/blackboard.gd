extends Node
## The world-state blackboard: the single source of truth.
##
## Design pillar: "every mechanic must express loneliness or the slow repair of it."
## Nothing reads player position or inventory to decide how the world *feels*.
## Instead, systems (audio, lighting, the man's posture) subscribe to `changed`
## and react to named flags. That indirection is what lets sound be the narrator:
## the audio buses key off `sheltered` flipping, not off "a board was placed".
##
## In the Godot production plan this is an autoload singleton with a signal —
## exactly what this is.

signal changed(key: String, value: Variant, old: Variant)

var _state := {
	# --- Circle 2: Home ---
	"board_placed": false,   # the one dry board dragged onto the one dry corner
	"sheltered": false,      # DERIVED: man is seated under cover, out of the rain

	# --- Circle 1: Self (the man) ---
	"man_seated": false,
	"man_ease": 0.0,         # 0 = slumped/tense, 1 = settled. drives posture + warmth
	"purpose": 0.0,          # 0 = heavy, slow, no reason to hurry. rises across the
	                         # game as he finds one — drives walk speed + gait weight.

	# --- Circle 4: Bond (seeded here, grown in later slices) ---
	"dog_distance": 1.0,     # 1 = far & barking, 0 = at your side
	"dog_agitated": true,

	# --- Environment ---
	"rain_intensity": 1.0,
	"time_of_day": 0.72,     # blue dusk — the thesis lighting
}

func get_flag(key: String) -> Variant:
	return _state.get(key)

## Set a flag. Only fires `changed` when the value actually changes, so a
## subscriber can treat a change as an event ("the roof just went on").
func set_flag(key: String, value: Variant) -> Variant:
	var old = _state.get(key)
	if old == value:
		return value
	_state[key] = value
	changed.emit(key, value, old)
	# `sheltered` is derived from man_seated + board_placed. Recompute after the
	# primary flag has emitted, so listeners see a consistent ordering.
	if key == "man_seated" or key == "board_placed":
		_update_shelter()
	return value

## Continuous nudge toward a target (easing man_ease, dog_distance, etc.).
func approach(key: String, target: float, rate: float, dt: float) -> float:
	var cur: float = _state.get(key)
	var next: float = cur + (target - cur) * minf(1.0, rate * dt)
	if absf(next - target) < 0.001:
		next = target
	set_flag(key, next)
	return next

func _update_shelter() -> void:
	# The porch is the cover; the man can only sit under it, so sitting == sheltered.
	# (The old slice also required a placed dry board; the 3D opening drops that —
	# the dog's dry porch is the shelter he takes.)
	var s: bool = _state["man_seated"]
	if s != _state["sheltered"]:
		var old = _state["sheltered"]
		_state["sheltered"] = s
		changed.emit("sheltered", s, old)
