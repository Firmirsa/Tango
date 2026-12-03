## Le collier rouge de Tango, tombé dans l'herbe. Il scintille faiblement
## (petit reflet sur la médaille) pour attirer l'œil, sans aucun texte.
class_name CollarPickup
extends Node2D

var _t := 0.0
var _glint: Sprite2D


func _ready() -> void:
	add_to_group("pickup")
	z_index = 6
	light_mask = 3
	_glint = Sprite2D.new()
	_glint.texture = FxTextures.radial(64, 2.2)
	_glint.material = FxTextures.additive_material()
	_glint.position = Vector2(5, -3)
	_glint.scale = Vector2.ONE * 0.35
	add_child(_glint)


func pickup_kind() -> String:
	return "collar"


func can_be_picked() -> bool:
	return visible


func carry_point() -> Vector2:
	return global_position


func _process(delta: float) -> void:
	_t += delta
	# Scintillement : un éclat bref toutes les ~2 s
	var g := pow(maxf(0.0, sin(_t * 3.1)), 24.0)
	_glint.modulate = Color(Palette.PARK_LAMP, 0.15 + 0.8 * g)


func _draw() -> void:
	# Collier posé à plat dans l'herbe (ellipse écrasée) + médaille
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * 9.0, -2.5 + sin(a) * 2.6))
	draw_polyline(pts, Palette.COLLAR, 2.2, true)
	draw_circle(Vector2(5, -1), 1.8, Palette.PARK_MIST.darkened(0.1))
