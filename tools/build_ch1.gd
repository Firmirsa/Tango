# Outil : construit la scène du chapitre 1 (les rues) -> scenes/levels/chapter1.tscn
#   godot --headless --path . res://tools/build_ch1.tscn
# Palette chapitre 1 : bleu nuit #141B2D · façades #2A3550 · sodium #D9963E · reflets #4F6A8F
extends Node

const NIGHT := Color("#141B2D")
const FACADE := Color("#2A3550")
const SODIUM := Color("#D9963E")
const REFLECT := Color("#4F6A8F")
const LEVEL_W := 4900.0

var SIL := NIGHT.darkened(0.6)     # silhouettes du premier plan (bleu nuit presque noir)
var scene_root: Node2D


func tone(d: float) -> Color:
	# Proche = presque noir ; loin = reflets bleutés dans la pluie
	return Palette.depth_tone(SIL, REFLECT, d)


func own(n: Node, parent: Node) -> Node:
	parent.add_child(n)
	n.owner = scene_root
	return n


func _ready() -> void:
	scene_root = Node2D.new()
	scene_root.name = "Chapter1"
	scene_root.set_script(load("res://scripts/levels/chapter1.gd"))
	_sky()
	_parallax()
	_world()
	var post := CanvasLayer.new()
	post.name = "PostFX"
	post.set_script(load("res://scripts/fx/post_fx.gd"))
	post.set("highlight_tint", Color(1.0, 0.93, 0.82))
	post.set("saturation", 0.85)
	own(post, scene_root)
	var path := "res://scenes/levels/chapter1.tscn"
	var packed := PackedScene.new()
	packed.pack(scene_root)
	print("Saved ", path, ": ", error_string(ResourceSaver.save(packed, path)))
	_strip_null_params(path)
	get_tree().quit()


func _strip_null_params(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var lines := f.get_as_text().split("\n")
	f.close()
	var out := PackedStringArray()
	for l in lines:
		if l.begins_with("shader_parameter/") and l.ends_with("= null"):
			continue
		out.append(l)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()


func _sky() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Sky"
	layer.layer = -100
	own(layer, scene_root)
	var rect := ColorRect.new()
	rect.name = "SkyGradient"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("top_color", NIGHT.darkened(0.35))
	m.set_shader_parameter("horizon_color", FACADE.lerp(REFLECT, 0.35))
	# Halo orangé de la ville sur les nuages bas (pollution lumineuse au sodium)
	m.set_shader_parameter("glow_color", SODIUM)
	m.set_shader_parameter("glow_strength", 0.22)
	m.set_shader_parameter("horizon", 0.72)
	m.set_shader_parameter("moon_alpha", 0.0)
	m.set_shader_parameter("cloud_color", FACADE)
	m.set_shader_parameter("cloud_amount", 0.6)
	rect.material = m
	own(rect, layer)


func _par(n: String, s: float) -> Parallax2D:
	var p := Parallax2D.new()
	p.name = n
	p.scroll_scale = Vector2(s, lerpf(s, 1.0, 0.5))
	p.z_index = int(-60.0 + s * 30.0)
	own(p, scene_root)
	return p


func _layer(parent: Node, n: String, kind: int, color: Color, s: float, base_y: float, h: Vector2, spacing: float, seed: int) -> SilhouetteLayer:
	var l := SilhouetteLayer.new()
	l.name = n
	l.kind = kind
	l.color = color
	l.x_range = Vector2(-1500, LEVEL_W * s + 1500)
	l.base_y = base_y
	l.height = h
	l.spacing = spacing
	l.seed = seed
	own(l, parent)
	return l


func _fog(parent: Node, n: String, s: float, top: float, bottom: float, density: float, center: float, width: float, z := 0, bottom_dense := 0.9) -> void:
	var r := ColorRect.new()
	r.name = n
	r.position = Vector2(-1500, top)
	r.size = Vector2(LEVEL_W * s + 3000, bottom - top)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fog.gdshader")
	m.set_shader_parameter("fog_color", REFLECT)
	m.set_shader_parameter("density", density)
	m.set_shader_parameter("band_center", center)
	m.set_shader_parameter("band_width", width)
	m.set_shader_parameter("bottom_dense", bottom_dense)
	m.set_shader_parameter("drift", Vector2(18.0 + s * 10.0, 2.0))
	r.material = m
	r.z_index = z
	r.light_mask = 0
	own(r, parent)


func _parallax() -> void:
	# Loin : immeubles et pylônes, fenêtres au sodium éparses
	var p1 := _par("P1_Towers", 0.07)
	var t := _layer(p1, "Towers", SilhouetteLayer.Kind.CITY, tone(0.78), 0.07, -60, Vector2(120, 300), 90, 101)
	t.window_color = Color(SODIUM, 0.45)
	t.window_ratio = 0.04
	_fog(p1, "Fog1", 0.07, -500, 300, 0.45, 0.7, 0.2)
	# Pavillons lointains
	var p2 := _par("P2_Houses", 0.18)
	var h2 := _layer(p2, "Houses", SilhouetteLayer.Kind.CITY, tone(0.58), 0.18, -20, Vector2(70, 130), 110, 102)
	h2.window_color = Color(SODIUM, 0.55)
	h2.window_ratio = 0.02
	_layer(p2, "Trees", SilhouetteLayer.Kind.TREES, tone(0.58), 0.18, -10, Vector2(140, 220), 260, 103)
	_fog(p2, "Fog2", 0.18, -400, 300, 0.4, 0.72, 0.18)
	# Pavillons proches, arbres de rue
	var p3 := _par("P3_Street", 0.38)
	var h3 := _layer(p3, "Houses", SilhouetteLayer.Kind.CITY, tone(0.38), 0.38, 10, Vector2(110, 190), 170, 104)
	h3.window_color = Color(SODIUM, 0.7)
	h3.window_ratio = 0.015
	_layer(p3, "Trees", SilhouetteLayer.Kind.TREES, tone(0.38), 0.38, 14, Vector2(260, 380), 420, 105)
	_fog(p3, "Fog3", 0.38, -500, 300, 0.35, 0.78, 0.16)
	# Haies et clôtures juste derrière l'action
	var p4 := _par("P4_Hedges", 0.7)
	_layer(p4, "Hedges", SilhouetteLayer.Kind.BUSHES, tone(0.2), 0.7, 30, Vector2(70, 140), 90, 106)
	_fog(p4, "Fog4", 0.7, -250, 260, 0.25, 0.85, 0.12)


func _terrain(n: String, pts: PackedVector2Array, closed: bool, col: Color, pattern := 0, grass := false) -> Terrain:
	var t := Terrain.new()
	t.name = n
	t.closed = closed
	t.points = pts
	t.fill_color = col
	t.rim_color = REFLECT.darkened(0.35)
	t.pattern = pattern
	t.pattern_color = col.lightened(0.06)
	t.grass = grass
	return t


func _world() -> void:
	var world := Node2D.new()
	world.name = "World"
	own(world, scene_root)

	# Façades et murets derrière le trottoir (reçoivent la lumière et les ombres)
	var back := SilhouetteLayer.new()
	back.name = "BackHouses"
	back.kind = SilhouetteLayer.Kind.CITY
	back.color = tone(0.26)
	back.x_range = Vector2(-600, LEVEL_W + 600)
	back.base_y = 0
	back.height = Vector2(150, 230)
	back.spacing = 220
	back.seed = 107
	back.window_color = Color(SODIUM, 0.8)
	back.window_ratio = 0.012
	back.receives_light = true
	back.z_index = -8
	own(back, world)

	# Lampadaires au sodium
	var lamp_scene: PackedScene = load("res://scenes/props/lamp_post.tscn")
	var lamps := [400.0, 1700.0, 2800.0, 3500.0, 4300.0]
	for i in lamps.size():
		var l: Node2D = lamp_scene.instantiate()
		l.name = "StreetLamp%d" % (i + 1)
		l.set("style", "street")
		l.set("post_height", 330.0)
		l.set("arm_length", 58.0)
		l.set("light_color", SODIUM)
		l.set("light_radius", 700.0)
		l.set("cone_width", 380.0)
		l.position = Vector2(lamps[i], 0)
		if i == 1:
			l.set("flickering", true)
		own(l, world)

	# Sol : trottoir / rue
	own(_terrain("Street", PackedVector2Array([Vector2(-1500, 0), Vector2(LEVEL_W + 600, 0)]), false, SIL), world)
	# A. Mur de jardin trop haut (230) : il faut la poubelle pour l'escalader
	own(_terrain("GardenWall", PackedVector2Array([Vector2(900, 10), Vector2(900, -230), Vector2(1320, -230), Vector2(1320, 10)]), true, tone(0.06), Terrain.Pattern.BRICK), world)
	# B. Jardins : herbe, petite clôture (60) à sauter, cabane
	own(_terrain("Garden", PackedVector2Array([Vector2(1320, -2), Vector2(2300, -2)]), false, SIL, 0, true), world)
	own(_terrain("LowFence", PackedVector2Array([Vector2(1900, 2), Vector2(1900, -58), Vector2(1914, -58), Vector2(1914, 2)]), true, tone(0.05)), world)
	var shed := Decor.new()
	shed.name = "Shed"
	shed.kind = Decor.Kind.SIGN
	shed.position = Vector2(1600, 0)
	shed.color = SIL
	shed.z_index = -3
	own(shed, world)
	# Limites
	for b in [[-200.0, "WallLeft"], [4700.0, "WallRight"]]:
		var body := StaticBody2D.new()
		body.name = b[1]
		body.position = Vector2(b[0], -400)
		own(body, world)
		var cs := CollisionShape2D.new()
		cs.name = "Shape"
		var rs := RectangleShape2D.new()
		rs.size = Vector2(40, 1200)
		cs.shape = rs
		own(cs, body)

	# La poubelle à roulettes (à pousser contre le mur)
	var bin: Node2D = load("res://scenes/props/push_box.tscn").instantiate()
	bin.name = "Bin"
	bin.set("look", "bin")
	bin.set("size", Vector2(52, 74))
	bin.set("plank_color", tone(0.08))
	bin.set("rim_color", REFLECT.lightened(0.15))
	bin.position = Vector2(640, 0)
	own(bin, world)

	# C. Voiture garée (cachette dessous)
	var car := ParkedCar.new()
	car.name = "Car"
	car.position = Vector2(3050, 0)
	car.color = SIL.lightened(0.03)
	car.rim_color = REFLECT
	own(car, world)

	# Flaques (reflets des lampadaires)
	for pd in [[Vector2(420, 1), 260.0], [Vector2(2750, 1), 300.0], [Vector2(3480, 1), 240.0], [Vector2(4250, 1), 280.0]]:
		var puddle := ColorRect.new()
		puddle.name = "Puddle%d" % int(pd[0].x)
		puddle.size = Vector2(pd[1], 26)
		puddle.position = pd[0] - Vector2(pd[1] * 0.5, 0)
		puddle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = load("res://shaders/puddle.gdshader")
		pm.set_shader_parameter("water_tint", NIGHT.darkened(0.3))
		puddle.material = pm
		puddle.z_index = 9
		own(puddle, world)

	# La fille
	var girl: Node2D = load("res://scenes/characters/girl.tscn").instantiate()
	girl.name = "Girl"
	girl.position = Vector2(150, 0)
	own(girl, world)
	girl.get_node("Rig").set("night_dim", 0.5)

	# Le Rabatteur et sa ronde
	var rab: Node2D = load("res://scenes/characters/rabatteur.tscn").instantiate()
	rab.name = "Rabatteur"
	rab.position = Vector2(3600, 0)
	rab.set("patrol_a", Vector2(2900, 0))
	rab.set("patrol_b", Vector2(3650, 0))
	own(rab, world)
	rab.set("target_path", rab.get_path_to(girl))

	# Brume basse
	_fog(world, "GroundMist", 1.0, -160, 420, 0.22, 0.3, 0.12, 8, 0.35)

	var cam := FollowCamera.new()
	cam.name = "Camera"
	cam.base_zoom = 1.25
	cam.position = Vector2(150, -185)
	cam.limit_left = -600
	cam.limit_right = int(LEVEL_W)
	cam.limit_bottom = 330
	cam.limit_top = -1400
	own(cam, world)
	cam.target_path = cam.get_path_to(girl)

	var rain := AmbientParticles.new()
	rain.name = "Rain"
	rain.weather = AmbientParticles.Weather.RAIN
	rain.intensity = 0.8
	own(rain, world)
