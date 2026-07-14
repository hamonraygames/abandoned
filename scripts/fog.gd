extends Node2D
## A drifting band of fog. Draws its texture twice, side by side, and scrolls —
## seamless because the texture wraps in x. Slow parallax of several of these
## (set by world.gd) is most of the gloom and depth.

var tex: Texture2D
var speed := 6.0
var alpha := 0.5

func _process(dt: float) -> void:
	position.x -= speed * dt
	if tex != null and position.x <= -tex.get_width():
		position.x += tex.get_width()
	queue_redraw()

func _draw() -> void:
	if tex == null:
		return
	var w := tex.get_width()
	var col := Color(1, 1, 1, alpha)
	draw_texture(tex, Vector2(0, 0), col)
	draw_texture(tex, Vector2(w, 0), col)
