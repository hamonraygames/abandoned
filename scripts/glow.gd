extends Node2D
## Light is the fourth character. As the man settles under the dry corner, a warm
## glow grows there — the first warmth in a cold blue world, the seed of the
## thesis image. A soft radial texture blended additively, so it reads as light.

var focus := Vector2.ZERO   # the dry corner, set by world.gd
var _spr: Sprite2D

func _ready() -> void:
	_spr = Sprite2D.new()
	_spr.texture = Art.glow_tex()
	_spr.position = focus
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_spr.material = mat
	_spr.modulate = Color(1, 1, 1, 0)
	add_child(_spr)

func _process(_dt: float) -> void:
	var ease_v: float = Blackboard.get_flag("man_ease")
	# a slow, shallow flicker once lit — like a small fire finding itself
	var flicker := 1.0 + sin(Time.get_ticks_msec() * 0.004) * 0.05 * ease_v
	_spr.modulate.a = ease_v * 1.0 * flicker
	_spr.scale = Vector2.ONE * (0.8 + ease_v * 0.4)
