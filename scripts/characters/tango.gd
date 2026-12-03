## Contrôleur de Tango (PNJ dans le prologue, jouable au chapitre 4).
##
## Comportement simple, en machine à états :
## - FOLLOW : reste près de la fille, un peu devant elle (il est impatient)
## - SIT    : s'assoit quand elle ne bouge plus depuis un moment
## - SNIFF  : renifle le sol de temps en temps (vie, curiosité)
## - FETCH  : va chercher une cible (la balle), la rapporte
## Il saute tout seul les petits obstacles et se téléporte s'il est largué
## hors écran (évite qu'il reste coincé).
class_name Tango
extends CharacterBody2D

enum State { FOLLOW, SIT, SNIFF, FETCH, RETURN, CUTSCENE }

@export var follow_target_path: NodePath
@export var trot_speed := 120.0
@export var run_speed := 260.0
@export var accel := 900.0
@export var gravity := 1600.0
@export var jump_velocity := 430.0

@onready var rig: TangoRig = $Rig

var state := State.FOLLOW
var facing := 1.0
var target: Node2D
var fetch_target: Node2D
var _idle_time := 0.0
var _sniff_time := 0.0
var _next_sniff := 6.0
var _ahead_side := 1.0
var _stuck := 0.0

signal fetched(item: Node2D)


func _ready() -> void:
	target = get_node_or_null(follow_target_path)


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var goal_x := global_position.x
	var want_speed := 0.0
	match state:
		State.FOLLOW, State.SIT, State.SNIFF:
			var tv: Vector2 = target.velocity if "velocity" in target else Vector2.ZERO
			if absf(tv.x) > 20.0:
				_ahead_side = signf(tv.x)
			# Se place un peu devant la fille, du côté où elle va.
			goal_x = target.global_position.x + _ahead_side * 55.0
			var dist := goal_x - global_position.x
			if absf(dist) > 18.0:
				want_speed = signf(dist) * (run_speed if absf(dist) > 160.0 else trot_speed)
				state = State.FOLLOW
				_idle_time = 0.0
			else:
				_idle_time += delta
				_update_idle(delta)
			# Largué (hors écran) : il réapparaît derrière elle.
			if absf(target.global_position.x - global_position.x) > 1100.0:
				global_position = target.global_position + Vector2(-_ahead_side * 400.0, -40.0)
				reset_physics_interpolation()
		State.FETCH:
			if is_instance_valid(fetch_target):
				var d := fetch_target.global_position.x - global_position.x
				want_speed = signf(d) * run_speed
				if absf(d) < 14.0:
					fetched.emit(fetch_target)
					state = State.RETURN
		State.RETURN:
			var d := target.global_position.x - global_position.x
			want_speed = signf(d) * run_speed
			if absf(d) < 50.0:
				state = State.FOLLOW
		State.CUTSCENE:
			pass

	velocity.x = move_toward(velocity.x, want_speed, accel * delta)
	if absf(velocity.x) > 5.0:
		facing = signf(velocity.x)
	if is_on_floor():
		# Petit obstacle devant : il saute par-dessus.
		if absf(velocity.x) > 40.0 and is_on_wall():
			velocity.y = -jump_velocity
	else:
		velocity.y = minf(velocity.y + gravity * delta, 900.0)
	move_and_slide()
	# Bloqué contre un mur trop haut pour lui (il ne grimpe pas) : après un
	# moment, il "trouve un passage" et réapparaît près de la fille.
	if is_on_wall() and absf(want_speed) > 0.0 and absf(target.global_position.x - global_position.x) > 80.0:
		_stuck += delta
		if _stuck > 1.2:
			global_position = target.global_position + Vector2(-_ahead_side * 60.0, -10.0)
			reset_physics_interpolation()
			_stuck = 0.0
	else:
		_stuck = 0.0
	_animate()


func _update_idle(delta: float) -> void:
	if _idle_time > 3.5:
		state = State.SIT
	elif _idle_time > 1.0:
		_sniff_time += delta
		if _sniff_time > _next_sniff:
			state = State.SNIFF
			if _sniff_time > _next_sniff + 2.0:
				_sniff_time = 0.0
				_next_sniff = randf_range(4.0, 9.0)
				state = State.FOLLOW


func fetch(item: Node2D) -> void:
	fetch_target = item
	state = State.FETCH


func _animate() -> void:
	rig.facing = facing
	rig.body_velocity = velocity
	var sp := absf(velocity.x)
	if not is_on_floor():
		rig.play("jump")
	elif sp > 170.0:
		rig.play("run", clampf(sp / TangoRig.RUN_SPEED, 0.6, 1.3))
		rig.excitement = 1.0
	elif sp > 10.0:
		rig.play("trot", clampf(sp / TangoRig.TROT_SPEED, 0.5, 1.4))
		rig.excitement = 0.8
	elif state == State.SIT:
		rig.play("sit")
		rig.excitement = 0.5
	elif state == State.SNIFF:
		rig.play("sniff")
		rig.excitement = 0.6
	else:
		rig.play("idle")
		rig.excitement = 0.7


func bark() -> void:
	rig.play("bark")
