## Tango : petit bâtard mi-pinscher mi-teckel, en cut-out (Skeleton2D + AnimationPlayer).
## Corps bas et allongé, oreilles dressées, pelage noir, museau grisonnant,
## ventre gris-blanc, collier rouge. La queue ne s'arrête (presque) jamais.
##
## Même principe que la fille : des Bone2D portent des Polygon2D ombrés par
## shaders/character.gdshader ; les animations sont générées en code.
@tool
class_name TangoRig
extends Node2D

signal step

const C_COAT := Color("#1b1d24")       # noir (jamais pur : on garde du modelé)
const C_MUZZLE := Color("#5d6170")     # museau grisonnant
const C_BELLY := Color("#8d8f94")      # ventre gris-blanc
const C_NOSE := Color("#08090B")

const LEG_U := 8.0
const LEG_L := 8.0
const BODY_Y := -19.0
const TROT_SPEED := 120.0
const RUN_SPEED := 260.0
const BONES := ["Body", "Head", "Jaw", "EarF", "EarB", "Tail1", "Tail2", "Tail3",
	"FUpF", "FLoF", "FUpB", "FLoB", "HUpF", "HLoF", "HUpB", "HLoB"]

var anim: AnimationPlayer
var body_velocity := Vector2.ZERO
var facing := 1.0
## 0..1 : excitation (queue plus rapide, oreilles plus hautes)
var excitement := 0.6

var _bones := {}
var _paths := {}
var _t := 0.0
var _turn := 1.0


func _ready() -> void:
	# Passe APRÈS l'AnimationPlayer : nos ajouts procéduraux ne sont pas écrasés.
	process_priority = 10
	_build()
	_build_animations()
	anim.play("idle")


# =============================================================================
# CONSTRUCTION
# =============================================================================
func _build() -> void:
	for c in get_children():
		c.free()
	var skel := Skeleton2D.new()
	skel.name = "Skeleton"
	add_child(skel)
	var body := _bone(skel, "Body", Vector2(0, BODY_Y))
	var head := _bone(body, "Head", Vector2(23, -6))
	var jaw := _bone(head, "Jaw", Vector2(6, 3))
	var ear_b := _bone(head, "EarB", Vector2(-1, -8))
	var ear_f := _bone(head, "EarF", Vector2(1.5, -8.5))
	var t1 := _bone(body, "Tail1", Vector2(-25, -5))
	var t2 := _bone(t1, "Tail2", Vector2(0, -7))
	var t3 := _bone(t2, "Tail3", Vector2(0, -6))
	var fub := _bone(body, "FUpB", Vector2(15, 4))
	var flb := _bone(fub, "FLoB", Vector2(0, LEG_U))
	var hub := _bone(body, "HUpB", Vector2(-18, 3))
	var hlb := _bone(hub, "HLoB", Vector2(0, LEG_U))
	var fuf := _bone(body, "FUpF", Vector2(17, 4))
	var flf := _bone(fuf, "FLoF", Vector2(0, LEG_U))
	var huf := _bone(body, "HUpF", Vector2(-16, 3))
	var hlf := _bone(huf, "HLoF", Vector2(0, LEG_U))

	var m_coat := _mat({"shade": 0.35, "rim": 1.0, "rim_width": 0.16, "bottom_ao": 0.0, "rim_top": 1.0})
	var m_head := _mat({"shade": 0.3, "rim": 1.0, "rim_width": 0.16, "bottom_ao": 0.0, "rim_top": 1.0})
	var m_flat := _mat({"shade": 0.2, "rim": 0.3, "bottom_ao": 0.0})
	var back := C_COAT.darkened(0.35)

	# Pattes arrière (plan du fond)
	_poly(fub, _leg(LEG_U, 3.2, 2.4), back, -2, m_coat)
	_poly(flb, _paw(), back, -2, m_coat)
	_poly(hub, _thigh(), back, -2, m_coat)
	_poly(hlb, _paw(), back, -2, m_coat)
	# Queue fine qui s'effile
	_poly(t1, _taper(7.5, 2.4, 1.9), C_COAT, -1, m_coat)
	_poly(t2, _taper(6.5, 1.9, 1.3), C_COAT, -1, m_coat)
	_poly(t3, _taper(6.0, 1.3, 0.5), C_COAT, -1, m_coat)
	# Corps de teckel : long, bas, poitrail bombé devant
	_poly(body, _smooth(PackedVector2Array([
		Vector2(-28, -4), Vector2(-24, -9), Vector2(-10, -10), Vector2(6, -10.5), Vector2(17, -11),
		Vector2(24, -9), Vector2(27, -3), Vector2(25, 5), Vector2(19, 8.5), Vector2(8, 7),
		Vector2(-6, 6.5), Vector2(-18, 7), Vector2(-26, 4)]), 2), C_COAT, 0, m_coat)
	# Ventre et poitrail gris-blanc
	_poly(body, _smooth(PackedVector2Array([
		Vector2(25, 0), Vector2(26, 4), Vector2(19, 8.3), Vector2(8, 6.8), Vector2(-6, 6.3),
		Vector2(-16, 6.6), Vector2(-8, 4.2), Vector2(8, 4.3), Vector2(18, 4.5)]), 2), C_BELLY, 0, m_flat)
	# Collier rouge (la seule couleur vive du jeu)
	var collar_pts := _smooth(PackedVector2Array([Vector2(18.5, -12.5), Vector2(22.5, -13.5), Vector2(28.5, -3.0),
		Vector2(27.2, 0.6), Vector2(24.2, -2.0)]), 1)
	# Pattes avant (premier plan)
	_poly(fuf, _leg(LEG_U, 3.4, 2.5), C_COAT, 2, m_coat)
	_poly(flf, _paw(), C_COAT, 2, m_coat)
	_poly(huf, _thigh(), C_COAT, 2, m_coat)
	_poly(hlf, _paw(), C_COAT, 2, m_coat)
	# Tête : crâne de pinscher, museau fin grisonnant, truffe
	_poly(ear_b, _ear(), back, 2, m_head)
	_poly(head, _smooth(PackedVector2Array([
		Vector2(-4.5, 2), Vector2(-4.5, -4), Vector2(-1.5, -7.5), Vector2(4, -7.5), Vector2(8, -5),
		Vector2(15, -3), Vector2(17, -1), Vector2(16.5, 2), Vector2(9, 3.5), Vector2(2, 6), Vector2(-4, 6)]), 2), C_COAT, 3, m_head)
	_poly(head, _smooth(PackedVector2Array([Vector2(7, -3.5), Vector2(15, -2.6), Vector2(16.8, -0.6),
		Vector2(16.2, 2.0), Vector2(9, 3.3), Vector2(6, 1)]), 1), C_MUZZLE, 3, m_head)
	_poly(head, _ellipse(Vector2(16.6, -1.1), Vector2(1.6, 1.3), 8), C_NOSE, 4)
	_poly(head, _ellipse(Vector2(5.2, -3.6), Vector2(1.2, 1.3), 8), C_NOSE, 4)    # oeil
	_poly(head, _ellipse(Vector2(5.6, -4.0), Vector2(0.4, 0.4), 6), Color(Palette.PARK_MIST, 0.9), 5)  # reflet
	_poly(head, PackedVector2Array([Vector2(3.5, -5.2), Vector2(6.5, -5.8), Vector2(6.8, -5.2), Vector2(4, -4.8)]), C_MUZZLE, 4) # sourcil gris
	_poly(jaw, _smooth(PackedVector2Array([Vector2(-1, 0), Vector2(9, -0.5), Vector2(9.5, 1.2),
		Vector2(3, 2.5), Vector2(-1, 2)]), 1), C_MUZZLE.darkened(0.2), 2, m_head)
	_poly(ear_f, _ear(), C_COAT, 4, m_head)
	# Collier rouge (la seule couleur vive du jeu), par-dessus le cou
	_poly(body, collar_pts, Palette.COLLAR, 5)
	_poly(body, _ellipse(Vector2(27.6, 2.4), Vector2(1.5, 1.7), 8), Palette.PARK_MIST.darkened(0.1), 5)


static var _white: ImageTexture
static func _white_tex() -> ImageTexture:
	if _white == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white


func _bone(parent: Node, bname: String, pos: Vector2) -> Bone2D:
	var b := Bone2D.new()
	b.name = bname
	b.position = pos
	b.set_autocalculate_length_and_angle(false)
	b.set_length(6.0)
	b.rest = b.transform
	parent.add_child(b)
	_bones[bname] = b
	var parts := []
	var cur: Node = b
	while cur != self:
		parts.push_front(cur.name)
		cur = cur.get_parent()
	_paths[bname] = "/".join(parts)
	return b


func _poly(parent: Node, pts: PackedVector2Array, col: Color, z: int, mat: Material = null) -> Polygon2D:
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
		p.texture = _white_tex()
		p.material = mat
	p.color = col
	p.antialiased = true
	p.z_index = z
	p.light_mask = 1
	parent.add_child(p)
	return p


func _mat(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/character.gdshader")
	# Contre-jour bleuté : c'est lui qui fait lire un chien noir dans la nuit.
	m.set_shader_parameter("rim_color", Palette.PARK_MIST.lightened(0.9))
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _smooth(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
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


func _ellipse(c: Vector2, r: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts


func _taper(length: float, r0: float, r1: float) -> PackedVector2Array:
	# Segment orienté vers -y (la queue monte)
	return _smooth(PackedVector2Array([Vector2(-r0, 1), Vector2(-r1, -length), Vector2(r1, -length), Vector2(r0, 1)]), 1)


func _leg(length: float, r0: float, r1: float) -> PackedVector2Array:
	return _smooth(PackedVector2Array([Vector2(-r0, -2), Vector2(r0 * 0.9, -2), Vector2(r1, length + 1), Vector2(-r1, length + 1)]), 1)


func _thigh() -> PackedVector2Array:
	# Cuisse arrière musclée (le teckel a de bonnes cuisses)
	return _smooth(PackedVector2Array([Vector2(-4.5, -3), Vector2(3.5, -3.5), Vector2(3, 4), Vector2(1.8, LEG_U + 1), Vector2(-1.8, LEG_U + 1), Vector2(-4, 3)]), 1)


func _paw() -> PackedVector2Array:
	# Avant-bras / jarret + patte (pointe vers +x), extrémité au sol à y = LEG_L + 2
	return _smooth(PackedVector2Array([Vector2(-2.2, -1), Vector2(2.2, -1), Vector2(2.0, LEG_L - 1),
		Vector2(4.5, LEG_L + 0.5), Vector2(4.2, LEG_L + 2.2), Vector2(-2.4, LEG_L + 2.2)]), 1)


func _ear() -> PackedVector2Array:
	# Oreille de pinscher dressée, pointue
	# (pas de lissage : on garde la pointe)
	return PackedVector2Array([Vector2(-2.8, 1), Vector2(-2.2, -4), Vector2(-0.6, -8.5), Vector2(0.6, -11.5),
		Vector2(1.6, -8), Vector2(2.8, -3.5), Vector2(3.2, 1)])


# =============================================================================
# ANIMATIONS
# =============================================================================
func _base() -> Dictionary:
	var d := {}
	for b in BONES:
		d[b] = 0.0
	d["body_pos"] = Vector2(0, BODY_Y)
	# Queue relevée en arc par défaut
	d["Tail1"] = 0.55
	d["Tail2"] = -0.25
	d["Tail3"] = -0.3
	return d


func _bake(length: float, samples: int, loop: bool, fn: Callable, steps: Array = []) -> Animation:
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
				var bname: String = "Body" if k == "body_pos" else k
				a.track_set_path(t, NodePath(str(_paths[bname]) + (":position" if k == "body_pos" else ":rotation")))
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


## Une patte : phase q -> (épaule/hanche, coude/genou). Appui puis balancier.
func _leg_cycle(q: float, amp: float, lift: float, hind: bool) -> Vector2:
	var swing := sin(TAU * q)
	var up := -amp * cos(TAU * q)       # avant à q=0 (rotation négative = vers l'avant)
	var knee := lift * maxf(0.0, sin(TAU * (q - 0.5)))
	if hind:
		return Vector2(up * 0.9, -knee * 0.8 + 0.15 * swing)
	return Vector2(up, knee)


func _build_animations() -> void:
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	add_child(anim)
	var lib := AnimationLibrary.new()

	# Idle : respire, petite tête qui bouge, queue gérée en procédural (cf. _process)
	lib.add_animation("idle", _bake(2.4, 12, true, func(p):
		var d := _base()
		var br := sin(TAU * p)
		d["body_pos"] = Vector2(0, BODY_Y + 0.4 * br)
		d["Head"] = -0.05 + 0.06 * sin(TAU * p * 2.0)
		d["EarF"] = 0.05 * sin(TAU * p * 3.0)
		return d))

	# Trot : pattes en diagonale (avant-droite avec arrière-gauche)
	lib.add_animation("trot", _bake(0.42, 16, true, (func(p) -> Dictionary:
		var d := _base()
		var lf := _leg_cycle(p, 0.55, 1.1, false)
		var lb := _leg_cycle(fposmod(p + 0.5, 1.0), 0.55, 1.1, false)
		var hf := _leg_cycle(fposmod(p + 0.5, 1.0), 0.5, 1.0, true)
		var hb := _leg_cycle(p, 0.5, 1.0, true)
		d["FUpF"] = lf.x; d["FLoF"] = lf.y
		d["FUpB"] = lb.x; d["FLoB"] = lb.y
		d["HUpF"] = hf.x; d["HLoF"] = hf.y
		d["HUpB"] = hb.x; d["HLoB"] = hb.y
		d["body_pos"] = Vector2(0, BODY_Y + 0.8 * cos(TAU * 2.0 * p))
		d["Body"] = 0.02 * sin(TAU * 2.0 * p)
		d["Head"] = -0.04 * cos(TAU * 2.0 * p)
		return d), [0.0, 0.5]))

	# Course : galop rassemblé (les pattes avant puis arrière, le dos s'étire et se plie)
	lib.add_animation("run", _bake(0.32, 16, true, (func(p) -> Dictionary:
		var d := _base()
		var f := -0.9 * cos(TAU * p)
		var h := -0.85 * cos(TAU * (p - 0.35))
		d["FUpF"] = f; d["FUpB"] = f * 0.85 - 0.1
		d["FLoF"] = 1.4 * maxf(0.0, sin(TAU * (p - 0.5)))
		d["FLoB"] = 1.3 * maxf(0.0, sin(TAU * (p - 0.55)))
		d["HUpF"] = h; d["HUpB"] = h * 0.85 + 0.1
		d["HLoF"] = -1.0 * maxf(0.0, sin(TAU * (p - 0.85)))
		d["HLoB"] = -0.9 * maxf(0.0, sin(TAU * (p - 0.9)))
		d["Body"] = 0.1 * sin(TAU * p)
		d["body_pos"] = Vector2(0, BODY_Y - 2.5 * maxf(0.0, sin(TAU * (p - 0.15))))
		d["Head"] = -0.12 * sin(TAU * p) + 0.05
		d["EarF"] = 0.35
		d["EarB"] = 0.3
		d["Tail1"] = 1.1
		d["Tail2"] = 0.2
		d["Tail3"] = 0.1
		return d), [0.0, 0.4]))

	# Assis : arrière-train au sol, pattes avant tendues, tête haute
	lib.add_animation("sit", _bake(2.0, 8, true, func(p):
		var d := _base()
		d["Body"] = -0.45
		d["body_pos"] = Vector2(-3, BODY_Y + 3)
		d["HUpF"] = -1.5; d["HLoF"] = 2.2
		d["HUpB"] = -1.4; d["HLoB"] = 2.1
		d["FUpF"] = 0.42; d["FUpB"] = 0.4
		d["Head"] = 0.4 + 0.03 * sin(TAU * p)
		d["Tail1"] = 1.6
		d["Tail2"] = 0.4
		return d))

	# Renifle le sol
	lib.add_animation("sniff", _bake(0.9, 12, true, func(p):
		var d := _base()
		d["Body"] = 0.12
		d["FUpF"] = 0.25; d["FUpB"] = 0.2; d["FLoF"] = 0.3; d["FLoB"] = 0.3
		d["Head"] = 0.75 + 0.06 * sin(TAU * p * 3.0)
		d["Jaw"] = 0.05
		return d))

	# Aboiement : la tête se lève, la gueule s'ouvre deux fois
	lib.add_animation("bark", _bake(0.5, 12, false, func(p):
		var d := _base()
		var o := maxf(0.0, sin(TAU * p * 2.0))
		d["Head"] = -0.25 * o
		d["Jaw"] = 0.6 * o
		d["Body"] = -0.05 * o
		d["body_pos"] = Vector2(0, BODY_Y - 1.0 * o)
		d["EarF"] = 0.2 * o
		return d))

	# Saut : le corps se cambre, pattes repliées
	lib.add_animation("jump", _bake(0.3, 6, false, func(p):
		var d := _base()
		d["Body"] = -0.25 * (1.0 - p) + 0.15 * p
		d["FUpF"] = -0.9; d["FUpB"] = -0.8; d["FLoF"] = 1.2; d["FLoB"] = 1.1
		d["HUpF"] = 0.7; d["HUpB"] = 0.6; d["HLoF"] = -0.4; d["HLoB"] = -0.4
		d["EarF"] = 0.4; d["EarB"] = 0.35
		return d))

	anim.add_animation_library("", lib)
	anim.playback_default_blend_time = 0.12


func play(n: String, speed := 1.0) -> void:
	if anim == null:
		return
	if anim.current_animation != n:
		anim.play(n)
	anim.speed_scale = speed


## Position (monde) de la gueule : là où il porte la balle.
func mouth_position() -> Vector2:
	if not _bones.has("Jaw"):
		return global_position
	return _bones["Jaw"].to_global(Vector2(9.0, 1.5))


func current() -> String:
	return anim.current_animation if anim else ""


func _on_step() -> void:
	step.emit()


# =============================================================================
# PROCÉDURAL : queue qui frétille, oreilles qui frémissent, demi-tour
# =============================================================================
func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _bones.is_empty():
		return
	_t += delta
	_turn = move_toward(_turn, facing, delta / 0.1)
	scale.x = _turn if absf(_turn) > 0.08 else 0.08 * signf(facing)
	var cur := current()
	if cur in ["idle", "trot", "sit", "sniff", "bark"]:
		# Joyeux et nerveux : la queue bat vite, plus encore quand il est excité.
		var f := lerpf(5.0, 13.0, excitement)
		var w := sin(_t * f)
		_bones["Tail1"].rotation += w * 0.35 * lerpf(0.5, 1.0, excitement)
		_bones["Tail2"].rotation += sin(_t * f - 0.9) * 0.35
		_bones["Tail3"].rotation += sin(_t * f - 1.8) * 0.4
	# Petits frémissements d'oreilles de temps en temps
	var twitch := pow(maxf(0.0, sin(_t * 0.9) * sin(_t * 2.3)), 8.0)
	_bones["EarF"].rotation += twitch * 0.5
