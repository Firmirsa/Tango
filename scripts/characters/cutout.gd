## Boîte à outils commune aux personnages découpés (cut-out) :
## formes lissées, membres effilés, matériaux ombrés, os, pistes d'animation.
## (La fille et Tango ont encore leurs propres copies ; les nouveaux
## personnages utilisent celle-ci.)
class_name Cutout
extends RefCounted

static var _white: ImageTexture


static func white_tex() -> ImageTexture:
	if _white == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white


## Lissage de Chaikin : arrondit un polygone grossier.
static func smooth(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var cur := pts
	for it in iterations:
		var out := PackedVector2Array()
		for i in cur.size():
			var a := cur[i]
			var b := cur[(i + 1) % cur.size()]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		cur = out
	return cur


static func ellipse(c: Vector2, r: Vector2, n: int = 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts


## Membre effilé (axe +y, de 0 à length), bouts arrondis.
static func limb(length: float, r0: float, r1: float, bulge := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 7:
		var a := PI + PI * float(i) / 6.0
		pts.append(Vector2(cos(a) * r0, sin(a) * r0 * 0.8))
	for i in 9:
		var t := float(i) / 8.0
		pts.append(Vector2(lerpf(r0, r1, t) + maxf(sin(PI * t) * bulge, 0.0), t * length))
	for i in range(1, 6):
		var a := PI * float(i) / 6.0
		pts.append(Vector2(cos(a) * r1, length + sin(a) * r1 * 0.8))
	for i in range(8, -1, -1):
		var t := float(i) / 8.0
		pts.append(Vector2(-lerpf(r0, r1, t) + minf(sin(PI * t) * bulge, 0.0), t * length))
	return pts


static func material(params: Dictionary, rim_color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/character.gdshader")
	m.set_shader_parameter("rim_color", rim_color)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## Polygon2D avec UV normalisés (pour le shader d'ombrage).
static func poly(parent: Node, pts: PackedVector2Array, col: Color, z: int, mat: Material = null) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append((q - r.position) / r.size.max(Vector2(0.001, 0.001)))
	p.uv = uvs
	if mat:
		p.texture = white_tex()
		p.material = mat
	p.color = col
	p.antialiased = true
	p.z_index = z
	p.light_mask = 1
	parent.add_child(p)
	return p


static func bone(parent: Node, bname: String, pos: Vector2, root: Node, paths: Dictionary, bones: Dictionary) -> Bone2D:
	var b := Bone2D.new()
	b.name = bname
	b.position = pos
	b.set_autocalculate_length_and_angle(false)
	b.set_length(8.0)
	b.rest = b.transform
	parent.add_child(b)
	var parts := []
	var cur: Node = b
	while cur != root:
		parts.push_front(cur.name)
		cur = cur.get_parent()
	paths[bname] = "/".join(parts)
	bones[bname] = b
	return b


## Construit une Animation échantillonnée à partir d'une fonction de pose.
## Clés : nom d'os -> rotation ; "<os>:pos" -> position.
static func bake(paths: Dictionary, length: float, samples: int, loop: bool, fn: Callable, steps: Array = []) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for i in samples + 1:
		var p := float(i) / samples
		var pose: Dictionary = fn.call(p)
		for k in pose:
			if not tracks.has(k):
				var t := a.add_track(Animation.TYPE_VALUE)
				var is_pos: bool = k.ends_with(":pos")
				var bname: String = k.trim_suffix(":pos")
				a.track_set_path(t, NodePath(str(paths[bname]) + (":position" if is_pos else ":rotation")))
				a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
				a.track_set_interpolation_loop_wrap(t, loop)
				tracks[k] = t
			a.track_insert_key(tracks[k], p * length, pose[k])
	if steps.size() > 0:
		var mt := a.add_track(Animation.TYPE_METHOD)
		a.track_set_path(mt, NodePath("."))
		for s in steps:
			a.track_insert_key(mt, float(s) * length, {"method": "_on_step", "args": []})
	return a
