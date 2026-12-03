## Contrôleur de la fille : déplacements "lourds" et précis.
##
## Concepts :
## - CharacterBody2D : un corps qu'on déplace nous-mêmes avec move_and_slide().
##   On règle `velocity`, Godot gère les collisions et les pentes.
## - Machine à états : la fille est dans UN état à la fois (au sol, en l'air,
##   suspendue, en train de se hisser, de pousser...). Chaque état a sa logique.
##   C'est beaucoup plus lisible qu'une pile de if.
## - Coyote time : on peut encore sauter quelques centièmes de seconde après
##   avoir quitté le bord (sinon on a l'impression que le saut "n'a pas pris").
## - Jump buffer : si on appuie sur saut juste AVANT d'atterrir, le saut part
##   quand même à l'atterrissage.
## - Saut à hauteur variable : relâcher le bouton tôt coupe la montée.
class_name Girl
extends CharacterBody2D

enum State { GROUND, AIR, HANG, CLIMB, PUSH, LAND_HARD, ACTION, HIDE, CUTSCENE }

@export_group("Déplacement")
@export var run_speed := 185.0
@export var walk_speed := 72.0
@export var ground_accel := 760.0      ## inertie au démarrage
@export var ground_decel := 1150.0     ## freinage
@export var turn_accel := 1700.0       ## demi-tour (plus nerveux)
@export var air_accel := 800.0
@export var air_decel := 150.0
@export_group("Saut")
@export var jump_velocity := 470.0
@export var gravity_up := 1350.0
@export var gravity_down := 2050.0
@export var jump_cut := 0.6           ## multiplicateur si on relâche tôt
@export var max_fall := 950.0
@export var coyote_time := 0.1
@export var jump_buffer := 0.13
@export var hard_land_speed := 760.0
@export_group("Rebords")
@export var hang_offset := Vector2(-15, 92)   ## pieds par rapport au coin du rebord
@export var ledge_band := Vector2(-110, -70)  ## hauteur du rebord / pieds acceptée
@export var climb_time := 0.62
@export_group("Pousser")
@export var push_speed := 62.0
@export var pull_speed := 52.0
@export_group("Lancer")
@export var throw_velocity := Vector2(320, -340)
@export var pickup_reach := 38.0
@export_group("")
@export var has_collar := true:
	set(v):
		has_collar = v
		if is_node_ready():
			rig.has_collar = v

@onready var rig: GirlRig = $Rig
@onready var shape: CollisionShape2D = $CollisionShape2D

var state := State.GROUND
var facing := 1.0
var input_x := 0.0
var _coyote := 0.0
var _buffer := 0.0
var _jump_held_cut := false
var _ledge_cooldown := 0.0
var _land_timer := 0.0
var _fall_speed := 0.0
var _ledge := Vector2.ZERO
var _box: PushBox = null
var _sfx := {}
var _shadow: Sprite2D

signal landed(impact: float)
signal threw(item: Node2D)
signal picked_up(kind: String)

var held: Node2D = null          ## objet tenu (la balle)
## Cachée (sous une voiture, dans l'ombre d'une cachette) : invisible pour les ennemis.
var is_hidden := false
var _hide_zone: Node = null
var _action_t := 0.0
var _action_fire := 0.0          ## moment où l'action "agit" (lâcher, attraper)
var _action_cb: Callable


func _ready() -> void:
	rig.has_collar = has_collar
	rig.footstep.connect(_on_footstep)
	_setup_audio()
	# Ombre de contact au sol : ancre le perso dans le décor.
	_shadow = Sprite2D.new()
	_shadow.texture = FxTextures.radial(128, 1.4)
	_shadow.modulate = Color(0, 0, 0, 0.55)
	_shadow.z_index = 4
	_shadow.top_level = true
	add_child(_shadow)
	Game.set_checkpoint(global_position)


# =============================================================================
# BOUCLE PHYSIQUE
# =============================================================================
func _physics_process(delta: float) -> void:
	input_x = Input.get_axis("move_left", "move_right")
	_buffer = maxf(_buffer - delta, 0.0)
	_ledge_cooldown = maxf(_ledge_cooldown - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_buffer = jump_buffer
	if Input.is_action_just_pressed("grab") and state == State.GROUND and is_on_floor():
		_try_interact()

	match state:
		State.GROUND, State.AIR:
			_state_move(delta)
		State.HANG:
			_state_hang(delta)
		State.CLIMB:
			pass  # piloté par un Tween
		State.PUSH:
			_state_push(delta)
		State.LAND_HARD:
			_state_land_hard(delta)
		State.ACTION:
			_state_action(delta)
		State.HIDE:
			_state_hide(delta)
		State.CUTSCENE:
			velocity.x = move_toward(velocity.x, 0.0, ground_decel * delta)
			velocity.y = minf(velocity.y + gravity_down * delta, max_fall)
			move_and_slide()

	rig.body_velocity = velocity
	rig.set_facing(facing)
	_update_animation()
	_update_shadow()
	# Cachée : elle passe dans l'ombre (repère visuel clair, sans interface).
	var k := 0.42 if is_hidden else 1.0
	rig.modulate = rig.modulate.lerp(Color(k, k, k * 1.08, 1.0), clampf(delta * 6.0, 0.0, 1.0))


func _update_shadow() -> void:
	var hit := _ray(global_position + Vector2(0, -4), global_position + Vector2(0, 240))
	if hit.is_empty():
		_shadow.visible = false
		return
	_shadow.visible = true
	var h: float = hit.position.y - global_position.y
	var k := clampf(1.0 - h / 240.0, 0.0, 1.0)
	_shadow.global_position = hit.position + Vector2(0, 1)
	_shadow.scale = Vector2(0.36, 0.06) * lerpf(0.5, 1.0, k)
	_shadow.modulate.a = 0.55 * k


func _state_move(delta: float) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = coyote_time
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	# --- Horizontal : accélération / inertie ---
	var walking := Input.is_action_pressed("walk") or absf(input_x) < 0.6
	var max_speed := walk_speed if walking else run_speed
	var target := signf(input_x) * max_speed if absf(input_x) > 0.1 else 0.0
	var accel: float
	if on_floor:
		if target == 0.0:
			accel = ground_decel
		elif signf(target) != signf(velocity.x) and absf(velocity.x) > 10.0:
			accel = turn_accel
		else:
			accel = ground_accel
	else:
		accel = air_accel if target != 0.0 else air_decel
	velocity.x = move_toward(velocity.x, target, accel * delta)

	if absf(input_x) > 0.1:
		facing = signf(input_x)

	# --- Saut ---
	if _buffer > 0.0 and _coyote > 0.0:
		_jump()

	# --- Gravité : plus forte en descente (saut moins "flottant") ---
	if not on_floor:
		var g := gravity_up if velocity.y < 0.0 else gravity_down
		velocity.y = minf(velocity.y + g * delta, max_fall)
		# Saut variable : relâcher coupe la montée (une seule fois).
		if velocity.y < 0.0 and not Input.is_action_pressed("jump") and not _jump_held_cut:
			velocity.y *= jump_cut
			_jump_held_cut = true
		_fall_speed = maxf(_fall_speed, velocity.y)

	var vx_intent := velocity.x
	move_and_slide()
	# En l'air contre un mur (ex : sauter sur une caisse collée), on garde
	# l'élan horizontal : dès qu'on dépasse l'arête, on passe par-dessus.
	if not is_on_floor() and is_on_wall() and signf(vx_intent) == signf(input_x):
		velocity.x = vx_intent

	var now_floor := is_on_floor()
	# velocity.y >= 0 : on ne "retouche" pas le sol dans la frame même du saut.
	if now_floor and state == State.AIR and velocity.y >= 0.0:
		_on_land()
	elif not now_floor and state == State.GROUND:
		state = State.AIR
		_fall_speed = 0.0
	if state == State.AIR:
		_try_ledge_grab()
	elif state == State.GROUND:
		_try_start_push()
		if Input.is_action_just_pressed("move_down"):
			_try_hide()


func _jump() -> void:
	velocity.y = -jump_velocity
	_buffer = 0.0
	_coyote = 0.0
	_jump_held_cut = false
	_fall_speed = 0.0
	state = State.AIR
	_play_sfx("jump", -10.0)


func _on_land() -> void:
	var impact := _fall_speed
	_fall_speed = 0.0
	landed.emit(impact)
	if impact > hard_land_speed:
		state = State.LAND_HARD
		_land_timer = 0.42
		velocity.x *= 0.2
		rig.play("land_hard", 1.0, 0.04)
		_play_sfx("land", -2.0)
		Game.make_noise(global_position, 520.0)
	else:
		state = State.GROUND
		if impact > 250.0:
			rig.play("land", 1.0, 0.05)
			_land_timer = 0.16
			_play_sfx("land", lerpf(-16.0, -6.0, impact / hard_land_speed))


func _state_land_hard(delta: float) -> void:
	_land_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, ground_decel * delta)
	velocity.y = minf(velocity.y + gravity_down * delta, max_fall)
	move_and_slide()
	if _land_timer <= 0.0:
		state = State.GROUND


# =============================================================================
# REBORDS : s'accrocher et se hisser
# =============================================================================
func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(from, to, 1 | 4, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q)


func _try_ledge_grab() -> void:
	if _ledge_cooldown > 0.0 or velocity.y < -260.0:
		return
	# Il faut aller vers le mur (ou au moins regarder vers lui en appuyant).
	if input_x * facing < 0.3:
		return
	var o := global_position
	var dir := facing
	# 1. Un mur devant, à hauteur de poitrine ?
	var wall := _ray(o + Vector2(0, -64), o + Vector2(dir * 30, -64))
	if wall.is_empty():
		return
	var wall_x: float = wall.position.x
	# 2. Le dessus du mur, juste derrière l'arête.
	var px := wall_x + dir * 5.0
	var top := _ray(Vector2(px, o.y + ledge_band.x - 8.0), Vector2(px, o.y - 60.0))
	if top.is_empty() or top.normal.y > -0.7:
		return
	var ledge_y: float = top.position.y
	var rel := ledge_y - o.y
	if rel < ledge_band.x or rel > ledge_band.y:
		return
	# 3. Rien au-dessus de la tête au moment de s'accrocher.
	if not _ray(o + Vector2(0, -60), Vector2(o.x, ledge_y - 6.0)).is_empty():
		return
	_ledge = Vector2(wall_x, ledge_y)
	state = State.HANG
	velocity = Vector2.ZERO
	global_position = Vector2(wall_x + dir * hang_offset.x, ledge_y + hang_offset.y)
	reset_physics_interpolation()
	_play_sfx("grab", -8.0)


func _state_hang(_delta: float) -> void:
	velocity = Vector2.ZERO
	var up := Input.is_action_just_pressed("move_up") or _buffer > 0.0
	var away := input_x * facing < -0.5
	if Input.is_action_just_pressed("move_down"):
		_drop_from_ledge()
	elif up and away:
		# Saut en arrière depuis le rebord.
		_drop_from_ledge()
		facing = -facing
		velocity = Vector2(facing * 150.0, -jump_velocity * 0.75)
		_jump_held_cut = false
	elif up or (input_x * facing > 0.5 and Input.is_action_pressed("move_up")):
		_climb()


func _drop_from_ledge() -> void:
	state = State.AIR
	_ledge_cooldown = 0.35
	_buffer = 0.0
	_fall_speed = 0.0
	global_position.x -= facing * 2.0


func _can_stand_at(pos: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape.shape
	q.transform = Transform2D(0.0, pos + shape.position)
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _climb() -> void:
	var final_pos := Vector2(_ledge.x + facing * 18.0, _ledge.y - 0.5)
	if not _can_stand_at(final_pos + Vector2(0, -2)):
		return
	state = State.CLIMB
	_buffer = 0.0
	shape.set_deferred("disabled", true)
	rig.play("climb", 1.0, 0.05)
	_play_sfx("climb", -8.0)
	var mid := Vector2(_ledge.x - facing * 9.0, _ledge.y + 34.0)
	var tw := create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(self, "global_position", mid, climb_time * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", final_pos, climb_time * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func():
		shape.disabled = false
		state = State.GROUND
		velocity = Vector2.ZERO)


# =============================================================================
# POUSSER / TIRER
# =============================================================================
func _box_in_front(reach: float) -> PushBox:
	var o := global_position
	for h in [-14.0, -30.0]:
		var hit := _ray(o + Vector2(0, h), o + Vector2(facing * reach, h))
		if not hit.is_empty() and hit.collider is PushBox:
			return hit.collider
	return null


func _try_start_push() -> void:
	if not is_on_floor():
		return
	var pushing_into := absf(input_x) > 0.3 and is_on_wall()
	var grabbing := Input.is_action_pressed("grab")
	if not (pushing_into or grabbing):
		return
	var box := _box_in_front(26.0)
	if box and box.is_on_floor():
		_box = box
		state = State.PUSH
		velocity.x = 0.0


func _state_push(delta: float) -> void:
	if not is_instance_valid(_box) or not is_on_floor() or not _box.is_on_floor():
		_end_push()
		return
	var box_side := signf(_box.global_position.x - global_position.x)
	facing = box_side
	var grabbing := Input.is_action_pressed("grab")
	var dir := signf(input_x) if absf(input_x) > 0.3 else 0.0
	var gap := absf(_box.global_position.x - global_position.x) - _box.size.x * 0.5
	if gap > 30.0:
		_end_push()
		return

	if dir == box_side:
		# Pousser : la caisse bouge d'abord, la fille suit.
		var moved := _box.push(dir * push_speed * delta)
		velocity.x = moved / delta
		move_and_slide()
		rig.play("push" if absf(moved) > 0.05 else "push_idle", maxf(absf(velocity.x) / GirlRig.PUSH_SPEED, 0.3))
	elif dir == -box_side and grabbing:
		# Tirer : la fille recule d'abord, la caisse suit.
		var before := global_position.x
		velocity.x = dir * pull_speed
		move_and_slide()
		var dx := global_position.x - before
		var moved := _box.push(dx)
		if absf(moved - dx) > 0.5:
			global_position.x = before + moved
		rig.play("pull", maxf(absf(dx / delta) / GirlRig.PUSH_SPEED, 0.3))
	else:
		velocity.x = 0.0
		move_and_slide()
		rig.play("push_idle")
		if not grabbing and dir != box_side:
			_end_push()
			return
	if _buffer > 0.0 and not grabbing:
		_end_push()
		_jump()


func _end_push() -> void:
	_box = null
	state = State.GROUND if is_on_floor() else State.AIR


# =============================================================================
# SE CACHER (sous une voiture, derrière un abri...)
# =============================================================================
func _zone_at(pos: Vector2) -> Node:
	for z in get_tree().get_nodes_in_group("hide_zone"):
		if z.contains(pos):
			return z
	return null


func _try_hide() -> void:
	var z := _zone_at(global_position)
	if z == null:
		return
	_hide_zone = z
	state = State.HIDE
	is_hidden = true
	velocity.x = 0.0
	rig.play("crouch", 1.0, 0.15)
	_play_sfx("grab", -16.0)


func _state_hide(delta: float) -> void:
	# Elle peut ramper doucement sous l'abri ; si elle en sort, elle se relève.
	var dir := signf(input_x) if absf(input_x) > 0.3 else 0.0
	velocity.x = move_toward(velocity.x, dir * 38.0, 400.0 * delta)
	velocity.y = minf(velocity.y + gravity_down * delta, max_fall)
	if dir != 0.0:
		facing = dir
	move_and_slide()
	rig.play("crawl" if absf(velocity.x) > 5.0 else "crouch", maxf(absf(velocity.x) / 38.0, 0.4))
	var still_inside: bool = _hide_zone != null and _hide_zone.contains(global_position)
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("jump") or not still_inside:
		is_hidden = false
		_hide_zone = null
		state = State.GROUND
		_buffer = 0.0


# =============================================================================
# RAMASSER / LANCER
# =============================================================================
## Point où un objet tenu est accroché (la main avant).
func carry_point() -> Vector2:
	return rig.hand_position()


func _nearest_pickup(reach: float) -> Node2D:
	var best: Node2D = null
	var best_d := reach
	for n in get_tree().get_nodes_in_group("pickup"):
		if n == held or not n.can_be_picked():
			continue
		var d: float = (n.global_position - global_position).length()
		# On privilégie ce qui est devant elle, au sol.
		if d < best_d and absf(n.global_position.y - global_position.y) < 30.0:
			best = n
			best_d = d
	return best


func _try_interact() -> bool:
	if held:
		_start_action("throw", 0.42, 0.17, _release_throw)
		return true
	var item := _nearest_pickup(pickup_reach)
	if item:
		facing = signf(item.global_position.x - global_position.x) if absf(item.global_position.x - global_position.x) > 2.0 else facing
		_start_action("pickup", 0.5, 0.24, _grab_item.bind(item))
		return true
	return false


func _start_action(anim_name: String, duration: float, fire_at: float, cb: Callable) -> void:
	state = State.ACTION
	_action_t = 0.0
	_action_fire = fire_at
	_action_cb = cb
	velocity.x *= 0.3
	rig.play(anim_name, 1.0, 0.08)
	_action_end = duration


var _action_end := 0.0


func _state_action(delta: float) -> void:
	var before := _action_t
	_action_t += delta
	if before < _action_fire and _action_t >= _action_fire and _action_cb.is_valid():
		_action_cb.call()
	velocity.x = move_toward(velocity.x, 0.0, ground_decel * delta)
	velocity.y = minf(velocity.y + gravity_down * delta, max_fall)
	move_and_slide()
	if _action_t >= _action_end:
		state = State.GROUND


func _grab_item(item: Node2D) -> void:
	if not is_instance_valid(item) or not item.can_be_picked():
		return
	var kind: String = item.pickup_kind()
	if kind == "ball":
		item.pick(self)
		held = item
	elif kind == "collar":
		has_collar = true
		item.queue_free()
	_play_sfx("grab", -10.0)
	picked_up.emit(kind)


func _release_throw() -> void:
	if held == null:
		return
	var item := held
	held = null
	item.release(Vector2(throw_velocity.x * facing, throw_velocity.y) + Vector2(velocity.x * 0.5, 0))
	_play_sfx("jump", -14.0)
	threw.emit(item)


# =============================================================================
# ANIMATION : choix de l'animation selon l'état
# =============================================================================
func _update_animation() -> void:
	match state:
		State.GROUND:
			_land_timer = maxf(_land_timer - get_physics_process_delta_time(), 0.0)
			if _land_timer > 0.0:
				return
			var sp := absf(velocity.x)
			if sp < 6.0:
				rig.play("idle")
			elif sp < 115.0 and not (rig.current() == "run" and sp > 95.0):
				rig.play("walk", clampf(sp / GirlRig.WALK_SPEED, 0.35, 1.6))
			else:
				rig.play("run", clampf(sp / GirlRig.RUN_SPEED, 0.55, 1.3))
		State.AIR:
			if velocity.y < -40.0:
				rig.play("jump")
			else:
				rig.play("fall")
		State.HANG:
			rig.play("hang")
		State.CUTSCENE:
			rig.play("idle" if absf(velocity.x) < 6.0 else "walk", maxf(absf(velocity.x) / GirlRig.WALK_SPEED, 0.4))


# =============================================================================
# DIVERS
# =============================================================================
func respawn_at(pos: Vector2) -> void:
	is_hidden = false
	_hide_zone = null
	global_position = pos
	velocity = Vector2.ZERO
	state = State.GROUND
	_box = null
	shape.disabled = false
	reset_physics_interpolation()


func set_cutscene(on: bool) -> void:
	state = State.CUTSCENE if on else State.GROUND


func _setup_audio() -> void:
	for n in ["step", "jump", "land", "grab", "climb"]:
		var path := "res://assets/audio/%s.wav" % n
		if not ResourceLoader.exists(path):
			continue
		var p := AudioStreamPlayer2D.new()
		p.name = "Sfx_" + n
		p.bus = "Master"
		if n == "step":
			var rnd := AudioStreamRandomizer.new()
			for i in 4:
				var vp := "res://assets/audio/step_%d.wav" % i
				if ResourceLoader.exists(vp):
					rnd.add_stream(-1, load(vp))
			rnd.random_pitch = 1.12
			rnd.random_volume_offset_db = 2.0
			p.stream = rnd
		else:
			p.stream = load(path)
		add_child(p)
		_sfx[n] = p


func _play_sfx(n: String, vol_db: float) -> void:
	if _sfx.has(n):
		var p: AudioStreamPlayer2D = _sfx[n]
		p.volume_db = vol_db
		p.pitch_scale = randf_range(0.94, 1.06)
		p.play()


func _on_footstep(strength: float) -> void:
	if state == State.GROUND or state == State.PUSH:
		_play_sfx("step", lerpf(-22.0, -10.0, strength))
		# Courir fait du bruit ; marcher (Shift) est presque silencieux.
		Game.make_noise(global_position, lerpf(50.0, 300.0, strength))
		# La médaille du collier tinte doucement quand elle court.
		if has_collar and strength > 0.8 and randf() < 0.3:
			Sfx.play_at(self, "bell", carry_point(), -30.0, randf_range(1.0, 1.15))
