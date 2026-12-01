## Petits éléments de décor du premier plan, dessinés en silhouette :
## banc, poubelle, grille de parc, panneau, balançoire...
## Purement visuels (pas de collision) sauf si on en ajoute une à la main.
@tool
class_name Decor
extends Node2D

enum Kind { BENCH, BIN, FENCE, GATE, SIGN, SWING, BIG_TREE }

@export var kind := Kind.BENCH:
	set(v):
		kind = v
		queue_redraw()
@export var color := Color("#0B0D12"):
	set(v):
		color = v
		queue_redraw()
@export var length := 300.0:
	set(v):
		length = v
		queue_redraw()
@export var tree_height := 520.0:
	set(v):
		tree_height = v
		queue_redraw()
@export var seed := 3:
	set(v):
		seed = v
		queue_redraw()
@export var receives_light := true


func _ready() -> void:
	light_mask = 3 if receives_light else 1


func _draw() -> void:
	match kind:
		Kind.BENCH: _bench()
		Kind.BIN: _bin()
		Kind.FENCE: _fence(false)
		Kind.GATE: _fence(true)
		Kind.SIGN: _sign()
		Kind.SWING: _swing()
		Kind.BIG_TREE: _big_tree()


func _bench() -> void:
	var c := color
	# Pieds en fonte
	for x in [-52.0, 52.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 0), Vector2(x - 3, -26), Vector2(x + 3, -26), Vector2(x + 6, 0)]), c)
		draw_line(Vector2(x - 2, -26), Vector2(x - 6, -52), c, 4.0)
	# Assise (lattes)
	draw_rect(Rect2(-64, -30, 128, 5), c)
	draw_rect(Rect2(-64, -36, 128, 4), c)
	# Dossier
	draw_rect(Rect2(-66, -48, 132, 4), c)
	draw_rect(Rect2(-66, -56, 132, 4), c)


func _bin() -> void:
	var c := color
	draw_rect(Rect2(-3, -70, 6, 70), c)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -68), Vector2(16, -68), Vector2(13, -26), Vector2(-13, -26)]), c)
	draw_rect(Rect2(-18, -72, 36, 5), c)


func _fence(gate: bool) -> void:
	var c := color
	var h := 120.0
	draw_rect(Rect2(0, -h + 8, length, 4), c)
	draw_rect(Rect2(0, -22, length, 4), c)
	var x := 0.0
	while x <= length:
		# Barreaux à pointe de lance
		draw_rect(Rect2(x - 1.5, -h, 3, h), c)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4, -h), Vector2(x, -h - 10), Vector2(x + 4, -h)]), c)
		x += 14.0
	for px in [0.0, length]:
		draw_rect(Rect2(px - 6, -h - 14, 12, h + 14), c)
		draw_circle(Vector2(px, -h - 18), 7, c)
	if gate:
		# Arche au-dessus du portail
		var pts := PackedVector2Array()
		for i in 21:
			var t := float(i) / 20.0
			pts.append(Vector2(length * t, -h - 14 - sin(PI * t) * 40.0))
		draw_polyline(pts, c, 5.0, true)


func _sign() -> void:
	var c := color
	draw_rect(Rect2(-2.5, -110, 5, 110), c)
	draw_rect(Rect2(-30, -112, 60, 34), c)


func _swing() -> void:
	var c := color
	var w := 180.0
	var h := 200.0
	draw_line(Vector2(-w * 0.5 - 30, 0), Vector2(-w * 0.5, -h), c, 6.0)
	draw_line(Vector2(-w * 0.5 + 30, 0), Vector2(-w * 0.5, -h), c, 6.0)
	draw_line(Vector2(w * 0.5 - 30, 0), Vector2(w * 0.5, -h), c, 6.0)
	draw_line(Vector2(w * 0.5 + 30, 0), Vector2(w * 0.5, -h), c, 6.0)
	draw_line(Vector2(-w * 0.5 - 6, -h), Vector2(w * 0.5 + 6, -h), c, 7.0)
	for sx in [-40.0, 40.0]:
		draw_line(Vector2(sx - 14, -h), Vector2(sx - 14, -48), c, 1.5)
		draw_line(Vector2(sx + 14, -h), Vector2(sx + 14, -48), c, 1.5)
		draw_rect(Rect2(sx - 18, -50, 36, 5), c)


func _big_tree() -> void:
	# Gros arbre du premier plan : tronc massif + départ de branches qui sort du cadre.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var c := color
	var h := tree_height
	var w := minf(h * 0.09, 34.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-w * 2.4, 4), Vector2(-w * 1.1, -h * 0.08), Vector2(-w * 0.75, -h * 0.55),
		Vector2(-w * 0.9, -h), Vector2(w * 0.9, -h), Vector2(w * 0.8, -h * 0.5),
		Vector2(w * 1.2, -h * 0.07), Vector2(w * 2.6, 4)]), c)
	for i in 9:
		var y := -h * rng.randf_range(0.3, 0.98)
		var side := -1.0 if i % 2 == 0 else 1.0
		var from := Vector2(side * w * 0.6, y)
		_branch(rng, from, -PI * 0.5 + side * rng.randf_range(0.5, 1.1), h * rng.randf_range(0.3, 0.45), w * 0.45, 4)


func _branch(rng: RandomNumberGenerator, from: Vector2, ang: float, length_b: float, w: float, depth: int) -> void:
	# Branche courbe effilée (Bézier quadratique)
	var to := from + Vector2.from_angle(ang) * length_b
	var ctrl := from.lerp(to, 0.5) + Vector2.from_angle(ang + PI * 0.5) * length_b * rng.randf_range(-0.2, 0.2)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 8:
		var t := float(i) / 7.0
		var p := from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t)
		var d := (ctrl - from).lerp(to - ctrl, t).normalized()
		var n := Vector2(-d.y, d.x)
		var ww := lerpf(w, w * 0.55, t)
		left.append(p + n * ww)
		right.append(p - n * ww)
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left, color)
	if depth <= 0:
		for k in 4:
			var c := to + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 8))
			var pts := PackedVector2Array()
			var sz := rng.randf_range(3, 7)
			var rot := rng.randf() * TAU
			for j in 8:
				var a := TAU * float(j) / 8.0
				pts.append(c + Vector2(cos(a) * sz, sin(a) * sz * 0.55).rotated(rot))
			draw_colored_polygon(pts, color)
		return
	for i in 2:
		_branch(rng, to, ang + rng.randf_range(-0.6, 0.6), length_b * 0.66, w * 0.6, depth - 1)
