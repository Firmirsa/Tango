## Phares de la camionnette (vue de profil, cachée derrière la haie) :
## deux faisceaux volumétriques + une vraie lumière 2D qui balaie le décor.
## Utilisé dans le prologue (enlèvement) et plus tard comme zone de danger.
class_name Headlights
extends Node2D

@export var color := Color("#c9cfdb")     # blanc froid tiré de la brume du parc
@export var beam_length := 760.0
@export var beam_width := 220.0
@export var energy := 2.2
## Direction du faisceau (+1 vers la droite, -1 vers la gauche)
@export var direction := 1.0

var light: PointLight2D
var _beams: Array[ColorRect] = []
var intensity := 1.0:
	set(v):
		intensity = v
		_apply()


func _ready() -> void:
	light = PointLight2D.new()
	light.texture = FxTextures.radial(512, 1.3)
	light.texture_scale = beam_length / 256.0
	light.scale = Vector2(1.6, 0.55)
	light.position = Vector2(direction * beam_length * 0.45, 10)
	light.color = color
	light.energy = energy
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	light.range_item_cull_mask = 3
	light.shadow_item_cull_mask = 2
	add_child(light)
	# Deux faisceaux légèrement décalés (les deux phares)
	for i in 2:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = Vector2(beam_width, beam_length)
		# Rotation -90° (ou +90°) : l'axe "longueur" du faisceau devient horizontal.
		r.rotation = -PI * 0.5 * direction
		r.position = Vector2(0, beam_width * 0.5 * direction + i * 6.0)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/light_cone.gdshader")
		m.set_shader_parameter("color", color)
		m.set_shader_parameter("intensity", 0.28)
		m.set_shader_parameter("top_width", 0.06)
		m.set_shader_parameter("flicker", 0.01)
		r.material = m
		add_child(r)
		_beams.append(r)
	# Petit halo sur les optiques
	var halo := Sprite2D.new()
	halo.texture = FxTextures.radial(128, 2.4)
	halo.material = FxTextures.additive_material()
	halo.modulate = Color(color, 0.9)
	halo.scale = Vector2(0.5, 0.35)
	add_child(halo)
	_apply()


func _apply() -> void:
	if light == null:
		return
	light.energy = energy * intensity
	modulate.a = clampf(intensity, 0.0, 1.0)
	for b in _beams:
		(b.material as ShaderMaterial).set_shader_parameter("intensity", 0.28 * intensity)
