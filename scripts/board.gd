extends Node2D
## The one dry board — a discarded thing that becomes the first piece of home.

func _ready() -> void:
	var spr := Sprite2D.new()
	spr.texture = Art.board_tex()
	add_child(spr)
