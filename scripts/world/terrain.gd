## Sol / mur / plateforme solide, dessiné en silhouette.
##
## Concept Godot : un StaticBody2D est un corps physique qui ne bouge pas.
## Il lui faut une forme de collision (CollisionPolygon2D) : on la génère ici
## à partir du même polygone que le dessin, comme ça visuel et physique
## restent toujours alignés.
##
## @tool = le script tourne aussi dans l'éditeur : tu vois le résultat
## en direct quand tu modifies les points dans l'inspecteur.
@tool
class_name Terrain
extends StaticBody2D

enum Pattern { NONE, STONE, BRICK }

## Mode "sol" (closed = false) : `points` décrit la ligne du dessus, de gauche
## à droite ; le remplissage descend de `depth` pixels.
## Mode "bloc" (closed = true) : `points` est le contour complet.
@export var points: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(512, 0)]):
	set(v):
		points = v
		_rebuild()
@export var closed := false:
	set(v):
		closed = v
		_rebuild()
@export var depth := 800.0:
	set(v):
		depth = v
		_rebuild()
@export var fill_color := Color("#0B0D12"):
	set(v):
		fill_color = v
		queue_redraw()
## Liseré clair sur les arêtes du haut : aide à lire la silhouette.
@export var rim_color := Color(0.16, 0.18, 0.24, 1.0):
	set(v):
		rim_color = v
		queue_redraw()
@export var rim_width := 2.0
@export var pattern := Pattern.NONE:
	set(v):
		pattern = v
		queue_redraw()
@export var pattern_color := Color(0.09, 0.1, 0.14, 1.0)
@export_group("Herbe")
@export var grass := true:
	set(v):
		grass = v
		_rebuild()
@export var grass_density := 0.45
@export var grass_height := Vector2(5, 15)
@export var grass_seed := 1

var _grass_node: Node2D
var _collision: CollisionPolygon2D


func _ready() -> void:
	# Le sol reçoit la lumière ET les ombres (masque 1 + 2), cf. lampadaires.
	light_mask = 3
	_rebuild()


func get_outline() -> PackedVector2Array:
	if closed:
		return points
	if points.size() < 2:
		return PackedVector2Array()
	var poly := points.duplicate()
	var bottom := 0.0
	for p in points:
		bottom = maxf(bottom, p.y)
	poly.append(Vector2(points[points.size() - 1].x, bottom + depth))
	poly.append(Vector2(points[0].x, bottom + depth))
	return poly


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var outline := get_outline()
	if _collision == null:
		_collision = get_node_or_null("AutoCollision")
	if _collision == null:
		_collision = CollisionPolygon2D.new()
		_collision.name = "AutoCollision"
		add_child(_collision)
	_collision.polygon = outline

	if _grass_node == null:
		_grass_node = get_node_or_null("AutoGrass")
	if _grass_node == null:
		_grass_node = Node2D.new()
		_grass_node.name = "AutoGrass"
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/wind_sway.gdshader")
		_grass_node.material = mat
		_grass_node.light_mask = 3
		_grass_node.draw.connect(_draw_grass)
		add_child(_grass_node)
	_grass_node.visible = grass
	_grass_node.queue_redraw()
	queue_redraw()


## Arêtes "du haut" (à peu près horizontales et orientées vers le ciel).
func _top_edges() -> Array:
	var edges := []
	var outline := points
	if not closed:
		for i in outline.size() - 1:
			edges.append([outline[i], outline[i + 1]])
		return edges
	var n := outline.size()
	# Orientation du polygone (aire signée) pour savoir où est "l'extérieur".
	var area := 0.0
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var d := (b - a).normalized()
		var normal := Vector2(d.y, -d.x) if area > 0.0 else Vector2(-d.y, d.x)
		if normal.y < -0.6:
			edges.append([a, b])
	return edges


func _draw() -> void:
	var outline := get_outline()
	if outline.size() < 3:
		return
	draw_colored_polygon(outline, fill_color)
	if pattern != Pattern.NONE and closed:
		_draw_pattern(outline)
	for e in _top_edges():
		draw_line(e[0], e[1], rim_color, rim_width, true)


func _draw_pattern(outline: PackedVector2Array) -> void:
	var r := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		r = r.expand(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var row_h := 22.0 if pattern == Pattern.STONE else 12.0
	var y := r.position.y + row_h
	var row := 0
	while y < r.end.y - 2.0:
		draw_line(Vector2(r.position.x + 3, y), Vector2(r.end.x - 3, y), pattern_color, 1.5)
		var x := r.position.x + (row % 2) * row_h * 0.9
		while x < r.end.x - 6.0:
			x += rng.randf_range(row_h * 1.2, row_h * 2.4)
			if x < r.end.x - 6.0:
				draw_line(Vector2(x, y - row_h + 2), Vector2(x, y - 1), pattern_color, 1.5)
		y += row_h
		row += 1


## Brins d'herbe : triangles fins. UV.y = 0 à la pointe (bouge au vent), 1 à la base.
func _draw_grass() -> void:
	if not grass:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = grass_seed
	for e in _top_edges():
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var length := a.distance_to(b)
		var count := int(length * grass_density)
		for i in count:
			var t := rng.randf()
			var base := a.lerp(b, t) + Vector2(0, 1.5)
			var h := rng.randf_range(grass_height.x, grass_height.y)
			# Touffes : parfois plus hautes.
			if rng.randf() < 0.08:
				h *= 1.8
			var w := rng.randf_range(1.2, 2.6)
			var lean := rng.randf_range(-0.5, 0.5) * h
			var tip := base + Vector2(lean, -h)
			var pts := PackedVector2Array([base + Vector2(-w, 0), tip, base + Vector2(w, 0)])
			var uvs := PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(0, 1)])
			var col := fill_color
			_grass_node.draw_polygon(pts, PackedColorArray([col, col, col]), uvs)
		# Feuilles mortes tombées au sol (petites amandes, à plat)
		var leaves := int(length * 0.05)
		for i in leaves:
			var lp := a.lerp(b, rng.randf()) + Vector2(0, rng.randf_range(-1.0, 1.5))
			var rot := rng.randf_range(-0.5, 0.5)
			var lw := rng.randf_range(2.5, 5.0)
			var pts := PackedVector2Array()
			for k in 6:
				var t := TAU * float(k) / 6.0
				pts.append(lp + Vector2(cos(t) * lw, sin(t) * lw * 0.35).rotated(rot))
			var uv1 := PackedVector2Array()
			for k in 6:
				uv1.append(Vector2(0, 1))
			var lc := fill_color.lerp(rim_color, 0.5)
			var cols := PackedColorArray()
			for k in 6:
				cols.append(lc)
			_grass_node.draw_polygon(pts, cols, uv1)
