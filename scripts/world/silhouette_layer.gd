## Couche de décor procédurale (arbres, collines, immeubles, haies...).
##
## Tout est dessiné en code dans _draw() avec une seule couleur : c'est une
## silhouette. Godot met le dessin en cache, donc ce n'est calculé qu'une fois
## (pas à chaque image) tant qu'on n'appelle pas queue_redraw().
##
## On met plusieurs de ces couches dans des Parallax2D, avec des couleurs de
## plus en plus claires vers le fond (cf. Palette.depth_tone).
@tool
class_name SilhouetteLayer
extends Node2D

enum Kind { HILLS, TREES, CITY, BUSHES, HEDGE, FG_GRASS, FG_BRANCHES, PINES }

@export var kind := Kind.TREES:
	set(v):
		kind = v
		queue_redraw()
@export var color := Color("#0B0D12"):
	set(v):
		color = v
		queue_redraw()
## Étendue horizontale (coordonnées locales).
@export var x_range := Vector2(-1200, 3000):
	set(v):
		x_range = v
		queue_redraw()
@export var base_y := 0.0:
	set(v):
		base_y = v
		queue_redraw()
@export var height := Vector2(200, 380):
	set(v):
		height = v
		queue_redraw()
## Espacement moyen entre éléments (arbres, immeubles...).
@export var spacing := 160.0:
	set(v):
		spacing = v
		queue_redraw()
@export var fill_below := 1200.0
@export var seed := 1:
	set(v):
		seed = v
		queue_redraw()
## Fenêtres allumées (CITY) : couleur et proportion.
@export var window_color := Color(0.91, 0.72, 0.42, 0.0)
@export var window_ratio := 0.06
## Reçoit-elle les lumières 2D du premier plan ? (non pour les fonds lointains)
@export var receives_light := false:
	set(v):
		receives_light = v
		_apply_light_mode()
@export var sway := false:
	set(v):
		sway = v
		_apply_light_mode()

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_apply_light_mode()


func _apply_light_mode() -> void:
	if sway:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/wind_sway.gdshader")
		mat.set_shader_parameter("strength", 2.5)
		mat.set_shader_parameter("speed", 0.9)
		material = mat
	elif receives_light:
		material = null
	else:
		material = FxTextures.unshaded_material()
	light_mask = 3 if receives_light else 0
	queue_redraw()


func _draw() -> void:
	_rng.seed = seed
	match kind:
		Kind.HILLS: _draw_hills()
		Kind.TREES: _draw_trees(false)
		Kind.PINES: _draw_trees(true)
		Kind.CITY: _draw_city()
		Kind.BUSHES: _draw_bushes(false)
		Kind.HEDGE: _draw_bushes(true)
		Kind.FG_GRASS: _draw_fg_grass()
		Kind.FG_BRANCHES: _draw_fg_branches()


# --- Collines ----------------------------------------------------------------
func _draw_hills() -> void:
	var pts := PackedVector2Array()
	var x := x_range.x
	var phase := _rng.randf() * 100.0
	while x <= x_range.y:
		var t := x * 0.0016 + phase
		var h := (sin(t) * 0.5 + 0.5) * 0.6 + (sin(t * 2.7 + 1.3) * 0.5 + 0.5) * 0.3 + _rng.randf() * 0.03
		pts.append(Vector2(x, base_y - lerpf(height.x, height.y, h)))
		x += 24.0
	pts.append(Vector2(x_range.y, base_y + fill_below))
	pts.append(Vector2(x_range.x, base_y + fill_below))
	draw_colored_polygon(pts, color)


# --- Arbres (feuillus d'automne clairsemés, ou conifères) -----------------------
func _draw_trees(pines: bool) -> void:
	draw_rect(Rect2(x_range.x, base_y - 2, x_range.y - x_range.x, fill_below), color)
	var x := x_range.x + _rng.randf() * spacing
	while x < x_range.y:
		var h := _rng.randf_range(height.x, height.y)
		if pines:
			_pine(Vector2(x, base_y), h)
		else:
			_tree(Vector2(x, base_y), h)
		x += spacing * _rng.randf_range(0.55, 1.45)


func _tree(base: Vector2, h: float) -> void:
	var trunk_w := minf(h * 0.04, 26.0)
	var trunk_h := h * _rng.randf_range(0.32, 0.48)
	var lean := _rng.randf_range(-0.1, 0.1)
	# Tronc : membre courbe effilé, avec racines évasées.
	var top := _limb(base + Vector2(0, 4), -PI * 0.5 + lean, trunk_h, trunk_w * 1.25, trunk_w * 0.7, _rng.randf_range(-0.15, 0.15))
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-trunk_w * 2.6, 3), base + Vector2(-trunk_w * 0.9, -trunk_h * 0.15),
		base + Vector2(trunk_w * 0.9, -trunk_h * 0.15), base + Vector2(trunk_w * 2.8, 3)]), color)
	var n_main := _rng.randi_range(3, 5)
	for i in n_main:
		var t := float(i) / maxf(n_main - 1, 1)
		var ang := -PI * 0.5 + lerpf(-0.9, 0.9, t) + _rng.randf_range(-0.2, 0.2) + lean
		_branch(top, ang, h * _rng.randf_range(0.24, 0.36), trunk_w * 0.62, 5)
	# Quelques branches basses qui partent du tronc
	for i in _rng.randi_range(0, 2):
		var y := _rng.randf_range(0.55, 0.85)
		var p := base.lerp(top, y)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		_branch(p, -PI * 0.5 + side * _rng.randf_range(0.9, 1.3), h * 0.18, trunk_w * 0.35, 3)


## Membre courbe effilé (tronc, branche) : courbe de Bézier quadratique.
## Renvoie le point d'arrivée.
func _limb(from: Vector2, ang: float, length: float, w0: float, w1: float, bend: float) -> Vector2:
	var to := from + Vector2.from_angle(ang) * length
	var ctrl := from.lerp(to, 0.5) + Vector2.from_angle(ang + PI * 0.5) * length * bend
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var steps := 7
	for i in steps + 1:
		var t := float(i) / steps
		var p := from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t)
		var d := (ctrl - from).lerp(to - ctrl, t).normalized()
		var n := Vector2(-d.y, d.x)
		var w := lerpf(w0, w1, pow(t, 0.8))
		left.append(p + n * w)
		right.append(p - n * w)
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left, color)
	return to


func _branch(from: Vector2, ang: float, length: float, w: float, depth: int) -> void:
	var w2 := maxf(w * 0.6, 0.6)
	var bend := _rng.randf_range(-0.22, 0.22)
	var to := _limb(from, ang, length, w, w2, bend)
	if depth <= 0 or length < 7.0:
		# Bout de branche : bouquet de feuilles d'automne (petites amandes)
		if _rng.randf() < 0.8:
			var cnt := _rng.randi_range(3, 7)
			for k in cnt:
				var off := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 0.6)) * (length * 1.3 + 4.0)
				var sz := _rng.randf_range(2.5, 6.0) * (length / 14.0 + 0.6)
				_leaf_blob(to + off, sz)
		return
	var count := 2 if _rng.randf() < 0.65 else 3
	for i in count:
		var spread := _rng.randf_range(0.25, 0.65) * (1.0 if i % 2 == 0 else -1.0)
		var new_ang := lerp_angle(ang + spread, -PI * 0.5, 0.1)
		_branch(to, new_ang, length * _rng.randf_range(0.62, 0.8), w2, depth - 1)
	# Petites brindilles
	if _rng.randf() < 0.5:
		var tw := from.lerp(to, _rng.randf_range(0.3, 0.7))
		_limb(tw, ang + _rng.randf_range(-1.0, 1.0), length * 0.35, w2 * 0.5, 0.5, 0.1)


func _leaf_blob(c: Vector2, sz: float) -> void:
	# Grappe de feuilles : plusieurs ellipses orientées au hasard
	for i in 3:
		var a := _rng.randf() * TAU
		var p := c + Vector2.from_angle(a) * sz * 0.6
		var pts := PackedVector2Array()
		var rot := _rng.randf() * TAU
		for k in 8:
			var t := TAU * float(k) / 8.0
			pts.append(p + Vector2(cos(t) * sz, sin(t) * sz * 0.55).rotated(rot))
		draw_colored_polygon(pts, color)


func _pine(base: Vector2, h: float) -> void:
	var w := h * 0.2
	draw_rect(Rect2(base.x - w * 0.06, base.y - h * 0.2, w * 0.12, h * 0.2 + 4), color)
	var levels := 7
	for i in levels:
		var t := float(i) / levels
		var y := base.y - h * (0.12 + t * 0.88)
		var lw := w * (1.0 - t * 0.85) * _rng.randf_range(0.85, 1.15)
		draw_colored_polygon(PackedVector2Array([
			Vector2(base.x - lw, y + h * 0.1), Vector2(base.x, y - h * 0.08), Vector2(base.x + lw, y + h * 0.1)]), color)


# --- Ville / pavillons lointains -------------------------------------------------
func _draw_city() -> void:
	draw_rect(Rect2(x_range.x, base_y - 2, x_range.y - x_range.x, fill_below), color)
	var x := x_range.x
	while x < x_range.y:
		var bw := _rng.randf_range(spacing * 0.5, spacing * 1.4)
		var bh := _rng.randf_range(height.x, height.y)
		var r := Rect2(x, base_y - bh, bw, bh + 2)
		draw_rect(r, color)
		var roof := _rng.randf()
		if roof < 0.4:
			# Toit à deux pentes (pavillon)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 4, base_y - bh), Vector2(x + bw * 0.5, base_y - bh - bw * 0.35), Vector2(x + bw + 4, base_y - bh)]), color)
		elif roof < 0.55:
			# Cheminée / antenne
			draw_rect(Rect2(x + bw * 0.7, base_y - bh - 18, 7, 18), color)
			draw_line(Vector2(x + bw * 0.3, base_y - bh), Vector2(x + bw * 0.3, base_y - bh - 30), color, 1.5)
		if window_color.a > 0.0:
			var wy := base_y - bh + 14.0
			while wy < base_y - 10.0:
				var wx := x + 8.0
				while wx < x + bw - 10.0:
					if _rng.randf() < window_ratio:
						draw_rect(Rect2(wx, wy, 5, 7), window_color)
					wx += 14.0
				wy += 18.0
		x += bw + _rng.randf_range(0.0, spacing * 0.4)


# --- Buissons / haie -------------------------------------------------------------
func _draw_bushes(hedge: bool) -> void:
	# Masse continue en bas, puis des "boules" de feuillage qui se chevauchent
	# en hauteur variable : contour organique (pas de formes géométriques).
	var base_h := height.x * (0.75 if hedge else 0.45)
	draw_rect(Rect2(x_range.x, base_y - base_h, x_range.y - x_range.x, base_h + fill_below), color)
	var x := x_range.x
	var blob := (height.x + height.y) * 0.16
	var phase := _rng.randf() * 10.0
	while x < x_range.y:
		# Hauteur qui ondule lentement + bruit : groupes de buissons.
		var wave := sin(x * 0.006 + phase) * 0.5 + 0.5
		var gap := (not hedge) and sin(x * 0.0037 + phase * 2.0) < -0.55
		if not gap:
			var h := lerpf(height.x, height.y, wave * 0.7 + _rng.randf() * 0.3)
			var r := _rng.randf_range(blob * 0.55, blob * 1.15)
			var cy := base_y - h + r
			draw_circle(Vector2(x, cy), r, color)
			# Remplissage sous la boule jusqu'à la masse de base
			draw_rect(Rect2(x - r * 0.8, cy, r * 1.6, maxf(0.0, (base_y - base_h) - cy) + 4.0), color)
			# Petites feuilles qui dépassent du contour
			for k in 5:
				var a := _rng.randf_range(PI * 1.05, TAU - 0.1)
				draw_circle(Vector2(x, cy) + Vector2.from_angle(a) * r * _rng.randf_range(0.85, 1.05), _rng.randf_range(1.5, r * 0.22), color)
		x += blob * _rng.randf_range(0.35, 0.8)


# --- Premier plan flou : herbes hautes et branches ------------------------------------
func _draw_fg_grass() -> void:
	if fill_below > 0.0:
		draw_rect(Rect2(x_range.x, base_y, x_range.y - x_range.x, fill_below), color)
	var x := x_range.x
	while x < x_range.y:
		# Touffe
		if _rng.randf() < 0.35:
			var n := _rng.randi_range(5, 12)
			for i in n:
				var h := _rng.randf_range(height.x, height.y)
				var bx := x + _rng.randf_range(-20, 20)
				var tip := Vector2(bx + _rng.randf_range(-0.4, 0.4) * h, base_y - h)
				var w := _rng.randf_range(3, 7)
				draw_polygon(PackedVector2Array([Vector2(bx - w, base_y + 2), tip, Vector2(bx + w, base_y + 2)]),
					PackedColorArray([color, color, color]),
					PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(0, 1)]))
		x += spacing * _rng.randf_range(0.3, 1.2)


func _draw_fg_branches() -> void:
	# Branches qui pendent du haut du cadre (posées à base_y, vers le bas).
	var x := x_range.x
	while x < x_range.y:
		if _rng.randf() < 0.4:
			var blen := _rng.randf_range(height.x, height.y)
			_hanging(Vector2(x, base_y), PI * 0.5 + _rng.randf_range(-0.5, 0.5), blen, 9.0, 4)
		x += spacing * _rng.randf_range(0.5, 1.5)


func _hanging(from: Vector2, ang: float, length: float, w: float, depth: int) -> void:
	var to := from + Vector2.from_angle(ang) * length
	var n := Vector2.from_angle(ang + PI * 0.5)
	draw_colored_polygon(PackedVector2Array([from + n * w, to + n * w * 0.6, to - n * w * 0.6, from - n * w]), color)
	# Feuillage le long de la branche (pas seulement au bout)
	for k in 3:
		var t := _rng.randf()
		draw_circle(from.lerp(to, t) + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(0, 12)), _rng.randf_range(6, 16) * (0.5 + depth * 0.15), color)
	if depth <= 0:
		for k in 5:
			draw_circle(to + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-6, 16)), _rng.randf_range(6, 13), color)
		return
	for i in 2:
		_hanging(to, ang + _rng.randf_range(-0.6, 0.6), length * 0.6, w * 0.6, depth - 1)
