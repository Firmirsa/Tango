## IA du Rabatteur.
##
## Machine à états :
##   PATROL      : fait des allers-retours entre deux points, s'arrête aux bouts.
##   INVESTIGATE : a entendu un bruit -> marche vers l'endroit en y braquant sa lampe.
##   SEARCH      : fouille sur place (la tête balaie), puis reprend sa ronde.
##   CHASE       : l'a vue -> court vers elle. S'il la touche : capture.
##
## Voir = être dans le faisceau de la frontale, à portée, sans obstacle entre
## eux (un rayon "raycast" le vérifie) et sans être cachée.
## Entendre = un bruit (signal Game.noise) dont le rayon l'atteint.
class_name Rabatteur
extends CharacterBody2D

enum State { PATROL, INVESTIGATE, SEARCH, CHASE, CAPTURE, IDLE }

@export var patrol_a := Vector2.ZERO        ## bornes de la ronde (coordonnées monde, x seulement utile)
@export var patrol_b := Vector2.ZERO
@export var start_state := State.PATROL
@export var pause_at_ends := 2.5
@export var gravity := 1800.0
@export var spot_time := 0.3                ## temps dans le faisceau avant de la repérer
@export var target_path: NodePath

@onready var rig: RabatteurRig = $Rig

var state := State.PATROL
var target: Girl
var facing := 1.0
var _goal_x := 0.0
var _wait := 0.0
var _search_t := 0.0
var _spot := 0.0
var _lost := 0.0
var _last_seen := Vector2.ZERO
var _noise_pos := Vector2.ZERO
var _start_pos := Vector2.ZERO
var _radio_cd := 0.0

signal spotted
signal captured


func _ready() -> void:
	target = get_node_or_null(target_path)
	_start_pos = global_position
	state = start_state
	_goal_x = patrol_b.x if patrol_b != Vector2.ZERO else global_position.x
	Game.noise.connect(_on_noise)
	Game.player_respawned.connect(_reset)
	rig.step.connect(_on_step)


func _reset() -> void:
	global_position = _start_pos
	reset_physics_interpolation()
	state = start_state
	_spot = 0.0
	_goal_x = patrol_b.x if patrol_b != Vector2.ZERO else global_position.x
	rig.head_aim = 0.0


func _physics_process(delta: float) -> void:
	_radio_cd = maxf(_radio_cd - delta, 0.0)
	var speed := 0.0
	match state:
		State.IDLE:
			rig.play("idle")
		State.PATROL:
			rig.head_aim = lerpf(rig.head_aim, 0.0, delta * 2.0)
			if _wait > 0.0:
				_wait -= delta
				rig.play("idle")
				if _wait <= 0.0:
					_goal_x = patrol_a.x if absf(_goal_x - patrol_b.x) < 1.0 else patrol_b.x
			else:
				speed = _walk_to(_goal_x, RabatteurRig.WALK_SPEED)
				if speed == 0.0:
					_wait = pause_at_ends
		State.INVESTIGATE:
			_aim_head_at(_noise_pos, delta)
			speed = _walk_to(_noise_pos.x, RabatteurRig.WALK_SPEED * 1.15, 40.0)
			if speed == 0.0:
				state = State.SEARCH
				_search_t = 4.0
		State.SEARCH:
			rig.head_aim = lerpf(rig.head_aim, 0.0, delta * 2.0)
			rig.play("search")
			_search_t -= delta
			# Il se retourne à mi-fouille
			if _search_t < 2.0 and _search_t + delta >= 2.0:
				facing = -facing
			if _search_t <= 0.0:
				state = State.PATROL
				_radio("radio")
		State.CHASE:
			_aim_head_at(target.global_position + Vector2(0, -40), delta)
			speed = _walk_to(target.global_position.x, RabatteurRig.RUN_SPEED, 0.0)
			if _can_see_target():
				_last_seen = target.global_position
				_lost = 0.0
			else:
				_lost += delta
				if _lost > 2.5:
					state = State.INVESTIGATE
					_noise_pos = _last_seen
			if not target.is_hidden and global_position.distance_to(target.global_position) < 48.0:
				_capture()
		State.CAPTURE:
			speed = 0.0

	velocity.x = move_toward(velocity.x, speed, 900.0 * delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, 1000.0)
	else:
		velocity.y = 0.0
	move_and_slide()
	rig.facing = facing

	if state in [State.PATROL, State.INVESTIGATE, State.SEARCH, State.IDLE]:
		_check_vision(delta)


## Marche vers x. Renvoie la vitesse (0 = arrivé).
func _walk_to(x: float, spd: float, tolerance := 6.0) -> float:
	var d := x - global_position.x
	if absf(d) <= tolerance:
		if state != State.CHASE:
			rig.play("idle")
		return 0.0
	facing = signf(d)
	rig.play("run" if spd > RabatteurRig.WALK_SPEED * 1.5 else "walk", clampf(spd / (RabatteurRig.RUN_SPEED if spd > RabatteurRig.WALK_SPEED * 1.5 else RabatteurRig.WALK_SPEED), 0.6, 1.3))
	return signf(d) * spd


func _aim_head_at(pos: Vector2, delta: float) -> void:
	var to := pos - rig.lamp_origin()
	# Angle vertical voulu (dans le repère "face") : limité pour rester naturel
	var want := clampf(atan2(to.y, absf(to.x)), -0.5, 0.6)
	rig.head_aim = lerpf(rig.head_aim, want, delta * 3.0)


func _can_see_target() -> bool:
	if target == null or target.is_hidden:
		return false
	var origin := rig.lamp_origin()
	var chest := target.global_position + Vector2(0, -50)
	var to := chest - origin
	if to.length() > rig.beam_length:
		return false
	if absf(rig.lamp_direction().angle_to(to)) > rig.beam_half_angle * 1.15:
		return false
	var q := PhysicsRayQueryParameters2D.create(origin, chest, 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _check_vision(delta: float) -> void:
	if _can_see_target():
		_spot += delta
		if _spot >= spot_time:
			_start_chase()
	else:
		_spot = maxf(_spot - delta * 0.5, 0.0)
	# Trop près, même dans le dos : il la sent / l'entend respirer.
	if target and not target.is_hidden and global_position.distance_to(target.global_position) < 60.0:
		_start_chase()


func _start_chase() -> void:
	if state == State.CHASE:
		return
	state = State.CHASE
	_lost = 0.0
	_last_seen = target.global_position
	_radio("radio")
	spotted.emit()


func _on_noise(pos: Vector2, radius: float) -> void:
	if state in [State.CHASE, State.CAPTURE]:
		return
	if global_position.distance_to(pos) <= radius:
		_noise_pos = pos
		if state != State.INVESTIGATE:
			_radio("radio")
		state = State.INVESTIGATE


func _capture() -> void:
	state = State.CAPTURE
	velocity.x = 0.0
	rig.play("grab")
	captured.emit()
	target.set_cutscene(true)
	await get_tree().create_timer(0.35).timeout
	await Game.kill_player(target)


func _radio(sound: String) -> void:
	if _radio_cd > 0.0:
		return
	_radio_cd = 1.5
	Sfx.play_at(self, sound, global_position + Vector2(0, -120), -10.0, randf_range(0.95, 1.05), 1400.0)


func _on_step() -> void:
	Sfx.play_at(self, "boot_step", global_position, -12.0 if state != State.CHASE else -6.0, randf_range(0.85, 1.0), 1600.0)
