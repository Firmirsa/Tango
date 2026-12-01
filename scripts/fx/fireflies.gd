## Lucioles : petits points lumineux qui errent doucement au-dessus des buissons.
## Dessinés à la main (pas de particules) pour avoir un vol erratique naturel.
@tool
class_name Fireflies
extends Node2D

@export var count := 10
@export var area := Vector2(500, 160)
@export var color := Color("#E8B86A")
@export var size := 0.18

var _flies := []
var _t := 0.0
var _tex: Texture2D


func _ready() -> void:
	_tex = FxTextures.radial(64, 1.8)
	material = FxTextures.additive_material()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	for i in count:
		_flies.append({
			"home": Vector2(rng.randf_range(-0.5, 0.5) * area.x, -rng.randf() * area.y),
			"phase": rng.randf() * 100.0,
			"speed": rng.randf_range(0.2, 0.5),
			"blink": rng.randf_range(0.3, 0.9),
		})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for f in _flies:
		var ph: float = f.phase + _t * f.speed
		var p: Vector2 = f.home + Vector2(sin(ph * 1.3) * 40.0 + sin(ph * 3.1) * 10.0, cos(ph * 0.9) * 22.0 + sin(ph * 2.3) * 8.0)
		# Clignotement doux
		var b := pow(maxf(0.0, sin(_t * f.blink * 2.0 + f.phase)), 3.0)
		var a := 0.15 + 0.85 * b
		var s: float = size * (0.7 + 0.5 * b)
		draw_texture_rect(_tex, Rect2(p - Vector2(32, 32) * s * 2.0, Vector2(64, 64) * s * 2.0), false, Color(color, a * 0.5))
		draw_texture_rect(_tex, Rect2(p - Vector2(32, 32) * s * 0.4, Vector2(64, 64) * s * 0.4), false, Color(1, 0.95, 0.8, a))
