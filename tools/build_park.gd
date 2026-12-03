# Outil : construit la scène du parc (prototype) et l'enregistre en .tscn.
#   godot --headless --path . res://tools/build_park.tscn
#
# Pourquoi un script ? Le décor a beaucoup de couches ; les poser en code
# garantit des couleurs strictement tirées de la palette. Le .tscn produit est
# une scène normale : tu peux ensuite l'ouvrir et tout retoucher dans l'éditeur.
# (Attention : relancer ce script écrase la scène.)
extends Node

const SIL := Color("#0B0D12")
const MIST := Color("#8A93A8")
const SKY := Color("#3B4A6B")
const LAMP := Color("#E8B86A")
const LEVEL_W := 5400.0

var scene_root: Node2D


func tone(d: float) -> Color:
	return Palette.depth_tone(SIL, MIST, d)


func own(n: Node, parent: Node) -> Node:
	parent.add_child(n)
	n.owner = scene_root
	return n


## Deux scènes sortent de ce builder, avec le même décor :
## - park_prototype.tscn : bac à sable de déplacement
## - prologue.tscn       : le vrai prologue (balle, enlèvement, collier)
var prologue_mode := false


func _ready() -> void:
	for mode in [false, true]:
		prologue_mode = mode
		_build_scene()
	get_tree().quit()


func _build_scene() -> void:
	scene_root = Node2D.new()
	scene_root.name = "Prologue" if prologue_mode else "ParkPrototype"
	scene_root.set_script(load("res://scripts/levels/prologue.gd" if prologue_mode else "res://scripts/world/park_level.gd"))

	_build_sky()
	_build_parallax()
	_build_world()
	_build_foreground()

	var post := CanvasLayer.new()
	post.name = "PostFX"
	post.set_script(load("res://scripts/fx/post_fx.gd"))
	own(post, scene_root)

	var path := "res://scenes/levels/prologue.tscn" if prologue_mode else "res://scenes/levels/park_prototype.tscn"
	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err != OK:
		push_error("pack failed")
	err = ResourceSaver.save(packed, path)
	print("Saved ", path, ": ", error_string(err))
	_strip_null_params(path)


## Le moteur sans rendu (headless) écrit "= null" pour les paramètres de shader
## non définis : on retire ces lignes pour garder les valeurs par défaut.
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


func _build_sky() -> void:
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
	m.set_shader_parameter("top_color", SKY.darkened(0.45))
	m.set_shader_parameter("horizon_color", SKY.lerp(MIST, 0.75))
	m.set_shader_parameter("glow_color", LAMP)
	m.set_shader_parameter("glow_strength", 0.32)
	m.set_shader_parameter("horizon", 0.7)
	m.set_shader_parameter("moon_color", MIST.lightened(0.35))
	m.set_shader_parameter("moon_pos", Vector2(0.78, 0.16))
	m.set_shader_parameter("cloud_color", SKY.darkened(0.2))
	m.set_shader_parameter("cloud_amount", 0.4)
	rect.material = m
	own(rect, layer)


func _parallax(pname: String, s: float) -> Parallax2D:
	var p := Parallax2D.new()
	p.name = pname
	p.scroll_scale = Vector2(s, lerpf(s, 1.0, 0.5))
	# Ordre de dessin : plus c'est loin, plus le z est bas (le monde est autour de 0).
	p.z_index = int(-60.0 + s * 30.0) if s < 1.0 else 20
	own(p, scene_root)
	return p


func _layer(parent: Node, lname: String, kind: int, color: Color, s: float, base_y: float, h: Vector2, spacing: float, seed: int) -> SilhouetteLayer:
	var l := SilhouetteLayer.new()
	l.name = lname
	l.kind = kind
	l.color = color
	l.x_range = Vector2(-1500, LEVEL_W * s + 1500)
	l.base_y = base_y
	l.height = h
	l.spacing = spacing
	l.seed = seed
	own(l, parent)
	return l


func _fog(parent: Node, fname: String, s: float, top: float, bottom: float, density: float, center: float, width: float, col: Color, z := 0, bottom_dense := 0.9) -> ColorRect:
	var r := ColorRect.new()
	r.name = fname
	r.position = Vector2(-1500, top)
	r.size = Vector2(LEVEL_W * s + 3000, bottom - top)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fog.gdshader")
	m.set_shader_parameter("fog_color", col)
	m.set_shader_parameter("density", density)
	m.set_shader_parameter("band_center", center)
	m.set_shader_parameter("band_width", width)
	m.set_shader_parameter("bottom_dense", bottom_dense)
	m.set_shader_parameter("drift", Vector2(10.0 + s * 12.0, 1.0))
	m.set_shader_parameter("noise_scale", 0.0016 + s * 0.0012)
	r.material = m
	r.z_index = z
	r.light_mask = 0
	own(r, parent)
	return r


func _build_parallax() -> void:
	# Couche 1 : pavillons et immeubles lointains, quelques fenêtres allumées.
	var p1 := _parallax("P1_City", 0.06)
	var city := _layer(p1, "City", SilhouetteLayer.Kind.CITY, tone(0.8), 0.06, -40, Vector2(50, 170), 70, 11)
	city.window_color = Color(LAMP, 0.4)
	city.window_ratio = 0.05
	_fog(p1, "Fog1", 0.06, -420, 300, 0.55, 0.62, 0.22, MIST)

	# Couche 2 : lisière d'arbres très loin.
	var p2 := _parallax("P2_Treeline", 0.14)
	_layer(p2, "Trees", SilhouetteLayer.Kind.TREES, tone(0.66), 0.14, -10, Vector2(150, 250), 70, 21)
	_fog(p2, "Fog2", 0.14, -400, 300, 0.5, 0.68, 0.2, MIST)

	# Couche 3 : arbres moyens.
	var p3 := _parallax("P3_Trees", 0.3)
	_layer(p3, "Trees", SilhouetteLayer.Kind.TREES, tone(0.48), 0.3, 10, Vector2(220, 380), 230, 31)
	_layer(p3, "Bushes", SilhouetteLayer.Kind.BUSHES, tone(0.48), 0.3, 14, Vector2(40, 90), 90, 32)
	_fog(p3, "Fog3", 0.3, -500, 300, 0.42, 0.72, 0.2, MIST)

	# Rayons de lune qui percent entre les arbres (volumétriques, additifs).
	var rays := _parallax("P35_MoonRays", 0.42)
	var rr := RandomNumberGenerator.new()
	rr.seed = 7
	var rx := -600.0
	while rx < LEVEL_W * 0.42 + 1200.0:
		var ray := ColorRect.new()
		ray.name = "Ray%d" % int(rx)
		var w := rr.randf_range(160, 340)
		ray.size = Vector2(w, 1100)
		ray.position = Vector2(rx, -900)
		ray.rotation = deg_to_rad(rr.randf_range(-24, -16))
		ray.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/light_cone.gdshader")
		m.set_shader_parameter("color", MIST.lightened(0.3))
		m.set_shader_parameter("intensity", rr.randf_range(0.07, 0.13))
		m.set_shader_parameter("top_width", 0.75)
		m.set_shader_parameter("edge_softness", 0.9)
		m.set_shader_parameter("flicker", 0.0)
		ray.material = m
		own(ray, rays)
		rx += rr.randf_range(380, 900)

	# Couche 4 : grands arbres proches.
	var p4 := _parallax("P4_BigTrees", 0.55)
	_layer(p4, "Trees", SilhouetteLayer.Kind.TREES, tone(0.3), 0.55, 30, Vector2(420, 600), 560, 41)
	_layer(p4, "Bushes", SilhouetteLayer.Kind.BUSHES, tone(0.3), 0.55, 34, Vector2(50, 120), 120, 42)
	_fog(p4, "Fog4", 0.55, -300, 300, 0.32, 0.8, 0.14, MIST)

	# Couche 5 : buissons juste derrière l'action.
	var p5 := _parallax("P5_Bushes", 0.8)
	_layer(p5, "Bushes", SilhouetteLayer.Kind.BUSHES, tone(0.17), 0.8, 40, Vector2(60, 150), 100, 51)
	_fog(p5, "Fog5", 0.8, -200, 260, 0.22, 0.85, 0.12, MIST)


func _terrain(tname: String, pts: PackedVector2Array, closed: bool, col: Color, pattern := 0, grass := true) -> Terrain:
	var t := Terrain.new()
	t.name = tname
	t.closed = closed
	t.points = pts
	t.fill_color = col
	t.pattern = pattern
	t.grass = grass
	t.collision_layer = 1
	return t


func _build_world() -> void:
	var world := Node2D.new()
	world.name = "World"
	own(world, scene_root)

	# Haie juste derrière le chemin : elle reçoit la lumière ET les ombres
	# (c'est là qu'on voit l'ombre de la fille passer devant un lampadaire).
	var hedge_col := tone(0.14)
	for seg in [[Vector2(-1500, 2290), 0.0, 61], [Vector2(2300, 3300), -205.0, 62], [Vector2(3650, LEVEL_W + 600), 0.0, 63]]:
		var h := SilhouetteLayer.new()
		h.name = "Hedge%d" % seg[2]
		h.kind = SilhouetteLayer.Kind.HEDGE
		h.color = hedge_col
		h.x_range = seg[0]
		h.base_y = seg[1]
		h.height = Vector2(110, 170)
		h.spacing = 60
		h.seed = seg[2]
		h.receives_light = true
		h.z_index = -6
		own(h, world)

	# Décor (avant les lampes et la fille)
	var dec := [
		[Decor.Kind.BIG_TREE, Vector2(-60, 0), 1300.0, 5],
		[Decor.Kind.BENCH, Vector2(880, 0), 0.0, 1],
		[Decor.Kind.BIN, Vector2(1110, 0), 0.0, 1],
		[Decor.Kind.BIG_TREE, Vector2(3080, -205), 1200.0, 9],
		[Decor.Kind.SIGN, Vector2(3950, 0), 0.0, 1],
		[Decor.Kind.SWING, Vector2(4560, 0), 0.0, 1],
	]
	for d in dec:
		var o := Decor.new()
		o.name = "%s_%d" % [Decor.Kind.keys()[d[0]].to_pascal_case(), int(d[1].x)]
		o.kind = d[0]
		o.position = d[1]
		if d[2] > 0.0:
			o.tree_height = d[2]
		o.seed = d[3]
		o.z_index = -3
		own(o, world)
	var gate := Decor.new()
	gate.name = "ParkGate"
	gate.kind = Decor.Kind.GATE
	gate.position = Vector2(4900, 0)
	gate.length = 260.0
	gate.z_index = -3
	own(gate, world)

	# Lampadaires
	var lamp_scene: PackedScene = load("res://scenes/props/lamp_post.tscn")
	var lamps := [Vector2(700, 0), Vector2(2120, 0), Vector2(2900, -205), Vector2(4300, 0)]
	for i in lamps.size():
		var l: Node2D = lamp_scene.instantiate()
		l.name = "LampPost%d" % (i + 1)
		l.position = lamps[i]
		if i == 2:
			l.set("flickering", true)
		own(l, world)

	# Sol et murs
	var ground := _terrain("Ground", PackedVector2Array([
		Vector2(-1500, -20), Vector2(-300, -8), Vector2(150, 3), Vector2(480, -5), Vector2(800, 0),
		Vector2(1250, 0), Vector2(2300, 0), Vector2(3800, 0), Vector2(4300, -4), Vector2(4700, 2), Vector2(LEVEL_W + 600, -6)]), false, tone(0.035))
	own(ground, world)
	var low_wall := _terrain("LowWall", PackedVector2Array([
		Vector2(1250, 10), Vector2(1250, -118), Vector2(1510, -118), Vector2(1510, 10)]), true, tone(0.05), Terrain.Pattern.STONE, false)
	own(low_wall, world)
	var plateau := _terrain("Terrace", PackedVector2Array([
		Vector2(2300, 10), Vector2(2300, -205), Vector2(3280, -205), Vector2(3340, -198),
		Vector2(3720, -8), Vector2(3790, 10)]), true, tone(0.05), Terrain.Pattern.STONE, true)
	own(plateau, world)

	# Flaques qui reflètent les lampadaires (shader de reflet d'écran)
	for pd in [[Vector2(700, 1), 260.0], [Vector2(2080, 1), 200.0], [Vector2(4300, -3), 280.0]]:
		var puddle := ColorRect.new()
		puddle.name = "Puddle%d" % int(pd[0].x)
		puddle.size = Vector2(pd[1], 26)
		puddle.position = pd[0] - Vector2(pd[1] * 0.5, 0)
		puddle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = load("res://shaders/puddle.gdshader")
		puddle.material = pm
		puddle.z_index = 9
		own(puddle, world)

	# Limites invisibles
	for b in [[-260.0, "WallLeft"], [5060.0, "WallRight"]]:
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

	# Caisse à pousser vers le grand mur
	var box: Node2D = load("res://scenes/props/push_box.tscn").instantiate()
	box.name = "Crate"
	box.position = Vector2(1880, 0)
	own(box, world)

	# Lucioles près des buissons
	for f in [[Vector2(420, -30), "FirefliesA"], [Vector2(3500, -150), "FirefliesB"], [Vector2(4150, -30), "FirefliesC"]]:
		var ff := Fireflies.new()
		ff.name = f[1]
		ff.position = f[0]
		ff.count = 9
		ff.z_index = -2
		own(ff, world)

	# La fille
	var girl: Node2D = load("res://scenes/characters/girl.tscn").instantiate()
	girl.name = "Girl"
	girl.position = Vector2(300, 0)
	own(girl, world)

	# Tango, qui trotte autour d'elle
	var dog: Node2D = load("res://scenes/characters/tango.tscn").instantiate()
	dog.name = "Tango"
	dog.position = Vector2(380, 0)
	own(dog, world)
	dog.follow_target_path = dog.get_path_to(girl)

	if prologue_mode:
		# La balle, au pied de la fille au début
		var ball := Ball.new()
		ball.name = "Ball"
		ball.position = Vector2(345, -6)
		own(ball, world)

	# Brume au ras du sol, devant tout le décor (mais légère).
	# Elle descend aussi devant le sol : les herbes noires du premier plan se
	# détachent alors sur un sol légèrement voilé.
	_fog(world, "GroundMist", 1.0, -160, 420, 0.3, 0.3, 0.12, MIST, 8, 0.35)

	# Caméra
	var cam := FollowCamera.new()
	cam.name = "Camera"
	cam.base_zoom = 1.25   # cadrage plus serré : on voit mieux la fille
	cam.position = Vector2(300, -120)
	cam.limit_left = -700
	cam.limit_right = int(LEVEL_W)
	cam.limit_bottom = 330
	cam.limit_top = -1400
	own(cam, world)
	cam.target_path = cam.get_path_to(girl)

	# Particules d'ambiance (feuilles mortes)
	var amb := AmbientParticles.new()
	amb.name = "AmbientLeaves"
	amb.weather = AmbientParticles.Weather.AUTUMN
	amb.leaf_color = SIL
	own(amb, world)


func _build_foreground() -> void:
	# Premier plan très proche (défile plus vite que l'action) : herbes hautes
	# noires en bas du cadre, branches qui pendent en haut.
	var fg := _parallax("FG_Near", 1.3)
	fg.z_index = 20
	var grass := _layer(fg, "TallGrass", SilhouetteLayer.Kind.FG_GRASS, SIL, 1.3, 230, Vector2(110, 250), 240, 71)
	grass.fill_below = 0.0
	grass.sway = true

