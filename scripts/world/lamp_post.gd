## Lampadaire de parc : poteau en silhouette + vraie lumière 2D avec ombres
## + rayon volumétrique + halo + poussière qui flotte dans la lumière.
##
## Concepts Godot :
## - PointLight2D : une lumière 2D. Sa forme vient d'une texture (ici un
##   dégradé radial généré en code). Elle éclaire les CanvasItem dont le
##   `light_mask` correspond à son `range_item_cull_mask`.
## - Les ombres sont projetées par les LightOccluder2D (la fille en a un).
##   Elles ne tombent que sur les objets dont le light_mask correspond au
##   `shadow_item_cull_mask` de la lumière (ici le calque 2 : sol, murs, haie).
##   Comme ça la fille projette une ombre sur la haie, mais pas sur elle-même.
@tool
class_name LampPost
extends Node2D

@export var post_height := 270.0:
	set(v):
		post_height = v
		_rebuild()
@export var arm_length := 38.0:
	set(v):
		arm_length = v
		_rebuild()
@export var light_color := Color("#E8B86A"):
	set(v):
		light_color = v
		_rebuild()
@export var energy := 1.7
@export var light_radius := 640.0:
	set(v):
		light_radius = v
		_rebuild()
@export var cone_width := 330.0
@export var cone_intensity := 0.34
## Un lampadaire fatigué qui grésille.
@export var flickering := false
@export var post_color := Color("#0B0D12")
## Le rayon est aussi une zone de danger (utilisé plus tard par les ennemis).
@export var danger_zone := false
## "park" : lampadaire à crosse ; "street" : grand poteau de rue avec bras droit.
@export_enum("park", "street") var style := "park":
	set(v):
		style = v
		_rebuild()

var light: PointLight2D
var _cone: ColorRect
var _halo: Sprite2D
var _core: Sprite2D
var _motes: CPUParticles2D
var _base_energy := 1.0
var _t := 0.0


func _ready() -> void:
	_t = randf() * 100.0
	_rebuild()


func lamp_position() -> Vector2:
	if style == "street":
		return Vector2(arm_length, -post_height + 4.0)
	return Vector2(arm_length, -post_height + 10.0)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.name.begins_with("Auto"):
			c.free()
	var head := lamp_position()

	# Rayon volumétrique : on le pose sous la lampe, jusqu'au sol.
	_cone = ColorRect.new()
	_cone.name = "AutoCone"
	var cone_h := post_height - 12.0
	_cone.size = Vector2(cone_width, cone_h)
	_cone.position = head + Vector2(-cone_width * 0.5, 4.0)
	_cone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://shaders/light_cone.gdshader")
	cm.set_shader_parameter("color", light_color)
	cm.set_shader_parameter("intensity", cone_intensity)
	cm.set_shader_parameter("top_width", 0.08)
	_cone.material = cm
	_cone.z_index = 2
	add_child(_cone)

	# La vraie lumière 2D, avec ombres douces.
	light = PointLight2D.new()
	light.name = "AutoLight"
	light.position = head + Vector2(0, 6)
	light.texture = FxTextures.radial(512, 1.6)
	light.texture_scale = light_radius / 256.0
	light.color = light_color
	light.energy = energy
	_base_energy = energy
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF13
	light.shadow_filter_smooth = 4.0
	light.shadow_color = Color(0, 0, 0, 0.85)
	light.range_item_cull_mask = 3
	light.shadow_item_cull_mask = 2
	add_child(light)

	# Halo autour de l'ampoule (additif).
	_halo = Sprite2D.new()
	_halo.name = "AutoHalo"
	_halo.texture = FxTextures.radial(256, 2.6)
	_halo.position = head + Vector2(0, 4)
	_halo.scale = Vector2.ONE * 0.75
	_halo.modulate = Color(light_color, 0.55)
	_halo.material = FxTextures.additive_material()
	_halo.z_index = 3
	add_child(_halo)
	_core = Sprite2D.new()
	_core.name = "AutoCore"
	_core.texture = FxTextures.radial(64, 1.2)
	_core.position = head + Vector2(0, 4)
	_core.scale = Vector2(0.45, 0.25)
	_core.modulate = Color(1.0, 0.95, 0.85, 0.9)
	_core.material = FxTextures.additive_material()
	_core.z_index = 3
	add_child(_core)

	# Flaque de lumière au sol (additive, très aplatie) : rend la lumière lisible
	# même sur un sol presque noir.
	var pool := Sprite2D.new()
	pool.name = "AutoPool"
	pool.texture = FxTextures.radial(256, 1.8)
	pool.position = Vector2(head.x, -2.0)
	pool.scale = Vector2(cone_width / 256.0 * 1.25, 0.32)
	pool.modulate = Color(light_color, 0.22)
	pool.material = FxTextures.additive_material()
	pool.z_index = 1
	add_child(pool)

	# Poussière / moucherons dans le faisceau.
	_motes = CPUParticles2D.new()
	_motes.name = "AutoMotes"
	_motes.position = head + Vector2(0, cone_h * 0.45)
	_motes.amount = 26
	_motes.lifetime = 7.0
	_motes.preprocess = 7.0
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.emission_rect_extents = Vector2(cone_width * 0.22, cone_h * 0.4)
	_motes.direction = Vector2(1, -0.2)
	_motes.spread = 180.0
	_motes.gravity = Vector2(0, -2)
	_motes.initial_velocity_min = 2.0
	_motes.initial_velocity_max = 9.0
	_motes.scale_amount_min = 0.02
	_motes.scale_amount_max = 0.05
	_motes.texture = FxTextures.radial(64, 1.5)
	_motes.material = FxTextures.additive_material()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(light_color, 0), Color(light_color, 0.8), Color(light_color, 0.8), Color(light_color, 0)])
	_motes.color_ramp = ramp
	_motes.z_index = 3
	add_child(_motes)
	# Bourdonnement électrique, audible seulement de près.
	if not Engine.is_editor_hint() and ResourceLoader.exists("res://assets/audio/lamp_hum.wav"):
		var hum := AudioStreamPlayer2D.new()
		hum.name = "AutoHum"
		var st: AudioStreamWAV = load("res://assets/audio/lamp_hum.wav").duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		hum.stream = st
		hum.position = head
		hum.volume_db = -30.0 if not flickering else -24.0
		hum.max_distance = 700.0
		hum.autoplay = true
		add_child(hum)
	queue_redraw()


func _process(delta: float) -> void:
	if light == null:
		return
	_t += delta
	var f := 1.0
	if flickering:
		# Grésillement : de temps en temps la lampe faiblit brutalement.
		var n := sin(_t * 31.0) * sin(_t * 7.7) * sin(_t * 1.3)
		f = 0.35 if n > 0.55 else (1.0 + n * 0.08)
	else:
		f = 1.0 + sin(_t * 9.0) * 0.012 + sin(_t * 23.0) * 0.008
	light.energy = _base_energy * f
	var a := clampf(f, 0.0, 1.2)
	_halo.modulate.a = 0.55 * a
	_core.modulate.a = 0.9 * a
	(_cone.material as ShaderMaterial).set_shader_parameter("intensity", cone_intensity * a)


func _draw() -> void:
	var c := post_color
	var h := post_height
	if style == "street":
		# Poteau de rue : fût droit, bras horizontal, tête de lampe plate
		draw_colored_polygon(PackedVector2Array([Vector2(-7, 2), Vector2(-5, -20), Vector2(5, -20), Vector2(7, 2)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, -20), Vector2(-2.5, -h), Vector2(2.5, -h), Vector2(4, -20)]), c)
		draw_line(Vector2(0, -h + 2), Vector2(arm_length, -h + 2), c, 4.0)
		draw_line(Vector2(0, -h + 26), Vector2(arm_length * 0.45, -h + 3), c, 2.0)
		var hp := lamp_position()
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-16, -8), hp + Vector2(16, -8), hp + Vector2(13, 1), hp + Vector2(-13, 1)]), c)
		return
	# Socle
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 2), Vector2(-7, -14), Vector2(7, -14), Vector2(9, 2)]), c)
	# Fût légèrement conique
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -14), Vector2(-2.5, -h), Vector2(2.5, -h), Vector2(4, -14)]), c)
	# Bague décorative
	draw_rect(Rect2(-5, -h * 0.45, 10, 4), c)
	# Crosse : arc qui part du sommet vers la lampe
	var pts := PackedVector2Array()
	var steps := 14
	for i in steps + 1:
		var t := float(i) / steps
		var a := lerpf(PI, PI * 2.0 - 0.35, t)
		pts.append(Vector2(arm_length * 0.5, -h) + Vector2(cos(a) * arm_length * 0.5, sin(a) * 16.0))
	draw_polyline(pts, c, 4.0, true)
	# Tête de lampe (cloche)
	var head := lamp_position()
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-3, -14), head + Vector2(3, -14), head + Vector2(11, 2), head + Vector2(-11, 2)]), c)
	draw_rect(Rect2(head.x - 1.5, head.y - 18, 3, 5), c)
