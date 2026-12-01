## Post-process plein écran (grain, vignette, bloom, étalonnage).
## Un CanvasLayer au-dessus du jeu contient un ColorRect plein écran avec le shader.
## Les paramètres sont exposés pour régler l'ambiance par chapitre.
class_name PostFX
extends CanvasLayer

@export var bloom := 0.7
@export var bloom_threshold := 0.5
@export var vignette := 0.55
@export var grain := 0.045
@export var contrast := 1.1
@export var saturation := 0.9
@export var exposure := 1.0
@export var highlight_tint := Color(1.0, 0.95, 0.86, 1.0)
@export var shadow_tint := Color("#0B0D12")

var rect: ColorRect


func _ready() -> void:
	layer = 100
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/post_process.gdshader")
	rect.material = m
	add_child(rect)
	apply()


func apply() -> void:
	var m := rect.material as ShaderMaterial
	m.set_shader_parameter("bloom", bloom)
	m.set_shader_parameter("bloom_threshold", bloom_threshold)
	m.set_shader_parameter("vignette", vignette)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("contrast", contrast)
	m.set_shader_parameter("saturation", saturation)
	m.set_shader_parameter("exposure", exposure)
	m.set_shader_parameter("highlight_tint", highlight_tint)
	m.set_shader_parameter("shadow_tint", shadow_tint)
