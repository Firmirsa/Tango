## Caméra qui suit la fille en douceur, avec un léger décalage vers l'avant
## (on voit mieux là où on va), et qui ne suit la hauteur que quand c'est utile
## (pas de tremblote à chaque saut).
##
## Concept : "lissage exponentiel". À chaque image on fait
##     pos = lerp(pos, cible, 1 - exp(-vitesse * dt))
## Ça donne un suivi doux et indépendant du nombre d'images par seconde.
class_name FollowCamera
extends Camera2D

@export var target_path: NodePath
@export var look_ahead := 130.0
@export var look_ahead_speed := 1.4
@export var vertical_offset := -185.0
@export var smooth_x := 3.2
@export var smooth_y := 2.4
## Zones de cadrage cinématique : un Area2D avec la meta "camera_zoom" / "camera_offset"
@export var base_zoom := 1.0

var target: Node2D
var _ahead := 0.0
var _ground_y := 0.0
var _shake := 0.0
var _shake_t := 0.0
var _zoom_target := 1.0
var _extra_offset := Vector2.ZERO
var _extra_offset_target := Vector2.ZERO


func _ready() -> void:
	target = get_node_or_null(target_path)
	_zoom_target = base_zoom
	zoom = Vector2.ONE * base_zoom
	if target:
		_ground_y = target.global_position.y
		global_position = target.global_position + Vector2(0, vertical_offset)
		if target.has_signal("landed"):
			target.landed.connect(_on_target_landed)
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var vel: Vector2 = target.velocity if "velocity" in target else Vector2.ZERO
	var facing: float = target.facing if "facing" in target else 1.0
	# Décalage avant : plus fort quand elle bouge.
	var moving := clampf(absf(vel.x) / 185.0, 0.0, 1.0)
	var ahead_target := facing * look_ahead * lerpf(0.35, 1.0, moving)
	_ahead = lerpf(_ahead, ahead_target, 1.0 - exp(-look_ahead_speed * delta))

	# Hauteur : on se cale sur le sol quand elle y est ; en l'air on ne suit
	# que si elle descend sous ce niveau ou monte franchement.
	var on_floor: bool = target.is_on_floor() if target.has_method("is_on_floor") else true
	var ty := target.global_position.y
	if on_floor or ty > _ground_y + 40.0 or ty < _ground_y - 180.0:
		_ground_y = lerpf(_ground_y, ty, 1.0 - exp(-6.0 * delta)) if not on_floor else ty

	_extra_offset = _extra_offset.lerp(_extra_offset_target, 1.0 - exp(-1.5 * delta))
	var desired := Vector2(target.global_position.x + _ahead, _ground_y + vertical_offset) + _extra_offset
	var pos := global_position
	pos.x = lerpf(pos.x, desired.x, 1.0 - exp(-smooth_x * delta))
	pos.y = lerpf(pos.y, desired.y, 1.0 - exp(-smooth_y * delta))
	global_position = pos

	var z := lerpf(zoom.x, _zoom_target, 1.0 - exp(-1.2 * delta))
	zoom = Vector2(z, z)

	# Secousse (atterrissage lourd, camionnette...)
	if _shake > 0.0:
		_shake_t += delta * 30.0
		_shake = maxf(_shake - delta * 18.0, 0.0)
		offset = Vector2(sin(_shake_t * 1.3), cos(_shake_t * 1.7)) * _shake
	else:
		offset = Vector2.ZERO


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Cadrage cinématique (zoom + décalage), utilisé par les moments clés.
func frame(zoom_level: float, extra_offset := Vector2.ZERO) -> void:
	_zoom_target = zoom_level
	_extra_offset_target = extra_offset


func reset_frame() -> void:
	_zoom_target = base_zoom
	_extra_offset_target = Vector2.ZERO


func _on_target_landed(impact: float) -> void:
	if impact > 600.0:
		shake(remap(impact, 600.0, 950.0, 2.0, 7.0))
