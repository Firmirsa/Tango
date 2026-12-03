## La balle de Tango. Corps physique (RigidBody2D) : elle rebondit et roule.
##
## Concept : un RigidBody2D est simulé par le moteur physique (gravité,
## rebonds, frottements). Quand quelqu'un la tient, on la "gèle" (freeze) et
## on la colle à la main / à la gueule à chaque image.
class_name Ball
extends RigidBody2D

signal settled              ## posée au sol, immobile (Tango peut la prendre)
signal thrown

const RADIUS := 5.0
## Balle de tennis usée : ocre délavé (dérivé de la couleur des lampadaires).
const COLOR := Color("#b39a62")

var carrier: Node = null    ## qui la tient (doit avoir carry_point() -> Vector2)
var _settled_sent := true
var _bounce_cd := 0.0
var _pending_velocity = null   ## vitesse à appliquer au prochain pas physique


func _ready() -> void:
	add_to_group("pickup")
	collision_layer = 8
	collision_mask = 1
	mass = 0.06
	gravity_scale = 1.0
	contact_monitor = true
	max_contacts_reported = 2
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.42
	pm.friction = 0.7
	physics_material_override = pm
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	linear_damp = 0.8
	angular_damp = 1.0
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	cs.shape = circle
	add_child(cs)
	light_mask = 3
	z_index = 6
	body_entered.connect(_on_body_entered)


func pickup_kind() -> String:
	return "ball"


func can_be_picked() -> bool:
	return carrier == null and visible


func _physics_process(delta: float) -> void:
	_bounce_cd = maxf(_bounce_cd - delta, 0.0)
	if carrier:
		global_position = carrier.carry_point()
		return
	if not _settled_sent and linear_velocity.length() < 12.0 and get_contact_count() > 0:
		_settled_sent = true
		settled.emit()


func pick(by: Node) -> void:
	carrier = by
	freeze = true
	for c in get_children():
		if c is CollisionShape2D:
			c.set_deferred("disabled", true)


func release(vel: Vector2) -> void:
	carrier = null
	for c in get_children():
		if c is CollisionShape2D:
			c.set_deferred("disabled", false)
	freeze = false
	launch(vel)
	_settled_sent = false
	thrown.emit()


## Donne une vitesse à la balle. Juste après un "dégel", modifier
## linear_velocity directement ne marche pas toujours : le moteur physique
## écrase la valeur. On passe donc par _integrate_forces, le moment officiel
## où l'on a le droit de toucher à l'état physique du corps.
func launch(vel: Vector2) -> void:
	_pending_velocity = vel
	sleeping = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _pending_velocity != null:
		state.linear_velocity = _pending_velocity
		state.angular_velocity = _pending_velocity.x * 0.05
		_pending_velocity = null


func _on_body_entered(_b: Node) -> void:
	if _bounce_cd <= 0.0 and linear_velocity.length() > 60.0:
		_bounce_cd = 0.12
		Sfx.play_at(self, "ball_bounce", global_position, lerpf(-22.0, -8.0, clampf(linear_velocity.length() / 500.0, 0.0, 1.0)), randf_range(0.9, 1.1))


func _draw() -> void:
	# Petite sphère ombrée + couture de balle de tennis
	draw_circle(Vector2.ZERO, RADIUS, COLOR.darkened(0.35))
	draw_circle(Vector2(0.8, -0.8), RADIUS * 0.78, COLOR)
	draw_circle(Vector2(1.6, -1.6), RADIUS * 0.3, COLOR.lightened(0.25))
	draw_arc(Vector2(-RADIUS * 1.2, 0), RADIUS * 1.05, -0.9, 0.9, 10, COLOR.lightened(0.45), 0.8, true)
	draw_arc(Vector2(RADIUS * 1.2, 0), RADIUS * 1.05, PI - 0.9, PI + 0.9, 10, COLOR.lightened(0.45), 0.8, true)
