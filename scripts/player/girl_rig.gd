## Le "rig" de la fille : un personnage découpé en morceaux (cut-out),
## articulé par un squelette 2D et animé par un AnimationPlayer.
##
## Concepts Godot :
## - Skeleton2D + Bone2D : chaque Bone2D est un os. Un os enfant suit son
##   parent (la cuisse entraîne le tibia, qui entraîne le pied).
##   On accroche des Polygon2D (les formes : pull, manches, jambes...) aux os.
## - AnimationPlayer : joue des "pistes" qui changent des propriétés dans le
##   temps (ici : la rotation de chaque os). Il sait FONDRE une animation dans
##   la suivante (blend), ce qui évite les changements raides.
## - Les animations sont générées en code : les jambes sont calculées par
##   cinématique inverse (IK). On choisit où va le pied, et on calcule les
##   angles de hanche et de genou. Résultat : les pieds ne glissent pas.
## - Par-dessus, une couche "procédurale" (ressorts) fait bouger les
##   cheveux, le bas du pull et le collier selon la vitesse.
@tool
class_name GirlRig
extends Node2D

signal footstep(strength: float)

@export var has_collar := true:
	set(v):
		has_collar = v
		if _collar:
			_collar.visible = v
## Le pull est un peu assombri la nuit (1.0 = couleur pleine).
@export_range(0.2, 1.0) var night_dim := 0.6:
	set(v):
		night_dim = v
		_apply_colors()

# Couleurs des parties hors palette d'environnement (peau, cheveux châtain clair,
# collant sombre). Volontairement désaturées pour rester dans l'ambiance.
const C_SKIN := Color("#c4a08a")
const C_HAIR := Color("#9b7756")
const C_LEGS := Color("#1d2231")
const C_SHOES := Color("#0B0D12")

# Dimensions (pixels). Pieds à y = 0, la fille fait ~97 px.
const THIGH := 20.0
const SHIN := 19.0
const ANKLE := 2.0
const HIP_H := 41.0
const SHOULDER := 26.0
const UPPER_ARM := 13.0
const FOREARM := 14.0

const BONES := ["Hip", "Torso", "Head", "ArmB", "ForeB", "ArmF", "ForeF",
	"ThighB", "ShinB", "FootB", "ThighF", "ShinF", "FootF"]

## Vitesses "nominales" des cycles (px/s) : sert à caler la vitesse
## d'animation sur la vitesse réelle -> pas de patinage.
const WALK_SPEED := 72.0
const RUN_SPEED := 185.0
const PUSH_SPEED := 62.0

var anim: AnimationPlayer
var body_velocity := Vector2.ZERO   # fourni par le contrôleur
var facing := 1.0

var _skel: Skeleton2D
var _bones := {}
var _paths := {}
var _sweater: Polygon2D
var _sweater_base := PackedVector2Array()
var _sweater_shade: Polygon2D
var _hair: Polygon2D
var _hair_base := PackedVector2Array()
var _collar: Node2D
var _colored := {}   # Polygon2D -> couleur de base
# Ressorts (position, vitesse)
var _hair_s := Vector2.ZERO
var _hair_v := Vector2.ZERO
var _hem_s := Vector2.ZERO
var _hem_v := Vector2.ZERO
var _collar_a := 0.0
var _collar_va := 0.0
var _turn_scale := 1.0


func _ready() -> void:
	_build()
	_build_animations()
	anim.play("idle")


# =============================================================================
# CONSTRUCTION DU SQUELETTE
# =============================================================================
func _build() -> void:
	for c in get_children():
		c.free()
	_bones.clear()
	_paths.clear()
	_colored.clear()

	_skel = Skeleton2D.new()
	_skel.name = "Skeleton"
	add_child(_skel)

	var hip := _bone(_skel, "Hip", Vector2(0, -HIP_H))
	var torso := _bone(hip, "Torso", Vector2(0, -1))
	var head := _bone(torso, "Head", Vector2(1, -SHOULDER - 1))
	var arm_b := _bone(torso, "ArmB", Vector2(-1, -SHOULDER + 3))
	var fore_b := _bone(arm_b, "ForeB", Vector2(0, UPPER_ARM))
	var thigh_b := _bone(hip, "ThighB", Vector2(-1.5, 0))
	var shin_b := _bone(thigh_b, "ShinB", Vector2(0, THIGH))
	var foot_b := _bone(shin_b, "FootB", Vector2(0, SHIN))
	var thigh_f := _bone(hip, "ThighF", Vector2(1.5, 0))
	var shin_f := _bone(thigh_f, "ShinF", Vector2(0, THIGH))
	var foot_f := _bone(shin_f, "FootF", Vector2(0, SHIN))
	var arm_f := _bone(torso, "ArmF", Vector2(1, -SHOULDER + 3))
	var fore_f := _bone(arm_f, "ForeF", Vector2(0, UPPER_ARM))

	# --- Matériaux (shader d'ombrage "peint", cf. shaders/character.gdshader) ---
	var m_knit := _mat({"knit": 0.07, "shade": 0.34, "rim": 0.6})
	var m_sleeve := _mat({"knit": 0.06, "knit_freq": 30.0, "shade": 0.42, "rim": 0.5})
	var m_back := _mat({"knit": 0.05, "shade": 0.5, "rim": 0.25})
	var m_skin := _mat({"shade": 0.3, "rim": 0.45, "bottom_ao": 0.1})
	var m_hair := _mat({"shade": 0.45, "rim": 0.7, "sheen": 0.35, "bottom_ao": 0.25})
	var m_legs := _mat({"shade": 0.5, "rim": 0.35, "bottom_ao": 0.0})

	# --- Formes (z_index : ordre de dessin, relatif) ---
	var legs_b := C_LEGS.darkened(0.3)
	# Bras arrière (derrière tout) : manche plus sombre
	_poly(arm_b, _limb(UPPER_ARM + 1.5, 4.8, 4.3, -1.0), SWEATER_BACK(), -3, m_back)
	_poly(fore_b, _limb(FOREARM + 4.0, 4.3, 5.2, 0.0), SWEATER_BACK(), -3, m_back)
	# Jambe arrière
	_poly(thigh_b, _limb(THIGH + 1.0, 4.3, 3.3, -1.0), legs_b, -2, m_legs)
	_poly(shin_b, _limb(SHIN + 0.5, 3.3, 2.6, -0.5), legs_b, -2, m_legs)
	_poly(foot_b, _shoe(), C_SHOES, -2, m_legs)
	# Jambe avant
	_poly(thigh_f, _limb(THIGH + 1.0, 4.3, 3.3, -1.0), C_LEGS, 1, m_legs)
	_poly(shin_f, _limb(SHIN + 0.5, 3.3, 2.6, -0.5), C_LEGS, 1, m_legs)
	_poly(foot_f, _shoe(), C_SHOES, 1, m_legs)
	_line(foot_f, [Vector2(-3.4, ANKLE + 0.6), Vector2(8.0, ANKLE + 0.6)], Palette.PARK_MIST.darkened(0.55), 1.0, 1)

	# Pull trop grand : du cou jusqu'à mi-cuisse, contour lissé (Chaikin).
	_sweater_base = _smooth(PackedVector2Array([
		Vector2(-5, -28.5), Vector2(2, -29.5), Vector2(6.5, -27), Vector2(9, -21), Vector2(10, -11),
		Vector2(11.5, 0), Vector2(13, 9), Vector2(13.6, 15.5), Vector2(6, 17.2), Vector2(-2, 17.6),
		Vector2(-10, 16.6), Vector2(-12.6, 14), Vector2(-11.6, 4), Vector2(-10.6, -8), Vector2(-10, -20),
		Vector2(-8, -26.5)]), 2)
	_sweater = _poly(torso, _sweater_base, Palette.SWEATER, 2, m_knit)
	# Plis du tissu
	var fold := Color(Palette.SWEATER.darkened(0.35), 0.55)
	_line(torso, [Vector2(5, -8), Vector2(7.5, 2), Vector2(9.5, 12)], fold, 0.9, 3)
	_line(torso, [Vector2(-3, 2), Vector2(-4.5, 9), Vector2(-5, 16)], fold, 0.9, 3)
	_line(torso, [Vector2(1, -19), Vector2(3.5, -14)], fold, 0.8, 3)
	# Col roulé
	_poly(torso, _smooth(PackedVector2Array([Vector2(-5, -27.5), Vector2(-4, -31.5), Vector2(1, -32.5),
		Vector2(5.5, -31), Vector2(6, -27.5), Vector2(0.5, -26.5)]), 1), Palette.SWEATER.darkened(0.06), 3, m_knit)

	# Tête : crâne d'enfant (arrière arrondi) + profil (front, petit nez, menton)
	var hc := Vector2(1.0, -14.0)
	_poly(head, PackedVector2Array([Vector2(-2.2, 1), Vector2(-2.2, -6), Vector2(2.8, -6), Vector2(2.8, 1)]), C_SKIN.darkened(0.2), 3, m_skin)
	var face := _smooth(PackedVector2Array([
		hc + Vector2(-11, -1), hc + Vector2(-9, -9), hc + Vector2(-2, -12.5), hc + Vector2(6, -11.5),
		hc + Vector2(10.5, -6), hc + Vector2(11.2, -1.5), hc + Vector2(13.4, 1.2), hc + Vector2(11.3, 3.0),
		hc + Vector2(11.4, 5.2), hc + Vector2(10.3, 7.2), hc + Vector2(7.5, 9.8), hc + Vector2(2, 10.5),
		hc + Vector2(-5, 9), hc + Vector2(-10, 5)]), 2)
	_poly(head, face, C_SKIN, 4, m_skin)
	# Oeil (amande sombre) + cil
	_poly(head, _ellipse(hc + Vector2(6.6, -0.2), Vector2(1.0, 1.5), 10), C_SHOES, 4)
	_line(head, [hc + Vector2(5.4, -2.2), hc + Vector2(7.8, -2.4)], C_HAIR.darkened(0.5), 0.8, 4)
	# Carré châtain clair : frange devant, volume derrière, pointes qui rebiquent.
	_hair_base = _smooth(PackedVector2Array([
		hc + Vector2(10.8, -4.2), hc + Vector2(9.5, -2.8), hc + Vector2(8.3, -4.6), hc + Vector2(6.8, -3.0),
		hc + Vector2(5.2, -4.8), hc + Vector2(3.4, -3.2), hc + Vector2(2.4, 1.0), hc + Vector2(2.8, 6.0),
		hc + Vector2(1.6, 10.6), hc + Vector2(-2.5, 12.4), hc + Vector2(-8.5, 12.8), hc + Vector2(-13.2, 11.0),
		hc + Vector2(-14.0, 3.0), hc + Vector2(-13.4, -6.0), hc + Vector2(-9.5, -12.4), hc + Vector2(-2.0, -15.0),
		hc + Vector2(6.0, -13.6), hc + Vector2(11.2, -9.0)]), 2)
	_hair = _poly(head, _hair_base, C_HAIR, 5, m_hair)
	var strand := Color(C_HAIR.darkened(0.35), 0.7)
	_line(head, [hc + Vector2(-2, -13), hc + Vector2(-7, -6), hc + Vector2(-9, 4), hc + Vector2(-9.5, 11)], strand, 0.8, 6)
	_line(head, [hc + Vector2(3, -12), hc + Vector2(-2, -4), hc + Vector2(-3.5, 6), hc + Vector2(-3, 11)], strand, 0.8, 6)
	_line(head, [hc + Vector2(7, -10), hc + Vector2(4.5, -6), hc + Vector2(4.0, -3.5)], strand, 0.7, 6)

	# Bras avant (devant le pull) : manche bouffante, poignet évasé qui mange la main.
	_poly(arm_f, _limb(UPPER_ARM + 1.5, 5.0, 4.5, -1.0), Palette.SWEATER, 6, m_sleeve)
	_poly(fore_f, _limb(FOREARM + 4.0, 4.5, 5.6, 0.0), Palette.SWEATER, 6, m_sleeve)
	_line(fore_f, [Vector2(-4.6, FOREARM + 1.0), Vector2(4.8, FOREARM + 1.0)], fold, 0.8, 7)
	# Juste le bout des doigts qui dépasse, serré sur le collier
	_poly(fore_f, _ellipse(Vector2(1.5, FOREARM + 5.2), Vector2(2.4, 1.8), 10), C_SKIN, 5, m_skin)
	_collar = Node2D.new()
	_collar.name = "Collar"
	_collar.position = Vector2(1.5, FOREARM + 5.5)
	_collar.z_index = 8
	fore_f.add_child(_collar)
	var ring := Line2D.new()
	ring.width = 2.0
	ring.default_color = Palette.COLLAR
	ring.antialiased = true
	ring.joint_mode = Line2D.LINE_JOINT_ROUND
	var pts := PackedVector2Array()
	for i in 21:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a) * 3.4, 5.4 + sin(a) * 5.2))
	ring.points = pts
	_collar.add_child(ring)
	# Médaille / clochette (métal terne)
	var tag := Polygon2D.new()
	tag.polygon = _ellipse(Vector2(0, 11.6), Vector2(1.7, 1.9), 10)
	tag.color = Palette.PARK_MIST.darkened(0.15)
	tag.antialiased = true
	_collar.add_child(tag)
	_collar.visible = has_collar

	_apply_colors()


static func SWEATER_BACK() -> Color:
	return Palette.SWEATER.darkened(0.3)


func _bone(parent: Node, bname: String, pos: Vector2) -> Bone2D:
	var b := Bone2D.new()
	b.name = bname
	b.position = pos
	b.set_autocalculate_length_and_angle(false)
	b.set_length(8.0)
	b.rest = b.transform
	parent.add_child(b)
	_bones[bname] = b
	_paths[bname] = NodePath(str(get_path_to_rel(b)))
	return b


func get_path_to_rel(n: Node) -> String:
	var parts := []
	var cur := n
	while cur != self:
		parts.push_front(cur.name)
		cur = cur.get_parent()
	return "/".join(parts)


func _poly(parent: Node, pts: PackedVector2Array, col: Color, z: int, mat: Material = null) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.uv = _bbox_uv(pts)
	# Sans texture, Polygon2D ignore ses UV : on lui donne un pixel blanc
	# (UV en pixels de texture -> 1x1 = UV normalisés).
	if mat:
		p.texture = _white_tex()
	p.antialiased = true
	p.z_index = z
	p.material = mat
	p.light_mask = 1   # éclairée par les lampes, mais ne reçoit pas d'ombre (pas d'auto-ombrage)
	parent.add_child(p)
	_colored[p] = col
	return p


static var _white: ImageTexture
static func _white_tex() -> ImageTexture:
	if _white == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white


## UV normalisés sur la boîte englobante : le shader s'en sert pour le modelé.
func _bbox_uv(pts: PackedVector2Array) -> PackedVector2Array:
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append((q - r.position) / r.size.max(Vector2(0.001, 0.001)))
	return uvs


func _mat(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/character.gdshader")
	m.set_shader_parameter("rim_color", Palette.PARK_MIST.lightened(0.25))
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _line(parent: Node, pts: Array, col: Color, width: float, z: int) -> Line2D:
	var l := Line2D.new()
	l.points = PackedVector2Array(pts)
	l.width = width
	l.default_color = col
	l.antialiased = true
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.z_index = z
	parent.add_child(l)
	return l


## Lissage de Chaikin : arrondit un polygone grossier en contour organique.
func _smooth(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var cur := pts
	for it in iterations:
		var out := PackedVector2Array()
		var n := cur.size()
		for i in n:
			var a := cur[i]
			var b := cur[(i + 1) % n]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		cur = out
	return cur


## Membre effilé et légèrement galbé (axe = +y local, de 0 à length).
## bulge > 0 gonfle le côté face (mollet, manche), < 0 le côté dos.
func _limb(length: float, r0: float, r1: float, bulge: float) -> PackedVector2Array:
	var front := PackedVector2Array()
	var back := PackedVector2Array()
	var steps := 8
	for i in steps + 1:
		var t := float(i) / steps
		var r := lerpf(r0, r1, t)
		var b := sin(PI * t) * bulge
		front.append(Vector2(r + maxf(b, 0.0), t * length))
		back.append(Vector2(-r + minf(b, 0.0), t * length))
	var pts := PackedVector2Array()
	# bout arrondi en haut
	for i in 7:
		var a := PI + PI * float(i) / 6.0
		pts.append(Vector2(cos(a) * r0, sin(a) * r0 * 0.8))
	for q in front:
		pts.append(q)
	for i in range(1, 6):
		var a := PI * float(i) / 6.0
		pts.append(Vector2(cos(a) * r1, length + sin(a) * r1 * 0.8))
	for i in range(back.size() - 1, -1, -1):
		pts.append(back[i])
	return pts


func _apply_colors() -> void:
	for p in _colored:
		if not is_instance_valid(p):
			continue
		var base: Color = _colored[p]
		# Le pull (couleurs proches de l'écru) est assombri la nuit.
		var is_cloth: bool = base.get_luminance() > 0.45
		p.color = base * Color(night_dim, night_dim, night_dim, 1.0) if is_cloth else base * Color(0.85, 0.85, 0.85, 1.0)


func _capsule(a: Vector2, b: Vector2, ra: float, rb: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := (b - a).normalized()
	var ang := d.angle()
	for i in 9:
		var t := ang + PI * 0.5 + PI * float(i) / 8.0
		pts.append(a + Vector2.from_angle(t) * ra)
	for i in 9:
		var t := ang - PI * 0.5 + PI * float(i) / 8.0
		pts.append(b + Vector2.from_angle(t) * rb)
	return pts


func _ellipse(c: Vector2, r: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts


func _shoe() -> PackedVector2Array:
	# Petite bottine. Repère : cheville à (0,0), semelle à y = ANKLE + 1, pointe vers +x
	return _smooth(PackedVector2Array([Vector2(-3.4, -3.0), Vector2(2.6, -3.0), Vector2(4.0, -0.6),
		Vector2(7.8, 0.2), Vector2(8.6, ANKLE + 1.0), Vector2(-3.8, ANKLE + 1.0)]), 1)


# =============================================================================
# ANIMATIONS (générées)
# =============================================================================

## IK à 2 os : hanche `h`, cible de cheville `t` -> [angle cuisse, angle genou].
## Convention : angle 0 = os vers le bas ; positif = sens horaire (vers l'arrière).
static func leg_ik(h: Vector2, t: Vector2) -> Vector2:
	var v := t - h
	var d := clampf(v.length(), 2.0, THIGH + SHIN - 0.01)
	var base := atan2(-v.x, v.y)
	var cos_a := (THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d)
	var alpha := acos(clampf(cos_a, -1.0, 1.0))
	var cos_k := (THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN)
	var knee := PI - acos(clampf(cos_k, -1.0, 1.0))
	# Genou vers l'avant : la cuisse part plus en avant que la ligne hanche-cheville.
	return Vector2(base - alpha, knee)


## Pose de base : tous les os à 0, hanche à sa hauteur normale.
func _base_pose() -> Dictionary:
	var d := {}
	for b in BONES:
		d[b] = 0.0
	d["hip_pos"] = Vector2(0, -HIP_H)
	return d


## Place les deux pieds par IK. feet = {"F": [pos, angle_monde], "B": [...]}
func _apply_legs(d: Dictionary, feet: Dictionary) -> void:
	var hip: Vector2 = d["hip_pos"]
	for s in ["F", "B"]:
		var f: Array = feet[s]
		var ankle: Vector2 = f[0] - Vector2(0, ANKLE + 1.0)
		var hp := hip + Vector2(1.5 if s == "F" else -1.5, 0)
		var ik := leg_ik(hp, ankle)
		d["Thigh" + s] = ik.x
		d["Shin" + s] = ik.y
		d["Foot" + s] = float(f[1]) - (ik.x + ik.y)


## Cycle de marche / course paramétrable.
## p = phase [0,1[. cfg : stride (demi-foulée), duty (part d'appui), lift, hip, bob,
## lean, arm, fore, dir (+1 avant, -1 marche arrière), kick (talon remonte)
func _cycle_pose(p: float, cfg: Dictionary) -> Dictionary:
	var d := _base_pose()
	var stride: float = cfg.stride
	var duty: float = cfg.duty
	var dir: float = cfg.get("dir", 1.0)
	var bob: float = cfg.bob
	# La hanche descend à l'appui, remonte en phase aérienne (2 fois par cycle).
	var drop := bob * (0.5 + 0.5 * cos(TAU * 2.0 * (p - cfg.get("bob_phase", 0.0))))
	d["hip_pos"] = Vector2(0, -(cfg.hip - drop))
	var feet := {}
	for s in ["F", "B"]:
		var q := fposmod(p + (0.0 if s == "F" else 0.5), 1.0)
		var pos := Vector2.ZERO
		var ang := 0.0
		if q < duty:
			# Appui : le pied reste planté, il "recule" sous le corps.
			var s_t := q / duty
			pos = Vector2(lerpf(stride, -stride, s_t), 0.0)
			ang = 0.0
		else:
			# Balancier : le pied se lève et revient devant.
			var s_t := (q - duty) / (1.0 - duty)
			var e := 0.5 - 0.5 * cos(PI * s_t)
			var lift := sin(PI * pow(s_t, cfg.get("lift_skew", 1.0)))
			pos = Vector2(lerpf(-stride, stride, e) - cfg.get("kick", 0.0) * sin(PI * s_t) * (1.0 - s_t), -cfg.lift * lift)
			# Pointe vers le bas au décollage, à plat à l'attaque.
			ang = 0.7 * pow(1.0 - s_t, 2.0) * cfg.get("toe", 1.0) - 0.15 * pow(s_t, 3.0)
		pos.x *= dir
		feet[s] = [pos, ang]
	_apply_legs(d, feet)
	# Bras opposés aux jambes.
	var swing := cos(TAU * p)
	d["ArmF"] = cfg.arm * swing * dir + cfg.get("arm_off", 0.0)
	d["ArmB"] = -cfg.arm * swing * dir + cfg.get("arm_off", 0.0)
	d["ForeF"] = cfg.fore - 0.25 * absf(cfg.fore) * maxf(0.0, -swing)
	d["ForeB"] = cfg.fore - 0.25 * absf(cfg.fore) * maxf(0.0, swing)
	d["Torso"] = cfg.lean + 0.02 * cos(TAU * 2.0 * p)
	d["Head"] = -cfg.lean * 0.55 + 0.015 * cos(TAU * 2.0 * p + 1.0)
	if cfg.has("arms_fixed"):
		var af: Vector2 = cfg.arms_fixed
		d["ArmF"] = af.x + 0.03 * swing
		d["ArmB"] = af.x + 0.05 - 0.03 * swing
		d["ForeF"] = af.y
		d["ForeB"] = af.y
	return d


## Construit une Animation à partir d'une fonction de pose échantillonnée.
func _bake(anim_name: String, length: float, samples: int, loop: bool, pose_fn: Callable, steps: Array = []) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for i in samples + 1:
		var p := float(i) / samples
		var pose: Dictionary = pose_fn.call(p)
		for k in pose:
			if not tracks.has(k):
				var t := a.add_track(Animation.TYPE_VALUE)
				var bname: String = "Hip" if k == "hip_pos" else k
				var prop := ":position" if k == "hip_pos" else ":rotation"
				a.track_set_path(t, NodePath(str(_paths[bname]) + prop))
				a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
				a.track_set_interpolation_loop_wrap(t, loop)
				a.value_track_set_update_mode(t, Animation.UPDATE_CONTINUOUS)
				tracks[k] = t
			a.track_insert_key(tracks[k], p * length, pose[k])
	# Pas (bruit de pas) : piste "méthode" qui appelle _on_step au bon moment.
	if steps.size() > 0:
		var mt := a.add_track(Animation.TYPE_METHOD)
		a.track_set_path(mt, NodePath("."))
		for s in steps:
			a.track_insert_key(mt, float(s[0]) * length, {"method": "_on_step", "args": [s[1]]})
	return a


## Animation par poses-clés (time, pose_dict partiel).
func _keyed(anim_name: String, length: float, loop: bool, keys: Array) -> Animation:
	var poses := []
	for k in keys:
		var d := _base_pose()
		var custom: Dictionary = k[1]
		for key in custom:
			if key != "feet":
				d[key] = custom[key]
		if custom.has("feet"):
			_apply_legs(d, custom["feet"])
		poses.append([float(k[0]), d])
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for entry in poses:
		var d: Dictionary = entry[1]
		for key in d:
			if not tracks.has(key):
				var t := a.add_track(Animation.TYPE_VALUE)
				var bname: String = "Hip" if key == "hip_pos" else key
				a.track_set_path(t, NodePath(str(_paths[bname]) + (":position" if key == "hip_pos" else ":rotation")))
				a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
				a.track_set_interpolation_loop_wrap(t, loop)
				tracks[key] = t
			a.track_insert_key(tracks[key], entry[0], d[key])
	return a


func _cycle_len(cfg: Dictionary, speed: float) -> float:
	return 2.0 * float(cfg.stride) / (float(cfg.duty) * speed)


func _build_animations() -> void:
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	add_child(anim)
	anim.root_node = NodePath("..")
	var lib := AnimationLibrary.new()

	# --- Marche (discrète) ---
	var walk_cfg := {"stride": 13.0, "duty": 0.62, "lift": 5.0, "hip": 39.5, "bob": 1.4,
		"lean": 0.05, "arm": 0.32, "fore": -0.35, "kick": 2.0, "arm_off": 0.0, "bob_phase": 0.0}
	# Durée du cycle : pendant l'appui (duty * T), le pied recule de 2*stride
	# à la vitesse du corps -> T = 2 * stride / (duty * vitesse).
	var walk_len := _cycle_len(walk_cfg, WALK_SPEED)
	lib.add_animation("walk", _bake("walk", walk_len, 24, true,
		func(p): return _cycle_pose(p, walk_cfg), [[0.0, 0.5], [0.5, 0.5]]))

	# --- Course ---
	var run_cfg := {"stride": 15.0, "duty": 0.36, "lift": 15.0, "hip": 39.6, "bob": 2.4,
		"lean": 0.2, "arm": 0.8, "fore": -1.2, "kick": 10.0, "lift_skew": 0.75, "bob_phase": 0.06}
	var run_len := _cycle_len(run_cfg, RUN_SPEED)
	lib.add_animation("run", _bake("run", run_len, 24, true,
		func(p): return _cycle_pose(p, run_cfg), [[0.0, 1.0], [0.5, 1.0]]))

	# --- Pousser / tirer ---
	var push_cfg := {"stride": 11.0, "duty": 0.68, "lift": 4.0, "hip": 37.0, "bob": 1.0,
		"lean": 0.42, "arm": 0.0, "fore": 0.0, "arms_fixed": Vector2(-1.45, -0.25)}
	var push_len := _cycle_len(push_cfg, PUSH_SPEED)
	lib.add_animation("push", _bake("push", push_len, 20, true,
		func(p): return _cycle_pose(p, push_cfg), [[0.0, 0.6], [0.5, 0.6]]))
	var pull_cfg := push_cfg.duplicate()
	pull_cfg.lean = -0.28
	pull_cfg.dir = -1.0
	pull_cfg.arms_fixed = Vector2(-1.25, -0.15)
	lib.add_animation("pull", _bake("pull", push_len * 1.1, 20, true,
		func(p): return _cycle_pose(p, pull_cfg), [[0.0, 0.6], [0.5, 0.6]]))
	lib.add_animation("push_idle", _bake("push_idle", 1.6, 8, true, func(p):
		var d := _cycle_pose(0.25, push_cfg)
		d["Torso"] = 0.42 + 0.02 * sin(TAU * p)
		return d))

	# --- Idle : respiration, le collier dans la main ---
	lib.add_animation("idle", _bake("idle", 3.6, 16, true, func(p):
		var d := _base_pose()
		var br := sin(TAU * p)
		d["hip_pos"] = Vector2(0, -(HIP_H - 1.0 - 0.5 * (br * 0.5 + 0.5)))
		_apply_legs(d, {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]})
		d["Torso"] = 0.015 + 0.015 * br
		d["Head"] = 0.06 + 0.03 * sin(TAU * p + 0.6)
		d["ArmF"] = -0.3 + 0.02 * br
		d["ForeF"] = -1.05 + 0.03 * br
		d["ArmB"] = 0.06 - 0.02 * br
		d["ForeB"] = -0.12
		return d))

	# --- Saut (montée) ---
	lib.add_animation("jump", _keyed("jump", 0.3, false, [
		[0.0, {"hip_pos": Vector2(0, -36), "feet": {"F": [Vector2(5, 0), 0.0], "B": [Vector2(-5, 0), 0.0]},
			"Torso": 0.25, "ArmF": 0.4, "ArmB": 0.5, "ForeF": -0.6, "ForeB": -0.5}],
		[0.12, {"hip_pos": Vector2(0, -HIP_H), "feet": {"F": [Vector2(9, -14), -0.2], "B": [Vector2(-8, -2), 0.6]},
			"Torso": 0.08, "Head": -0.1, "ArmF": -1.95, "ArmB": -2.2, "ForeF": -0.3, "ForeB": -0.4}],
		[0.3, {"hip_pos": Vector2(0, -HIP_H), "feet": {"F": [Vector2(8, -15), -0.1], "B": [Vector2(-6, -6), 0.5]},
			"Torso": 0.05, "Head": -0.12, "ArmF": -2.05, "ArmB": -2.35, "ForeF": -0.2, "ForeB": -0.3}],
	]))
	# --- Chute (boucle avec bras qui battent légèrement) ---
	lib.add_animation("fall", _keyed("fall", 0.8, true, [
		[0.0, {"hip_pos": Vector2(0, -HIP_H), "feet": {"F": [Vector2(6, -6), -0.1], "B": [Vector2(-5, -1), 0.3]},
			"Torso": -0.04, "Head": 0.05, "ArmF": -2.05, "ArmB": -2.3, "ForeF": -0.25, "ForeB": 0.3}],
		[0.4, {"hip_pos": Vector2(0, -HIP_H), "feet": {"F": [Vector2(5, -3), -0.1], "B": [Vector2(-4, -4), 0.3]},
			"Torso": -0.06, "Head": 0.08, "ArmF": -2.2, "ArmB": -2.5, "ForeF": -0.1, "ForeB": 0.15}],
		[0.8, {"hip_pos": Vector2(0, -HIP_H), "feet": {"F": [Vector2(6, -6), -0.1], "B": [Vector2(-5, -1), 0.3]},
			"Torso": -0.04, "Head": 0.05, "ArmF": -2.05, "ArmB": -2.3, "ForeF": -0.25, "ForeB": 0.3}],
	]))
	# --- Réception légère ---
	lib.add_animation("land", _keyed("land", 0.26, false, [
		[0.0, {"hip_pos": Vector2(0, -36), "feet": {"F": [Vector2(6, 0), 0.0], "B": [Vector2(-5, 0), 0.0]},
			"Torso": 0.2, "ArmF": -0.6, "ArmB": -0.4, "ForeF": -0.8, "ForeB": -0.6}],
		[0.07, {"hip_pos": Vector2(0, -33), "feet": {"F": [Vector2(6, 0), 0.0], "B": [Vector2(-5, 0), 0.0]},
			"Torso": 0.28, "Head": -0.1, "ArmF": -0.3, "ArmB": -0.2, "ForeF": -0.9, "ForeB": -0.7}],
		[0.26, {"hip_pos": Vector2(0, -HIP_H + 1), "feet": {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]},
			"Torso": 0.03, "Head": 0.04, "ArmF": -0.3, "ArmB": 0.05, "ForeF": -1.0, "ForeB": -0.12}],
	]))
	# --- Réception lourde (grande chute) ---
	lib.add_animation("land_hard", _keyed("land_hard", 0.55, false, [
		[0.0, {"hip_pos": Vector2(0, -30), "feet": {"F": [Vector2(7, 0), 0.0], "B": [Vector2(-6, 0), 0.0]},
			"Torso": 0.55, "Head": -0.2, "ArmF": -0.9, "ArmB": -0.7, "ForeF": -0.6, "ForeB": -0.5}],
		[0.12, {"hip_pos": Vector2(0, -27), "feet": {"F": [Vector2(7, 0), 0.0], "B": [Vector2(-6, 0), 0.0]},
			"Torso": 0.7, "Head": -0.3, "ArmF": -0.6, "ArmB": -0.5, "ForeF": -0.3, "ForeB": -0.3}],
		[0.38, {"hip_pos": Vector2(0, -32), "feet": {"F": [Vector2(6, 0), 0.0], "B": [Vector2(-5, 0), 0.0]},
			"Torso": 0.45, "Head": -0.1, "ArmF": -0.4, "ArmB": -0.2, "ForeF": -0.8, "ForeB": -0.5}],
		[0.55, {"hip_pos": Vector2(0, -HIP_H + 1), "feet": {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]},
			"Torso": 0.03, "Head": 0.04, "ArmF": -0.3, "ArmB": 0.05, "ForeF": -1.0, "ForeB": -0.12}],
	]))
	# --- Suspendue à un rebord ---
	var hang_pose := {"hip_pos": Vector2(0, -HIP_H), "Torso": -0.05, "Head": -0.2,
		"ArmF": -2.66, "ForeF": -0.12, "ArmB": -2.55, "ForeB": -0.1}
	lib.add_animation("hang", _bake("hang", 2.4, 12, true, func(p):
		var d := _base_pose()
		for k in hang_pose:
			d[k] = hang_pose[k]
		var sw := sin(TAU * p)
		d["ThighF"] = -0.12 + 0.07 * sw
		d["ShinF"] = 0.25 + 0.05 * sw
		d["ThighB"] = 0.08 - 0.06 * sw
		d["ShinB"] = 0.35
		d["FootF"] = 0.35
		d["FootB"] = 0.45
		d["Torso"] = -0.05 + 0.02 * sw
		return d))
	# --- Se hisser (durée = climb_time du contrôleur : 0.62 s) ---
	lib.add_animation("climb", _keyed("climb", 0.62, false, [
		[0.0, {"hip_pos": Vector2(0, -HIP_H), "Torso": -0.05, "Head": -0.2, "ArmF": -2.66, "ForeF": -0.12,
			"ArmB": -2.55, "ForeB": -0.1, "ThighF": -0.1, "ShinF": 0.3, "ThighB": 0.1, "ShinB": 0.35}],
		[0.2, {"hip_pos": Vector2(0, -HIP_H), "Torso": 0.1, "Head": -0.1, "ArmF": -2.0, "ForeF": -1.5,
			"ArmB": -1.9, "ForeB": -1.4, "ThighF": -0.7, "ShinF": 1.1, "ThighB": -0.2, "ShinB": 0.9}],
		[0.36, {"hip_pos": Vector2(0, -HIP_H), "Torso": 0.6, "Head": 0.1, "ArmF": -0.5, "ForeF": -0.2,
			"ArmB": -0.45, "ForeB": -0.2, "ThighF": -1.7, "ShinF": 2.0, "ThighB": 0.1, "ShinB": 0.6, "FootF": 0.3}],
		[0.5, {"hip_pos": Vector2(0, -36), "Torso": 0.35, "Head": 0.0, "ArmF": -0.3, "ForeF": -0.5,
			"ArmB": -0.2, "ForeB": -0.4, "feet": {"F": [Vector2(6, 0), 0.0], "B": [Vector2(-9, -4), 0.4]}}],
		[0.62, {"hip_pos": Vector2(0, -HIP_H + 1), "Torso": 0.04, "Head": 0.04, "ArmF": -0.3, "ForeF": -1.0,
			"ArmB": 0.05, "ForeB": -0.12, "feet": {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]}}],
	]))

	# --- Accroupie / à quatre pattes (cachée) ---
	var crouch_pose := {"hip_pos": Vector2(-4, -22), "Torso": 1.15, "Head": -0.85,
		"ArmF": -0.35, "ForeF": 0.1, "ArmB": -0.25, "ForeB": 0.15}
	lib.add_animation("crouch", _bake("crouch", 3.0, 8, true, func(p):
		var d := _base_pose()
		for k in crouch_pose:
			d[k] = crouch_pose[k]
		d["hip_pos"] = Vector2(-4, -22 + 0.5 * sin(TAU * p))
		_apply_legs(d, {"F": [Vector2(4, 0), 0.0], "B": [Vector2(-12, 0), 0.6]})
		return d))
	lib.add_animation("crawl", _bake("crawl", 0.9, 12, true, (func(p):
		var d := _base_pose()
		for k in crouch_pose:
			d[k] = crouch_pose[k]
		var sw := sin(TAU * p)
		d["hip_pos"] = Vector2(-4, -21 + 0.8 * cos(TAU * 2.0 * p))
		_apply_legs(d, {"F": [Vector2(3 + 5 * sw, 0), 0.0], "B": [Vector2(-12 - 5 * sw, 0), 0.6]})
		d["ArmF"] = -0.35 - 0.3 * sw
		d["ArmB"] = -0.25 + 0.3 * sw
		return d), [[0.0, 0.3], [0.5, 0.3]]))

	# --- Lancer (bras avant : armé derrière, puis fouetté vers l'avant-haut) ---
	lib.add_animation("throw", _keyed("throw", 0.42, false, [
		[0.0, {"hip_pos": Vector2(0, -HIP_H + 1), "feet": {"F": [Vector2(6, 0), 0.0], "B": [Vector2(-6, 0), 0.0]},
			"Torso": -0.12, "Head": 0.0, "ArmF": 1.4, "ForeF": -0.9, "ArmB": -0.4, "ForeB": -0.4}],
		[0.17, {"hip_pos": Vector2(0, -HIP_H + 1.5), "feet": {"F": [Vector2(7, 0), 0.0], "B": [Vector2(-6, 0), 0.0]},
			"Torso": 0.22, "Head": -0.15, "ArmF": -2.3, "ForeF": -0.2, "ArmB": 0.5, "ForeB": -0.3}],
		[0.42, {"hip_pos": Vector2(0, -HIP_H + 1), "feet": {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]},
			"Torso": 0.04, "Head": 0.0, "ArmF": -0.6, "ForeF": -0.6, "ArmB": 0.1, "ForeB": -0.12}],
	]))
	# --- Ramasser (accroupie, la main va au sol) ---
	lib.add_animation("pickup", _keyed("pickup", 0.5, false, [
		[0.0, {"hip_pos": Vector2(0, -HIP_H + 1), "feet": {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]},
			"Torso": 0.05, "ArmF": -0.3, "ForeF": -0.8}],
		[0.24, {"hip_pos": Vector2(-2, -27), "feet": {"F": [Vector2(8, 0), 0.0], "B": [Vector2(-7, 0), 0.35]},
			"Torso": 0.95, "Head": -0.5, "ArmF": -0.55, "ForeF": -0.25, "ArmB": 0.3, "ForeB": -0.3}],
		[0.5, {"hip_pos": Vector2(0, -HIP_H + 1), "feet": {"F": [Vector2(4.5, 0), 0.0], "B": [Vector2(-3.5, 0), 0.0]},
			"Torso": 0.03, "Head": 0.05, "ArmF": -0.3, "ForeF": -1.05, "ArmB": 0.06, "ForeB": -0.12}],
	]))

	anim.add_animation_library("", lib)
	anim.playback_default_blend_time = 0.14
	# Fondus spécifiques
	for pair in [["jump", "fall", 0.25], ["fall", "land", 0.05], ["fall", "land_hard", 0.04],
			["run", "walk", 0.25], ["walk", "run", 0.25], ["idle", "walk", 0.18], ["hang", "climb", 0.05],
			["climb", "idle", 0.08], ["fall", "hang", 0.06], ["jump", "hang", 0.06], ["run", "jump", 0.06],
			["walk", "jump", 0.06], ["idle", "jump", 0.06]]:
		anim.set_blend_time(pair[0], pair[1], pair[2])


## Joue une animation (sans la relancer si elle tourne déjà).
func play(anim_name: String, speed := 1.0, blend := -1.0) -> void:
	if anim == null:
		return
	if anim.current_animation != anim_name:
		anim.play(anim_name, blend)
	anim.speed_scale = speed


## Position (monde) de la main avant : là où elle tient la balle / le collier.
func hand_position() -> Vector2:
	if not _bones.has("ForeF"):
		return global_position
	return _bones["ForeF"].to_global(Vector2(1.5, FOREARM + 6.0))


func current() -> String:
	return anim.current_animation if anim else ""


func _on_step(strength: float) -> void:
	footstep.emit(strength)


# =============================================================================
# COUCHE PROCÉDURALE : ressorts (cheveux, pull, collier) + demi-tour
# =============================================================================
func set_facing(f: float) -> void:
	facing = f


func _spring(s: Vector2, v: Vector2, target: Vector2, k: float, damp: float, dt: float) -> Array:
	var acc := (target - s) * k - v * damp
	v += acc * dt
	s += v * dt
	return [s, v]


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _hair == null:
		return
	delta = minf(delta, 0.05)
	# Demi-tour : on écrase l'échelle X en passant par 0 -> effet de rotation rapide.
	_turn_scale = move_toward(_turn_scale, facing, delta / 0.09)
	scale.x = _turn_scale if absf(_turn_scale) > 0.08 else 0.08 * signf(facing)

	var fwd := body_velocity.x * facing   # vitesse vers l'avant (repère local)
	var vy := body_velocity.y

	# Cheveux : traînent vers l'arrière avec la vitesse, montent quand elle tombe.
	var hair_target := Vector2(clampf(-fwd * 0.016, -4.0, 4.0), clampf(-vy * 0.006, -5.0, 3.0))
	var r := _spring(_hair_s, _hair_v, hair_target, 160.0, 9.0, delta)
	_hair_s = r[0]
	_hair_v = r[1]
	var hp := PackedVector2Array()
	for i in _hair_base.size():
		var p := _hair_base[i]
		var w := clampf((p.y + 18.0) / 18.0, 0.0, 1.0)   # 0 en haut du crâne, 1 en bas
		hp.append(p + _hair_s * w * w)
	_hair.polygon = hp

	# Bas du pull : flotte en arrière et se soulève en chute.
	var hem_target := Vector2(clampf(-fwd * 0.018, -4.5, 3.0), clampf(-vy * 0.004, -3.5, 1.0))
	r = _spring(_hem_s, _hem_v, hem_target, 120.0, 7.0, delta)
	_hem_s = r[0]
	_hem_v = r[1]
	var sp := PackedVector2Array()
	for i in _sweater_base.size():
		var p := _sweater_base[i]
		var w := clampf((p.y + 4.0) / 18.0, 0.0, 1.0)
		sp.append(p + _hem_s * w)
	_sweater.polygon = sp

	# Collier : pend toujours vers le bas, balance avec l'inertie.
	if _collar and _collar.visible:
		var parent_rot: float = _bones["Torso"].rotation + _bones["ArmF"].rotation + _bones["ForeF"].rotation
		var target := clampf(-fwd * 0.004, -0.6, 0.6)
		var acc := (target - _collar_a) * 90.0 - _collar_va * 5.0
		_collar_va += acc * delta
		_collar_a += _collar_va * delta
		_collar.rotation = -parent_rot + _collar_a
