## Particules d'ambiance qui suivent la caméra : feuilles mortes, poussière,
## pluie. Les particules sont émises dans le MONDE (local_coords = false) :
## une fois lâchées, elles ne suivent plus la caméra, ce qui est naturel.
class_name AmbientParticles
extends Node2D

enum Weather { AUTUMN, RAIN, DUST }

@export var weather := Weather.AUTUMN
@export var leaf_color := Color(0.05, 0.06, 0.08, 1.0)
@export var intensity := 1.0
@export var area := Vector2(2600, 1400)

var _cam: Camera2D
var _systems: Array[CPUParticles2D] = []


func _ready() -> void:
	match weather:
		Weather.AUTUMN:
			_make_leaves(int(36 * intensity), 0.8, 1.0, leaf_color, 10)   # premier plan
			_make_leaves(int(30 * intensity), 0.45, 0.6, leaf_color.lerp(Palette.PARK_MIST, 0.25), -1)  # plus loin
		Weather.RAIN:
			_make_rain()
		Weather.DUST:
			pass


func _process(_delta: float) -> void:
	if _cam == null:
		_cam = get_viewport().get_camera_2d()
	if _cam:
		global_position = _cam.get_screen_center_position()


func _make_leaves(amount: int, scale_k: float, speed_k: float, col: Color, z: int) -> void:
	var p := CPUParticles2D.new()
	p.amount = maxi(amount, 1)
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.local_coords = false
	p.texture = FxTextures.leaf(16)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(area.x * 0.5, 40)
	p.position = Vector2(200, -area.y * 0.5)
	p.direction = Vector2(-1, 0.6)
	p.spread = 25.0
	p.gravity = Vector2(-12, 28) * speed_k
	p.initial_velocity_min = 20.0 * speed_k
	p.initial_velocity_max = 60.0 * speed_k
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.5 * scale_k
	p.scale_amount_max = 1.0 * scale_k
	p.damping_min = 2.0
	p.damping_max = 6.0
	p.color = col
	# Les feuilles "voltigent" : orbite = petit mouvement circulaire
	p.orbit_velocity_min = -0.02
	p.orbit_velocity_max = 0.02
	p.z_index = z
	p.light_mask = 1
	add_child(p)
	_systems.append(p)


func _make_rain() -> void:
	var p := CPUParticles2D.new()
	p.amount = int(500 * intensity)
	p.lifetime = 1.2
	p.preprocess = 1.2
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(area.x * 0.5, 20)
	p.position = Vector2(150, -area.y * 0.55)
	p.direction = Vector2(-0.15, 1)
	p.spread = 2.0
	p.gravity = Vector2(0, 900)
	p.initial_velocity_min = 900.0
	p.initial_velocity_max = 1100.0
	p.texture = FxTextures.streak()
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.color = Color(Palette.STREET_REFLECT.lightened(0.35), 0.4)
	p.z_index = 10
	add_child(p)
	_systems.append(p)
