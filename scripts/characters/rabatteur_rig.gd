## Le Rabatteur : énorme, parka et bonnet, une lampe frontale à la place du
## visage (on ne voit JAMAIS ses traits). Démarche lourde, bottes.
## La frontale est attachée à l'os de la tête : quand il tourne la tête, le
## faisceau balaie le décor. Ce faisceau est une zone de danger (cf. rabatteur.gd).
@tool
class_name RabatteurRig
extends Node2D

signal step

const C_PARKA := Color("#1c2333")      # bleu nuit très sombre (dérivé de #141B2D / #2A3550)
const C_PARKA_DARK := Color("#121725")
const C_FUR := Color("#2f3647")        # bordure de capuche
const C_PANTS := Color("#151a26")
const C_BOOTS := Color("#0b0e15")
const C_BEANIE := Color("#232a3c")
const LAMP := Color("#dfe6f0")         # blanc froid (reflets #4F6A8F poussés au clair)
const AMBER := Color("#D9963E")        # voyant de la radio (sodium, jamais rouge)

const THIGH := 40.0
const SHIN := 38.0
const ANKLE := 5.0
const HIP_H := 83.0
const WALK_SPEED := 70.0
const RUN_SPEED := 175.0
const BONES := ["Hip", "Torso", "Head", "ArmB", "ForeB", "ArmF", "ForeF",
	"ThighB", "ShinB", "FootB", "ThighF", "ShinF", "FootF"]

var anim: AnimationPlayer
var facing := 1.0
var lamp_light: PointLight2D
var beam: ColorRect
var beam_length := 420.0
var beam_half_angle := deg_to_rad(20.0)
## Inclinaison de la tête ajoutée par l'IA (regarder vers un bruit, fouiller)
var head_aim := 0.0

var _bones := {}
var _paths := {}
var _turn := 1.0
var _t := 0.0
var _rim := Palette.STREET_REFLECT.lightened(0.35)


func _ready() -> void:
	process_priority = 10
	_build()
	_build_animations()
	anim.play("idle")


func _build() -> void:
	for c in get_children():
		c.free()
	_bones.clear()
	_paths.clear()
	var skel := Skeleton2D.new()
	skel.name = "Skeleton"
	add_child(skel)
	var B := func(parent: Node, n: String, pos: Vector2) -> Bone2D:
		return Cutout.bone(parent, n, pos, self, _paths, _bones)
	var hip: Bone2D = B.call(skel, "Hip", Vector2(0, -HIP_H))
	var torso: Bone2D = B.call(hip, "Torso", Vector2(0, -2))
	var head: Bone2D = B.call(torso, "Head", Vector2(4, -62))
	var arm_b: Bone2D = B.call(torso, "ArmB", Vector2(-4, -54))
	var fore_b: Bone2D = B.call(arm_b, "ForeB", Vector2(0, 30))
	var thigh_b: Bone2D = B.call(hip, "ThighB", Vector2(-4, 0))
	var shin_b: Bone2D = B.call(thigh_b, "ShinB", Vector2(0, THIGH))
	var foot_b: Bone2D = B.call(shin_b, "FootB", Vector2(0, SHIN))
	var thigh_f: Bone2D = B.call(hip, "ThighF", Vector2(4, 0))
	var shin_f: Bone2D = B.call(thigh_f, "ShinF", Vector2(0, THIGH))
	var foot_f: Bone2D = B.call(shin_f, "FootF", Vector2(0, SHIN))
	var arm_f: Bone2D = B.call(torso, "ArmF", Vector2(6, -54))
	var fore_f: Bone2D = B.call(arm_f, "ForeF", Vector2(0, 30))

	var m := Cutout.material({"shade": 0.5, "rim": 0.45, "rim_width": 0.1, "rim_top": 0.25, "bottom_ao": 0.25}, _rim)
	var m_knit := Cutout.material({"shade": 0.45, "rim": 0.4, "rim_width": 0.1, "knit": 0.08, "knit_freq": 40.0}, _rim)
	var back := C_PARKA.darkened(0.3)

	# Bras arrière, jambe arrière
	Cutout.poly(arm_b, Cutout.limb(31, 11, 9.5, 1.5), back, -3, m)
	Cutout.poly(fore_b, Cutout.limb(30, 9.5, 8.5), back, -3, m)
	Cutout.poly(fore_b, Cutout.ellipse(Vector2(0, 34), Vector2(7, 8)), C_BOOTS, -3, m)          # gant
	Cutout.poly(thigh_b, Cutout.limb(THIGH + 2, 11, 9), C_PANTS.darkened(0.3), -2, m)
	Cutout.poly(shin_b, Cutout.limb(SHIN, 9, 8.5), C_PANTS.darkened(0.3), -2, m)
	Cutout.poly(foot_b, _boot(), C_BOOTS, -2, m)
	# Jambe avant
	Cutout.poly(thigh_f, Cutout.limb(THIGH + 2, 11.5, 9.5), C_PANTS, 1, m)
	Cutout.poly(shin_f, Cutout.limb(SHIN, 9.5, 9), C_PANTS, 1, m)
	Cutout.poly(foot_f, _boot(), C_BOOTS, 1, m)
	# Parka : masse énorme, épaules hautes, bas qui tombe sur les cuisses
	Cutout.poly(torso, Cutout.smooth(PackedVector2Array([
		Vector2(-18, -60), Vector2(-4, -68), Vector2(14, -66), Vector2(26, -56), Vector2(30, -36),
		Vector2(30, -10), Vector2(29, 14), Vector2(24, 24), Vector2(-4, 26), Vector2(-26, 22),
		Vector2(-30, 8), Vector2(-30, -20), Vector2(-27, -46)]), 2), C_PARKA, 2, m)
	# Fermeture éclair / bande avant, poches
	Cutout.poly(torso, PackedVector2Array([Vector2(26, -50), Vector2(28.5, -50), Vector2(28, 22), Vector2(25.5, 22)]), C_PARKA_DARK, 3)
	Cutout.poly(torso, Cutout.smooth(PackedVector2Array([Vector2(8, 2), Vector2(24, 2), Vector2(24, 14), Vector2(8, 14)]), 1), C_PARKA_DARK, 3)
	# Radio accrochée à la poitrine + voyant ambré
	Cutout.poly(torso, Cutout.smooth(PackedVector2Array([Vector2(14, -44), Vector2(23, -44), Vector2(23, -28), Vector2(14, -28)]), 1), C_BOOTS, 3, m)
	Cutout.poly(torso, PackedVector2Array([Vector2(16, -44), Vector2(17.2, -44), Vector2(17.2, -54), Vector2(16, -54)]), C_BOOTS, 3)
	Cutout.poly(torso, Cutout.ellipse(Vector2(20.5, -40), Vector2(1.2, 1.2), 8), AMBER, 4)
	# Col de fourrure (capuche baissée)
	Cutout.poly(torso, Cutout.smooth(PackedVector2Array([Vector2(-20, -58), Vector2(-8, -72), Vector2(10, -72),
		Vector2(20, -62), Vector2(8, -58), Vector2(-8, -60)]), 2), C_FUR, 4, m_knit)
	# Tête : bonnet + masse sombre, et à la place du visage, la frontale
	Cutout.poly(head, Cutout.smooth(PackedVector2Array([Vector2(-14, -2), Vector2(-15, -18), Vector2(-8, -30),
		Vector2(6, -31), Vector2(14, -22), Vector2(15, -6), Vector2(10, 4), Vector2(-8, 4)]), 2), C_PARKA_DARK.darkened(0.3), 5, m)
	Cutout.poly(head, Cutout.smooth(PackedVector2Array([Vector2(-16, -14), Vector2(-14, -30), Vector2(-4, -38),
		Vector2(8, -37), Vector2(16, -27), Vector2(17, -14)]), 2), C_BEANIE, 6, m_knit)
	Cutout.poly(head, PackedVector2Array([Vector2(-16.5, -17), Vector2(17.5, -17), Vector2(17.5, -12), Vector2(-16.5, -12)]), C_BEANIE.darkened(0.2), 6)
	# Sangle + boîtier de la frontale
	Cutout.poly(head, PackedVector2Array([Vector2(-14, -10), Vector2(16, -10), Vector2(16, -7), Vector2(-14, -7)]), C_BOOTS, 7)
	Cutout.poly(head, Cutout.smooth(PackedVector2Array([Vector2(13, -13), Vector2(19, -13), Vector2(19, -4), Vector2(13, -4)]), 1), C_BOOTS, 7)
	# Bras avant (manche bouffante + gant)
	Cutout.poly(arm_f, Cutout.limb(31, 12, 10, 1.5), C_PARKA, 8, m)
	Cutout.poly(fore_f, Cutout.limb(30, 10, 9), C_PARKA, 8, m)
	Cutout.poly(fore_f, Cutout.ellipse(Vector2(0, 34), Vector2(7.5, 8.5)), C_BOOTS, 8, m)

	# --- La frontale : halo aveuglant + faisceau volumétrique + vraie lumière ---
	var lamp_pos := Vector2(20, -8.5)
	var halo := Sprite2D.new()
	halo.texture = FxTextures.radial(128, 2.6)
	halo.material = FxTextures.additive_material()
	halo.position = lamp_pos
	halo.scale = Vector2.ONE * 0.55
	halo.modulate = Color(LAMP, 0.95)
	halo.z_index = 9
	head.add_child(halo)
	var core := Sprite2D.new()
	core.texture = FxTextures.radial(64, 1.2)
	core.material = FxTextures.additive_material()
	core.position = lamp_pos
	core.scale = Vector2(0.28, 0.32)
	core.z_index = 9
	head.add_child(core)
	beam = ColorRect.new()
	beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bw := tan(beam_half_angle) * beam_length * 2.0
	beam.size = Vector2(bw, beam_length)
	beam.rotation = -PI * 0.5
	beam.position = lamp_pos + Vector2(0, bw * 0.5)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/light_cone.gdshader")
	bm.set_shader_parameter("color", LAMP)
	bm.set_shader_parameter("intensity", 0.3)
	bm.set_shader_parameter("top_width", 0.03)
	bm.set_shader_parameter("flicker", 0.02)
	beam.material = bm
	beam.z_index = 9
	head.add_child(beam)
	lamp_light = PointLight2D.new()
	lamp_light.texture = FxTextures.radial(512, 1.4)
	lamp_light.texture_scale = beam_length / 300.0
	lamp_light.scale = Vector2(1.6, 0.6)
	lamp_light.position = lamp_pos + Vector2(beam_length * 0.4, 0)
	lamp_light.color = LAMP
	lamp_light.energy = 1.6
	lamp_light.shadow_enabled = true
	lamp_light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	lamp_light.range_item_cull_mask = 3
	lamp_light.shadow_item_cull_mask = 2
	head.add_child(lamp_light)


func _boot() -> PackedVector2Array:
	return Cutout.smooth(PackedVector2Array([Vector2(-9, -6), Vector2(7, -6), Vector2(9, -1),
		Vector2(19, 1), Vector2(20, ANKLE + 2), Vector2(-10, ANKLE + 2)]), 1)


## Position (monde) de la lampe et direction du faisceau.
func lamp_origin() -> Vector2:
	return _bones["Head"].to_global(Vector2(20, -8.5)) if _bones.has("Head") else global_position


func lamp_direction() -> Vector2:
	if not _bones.has("Head"):
		return Vector2(facing, 0)
	var h: Bone2D = _bones["Head"]
	return (h.to_global(Vector2(100, -8.5)) - h.to_global(Vector2(20, -8.5))).normalized()


# =============================================================================
# ANIMATIONS
# =============================================================================
static func leg_ik(h: Vector2, t: Vector2) -> Vector2:
	var v := t - h
	var d := clampf(v.length(), 2.0, THIGH + SHIN - 0.01)
	var base := atan2(-v.x, v.y)
	var alpha := acos(clampf((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d), -1.0, 1.0))
	var knee := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	return Vector2(base - alpha, knee)


func _base() -> Dictionary:
	var d := {}
	for b in BONES:
		d[b] = 0.0
	d["Hip:pos"] = Vector2(0, -HIP_H)
	return d


func _legs(d: Dictionary, f: Array, b: Array) -> void:
	var hip: Vector2 = d["Hip:pos"]
	for s in [["F", f, 4.0], ["B", b, -4.0]]:
		var foot: Array = s[1]
		var ik := leg_ik(hip + Vector2(s[2], 0), foot[0] - Vector2(0, ANKLE + 2.0))
		d["Thigh" + s[0]] = ik.x
		d["Shin" + s[0]] = ik.y
		d["Foot" + s[0]] = float(foot[1]) - (ik.x + ik.y)


func _gait(p: float, stride: float, duty: float, lift: float, hip: float, bob: float, lean: float, arm: float) -> Dictionary:
	var d := _base()
	d["Hip:pos"] = Vector2(0, -(hip - bob * (0.5 + 0.5 * cos(TAU * 2.0 * p))))
	var feet := {}
	for s in ["F", "B"]:
		var q := fposmod(p + (0.0 if s == "F" else 0.5), 1.0)
		if q < duty:
			feet[s] = [Vector2(lerpf(stride, -stride, q / duty), 0), 0.0]
		else:
			var t := (q - duty) / (1.0 - duty)
			feet[s] = [Vector2(lerpf(-stride, stride, 0.5 - 0.5 * cos(PI * t)), -lift * sin(PI * t)), 0.4 * pow(1.0 - t, 2.0)]
	_legs(d, feet["F"], feet["B"])
	var sw := cos(TAU * p)
	d["Torso"] = lean + 0.03 * sin(TAU * 2.0 * p)
	d["ArmF"] = arm * sw + 0.1
	d["ArmB"] = -arm * sw + 0.1
	d["ForeF"] = -0.35
	d["ForeB"] = -0.35
	d["Head"] = -lean * 0.4
	return d


func _build_animations() -> void:
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	add_child(anim)
	var lib := AnimationLibrary.new()
	# Marche lourde : grandes foulées lentes, le corps tangue.
	var walk_len := 2.0 * 24.0 / (0.62 * WALK_SPEED)
	lib.add_animation("walk", Cutout.bake(_paths, walk_len, 24, true, func(p): return _gait(p, 24.0, 0.62, 10.0, 80.0, 2.5, 0.06, 0.28), [0.0, 0.5]))
	var run_len := 2.0 * 30.0 / (0.42 * RUN_SPEED)
	lib.add_animation("run", Cutout.bake(_paths, run_len, 20, true, func(p): return _gait(p, 30.0, 0.42, 22.0, 79.0, 4.0, 0.22, 0.7), [0.0, 0.5]))
	lib.add_animation("idle", Cutout.bake(_paths, 3.6, 12, true, func(p):
		var d := _base()
		var br := sin(TAU * p)
		d["Hip:pos"] = Vector2(0, -(HIP_H - 1.5 - 1.0 * br))
		_legs(d, [Vector2(10, 0), 0.0], [Vector2(-9, 0), 0.0])
		d["Torso"] = 0.02 + 0.015 * br
		d["ArmF"] = 0.12
		d["ArmB"] = 0.08
		d["ForeF"] = -0.25
		d["ForeB"] = -0.2
		return d))
	# Fouille : penché en avant, tête qui balaie de haut en bas
	lib.add_animation("search", Cutout.bake(_paths, 2.6, 16, true, func(p):
		var d := _base()
		d["Hip:pos"] = Vector2(0, -(HIP_H - 6.0))
		_legs(d, [Vector2(14, 0), 0.0], [Vector2(-12, 0), 0.0])
		d["Torso"] = 0.22
		d["Head"] = 0.35 * sin(TAU * p) + 0.1
		d["ArmF"] = -0.6
		d["ForeF"] = -0.9
		d["ArmB"] = 0.2
		d["ForeB"] = -0.3
		return d))
	# Attrape : bras tendus vers l'avant
	lib.add_animation("grab", Cutout.bake(_paths, 0.5, 8, false, func(p):
		var d := _base()
		d["Hip:pos"] = Vector2(0, -(HIP_H - 8.0 * sin(PI * p)))
		_legs(d, [Vector2(22, 0), 0.0], [Vector2(-14, 0), 0.0])
		d["Torso"] = 0.45 * sin(PI * p)
		d["ArmF"] = -1.5 * p
		d["ArmB"] = -1.3 * p
		d["ForeF"] = -0.2
		d["ForeB"] = -0.2
		return d))
	anim.add_animation_library("", lib)
	anim.playback_default_blend_time = 0.25


func play(n: String, speed := 1.0) -> void:
	if anim and anim.current_animation != n:
		anim.play(n)
	if anim:
		anim.speed_scale = speed


func _on_step() -> void:
	step.emit()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _bones.is_empty():
		return
	_t += delta
	_turn = move_toward(_turn, facing, delta / 0.25)     # demi-tour lent : il est lourd
	scale.x = _turn if absf(_turn) > 0.06 else 0.06 * signf(facing)
	_bones["Head"].rotation += head_aim
	# La lampe tremble un peu (respiration, pas lourds)
	if lamp_light:
		lamp_light.energy = 1.6 + 0.05 * sin(_t * 17.0)
