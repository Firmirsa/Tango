## Caisse qu'on peut pousser / tirer.
##
## C'est un CharacterBody2D (et pas un RigidBody2D) : on contrôle son
## mouvement nous-mêmes, c'est plus précis et plus "lourd" qu'une caisse
## physique qui rebondit. Elle tombe quand même avec la gravité.
@tool
class_name PushBox
extends CharacterBody2D

@export var size := Vector2(64, 58):
	set(v):
		size = v
		_rebuild()
@export var color := Color("#0B0D12")
@export var plank_color := Color(0.1, 0.11, 0.15, 1.0)
@export var rim_color := Color(0.17, 0.19, 0.25, 1.0)
@export var gravity := 1800.0
## "crate" : caisse en bois ; "bin" : poubelle à roulettes (chapitre 1)
@export_enum("crate", "bin") var look := "crate":
	set(v):
		look = v
		queue_redraw()

var _shape: CollisionShape2D
var _scrape_t := 0.0
var _audio: AudioStreamPlayer2D
var moving_speed := 0.0


func _ready() -> void:
	collision_layer = 4      # calque "props"
	collision_mask = 1 | 4   # collisionne avec le monde et les autres props (pas la fille)
	light_mask = 3
	_rebuild()
	if not Engine.is_editor_hint():
		var stream := load("res://assets/audio/box_scrape.wav") if ResourceLoader.exists("res://assets/audio/box_scrape.wav") else null
		if stream:
			_audio = AudioStreamPlayer2D.new()
			_audio.stream = stream
			_audio.volume_db = -14.0
			add_child(_audio)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = get_node_or_null("AutoShape")
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "AutoShape"
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = Vector2(0, -size.y * 0.5)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, 1200.0)
	else:
		velocity.y = 0.0
	velocity.x = 0.0
	move_and_slide()
	# Son de raclement quand elle bouge.
	if _audio:
		if absf(moving_speed) > 5.0 and not _audio.playing:
			_audio.play()
		elif absf(moving_speed) <= 5.0 and _audio.playing:
			_audio.stop()
	moving_speed = move_toward(moving_speed, 0.0, 600.0 * delta)


## Déplace la caisse horizontalement de `dx` pixels. Renvoie le déplacement réel
## (plus petit si elle bute contre un mur).
func push(dx: float) -> float:
	var before := global_position.x
	var col := move_and_collide(Vector2(dx, 0))
	var moved := global_position.x - before
	moving_speed = moved / get_physics_process_delta_time()
	return moved


func _draw() -> void:
	var r := Rect2(-size.x * 0.5, -size.y, size.x, size.y)
	if look == "bin":
		_draw_bin(r)
		return
	draw_rect(r, color)
	# Planches horizontales (jours entre les lattes) : une vraie caisse en bois
	var plank_h := size.y / 4.0
	for i in range(1, 4):
		var y := r.position.y + plank_h * i
		draw_line(Vector2(r.position.x + 3, y), Vector2(r.end.x - 3, y), plank_color.darkened(0.4), 2.0)
	# Montants verticaux aux coins + diagonale de renfort
	var inset := 6.0
	draw_rect(Rect2(r.position.x, r.position.y, inset, size.y), plank_color)
	draw_rect(Rect2(r.end.x - inset, r.position.y, inset, size.y), plank_color)
	draw_line(Vector2(r.position.x + inset, r.end.y - 3), Vector2(r.end.x - inset, r.position.y + 3), plank_color, 4.0, true)
	# Clous
	for p in [Vector2(r.position.x + 3, r.position.y + 5), Vector2(r.end.x - 3, r.position.y + 5),
			Vector2(r.position.x + 3, r.end.y - 5), Vector2(r.end.x - 3, r.end.y - 5)]:
		draw_circle(p, 1.2, rim_color)
	# Arête du dessus éclairée par le ciel
	draw_line(r.position, Vector2(r.end.x, r.position.y), rim_color, 2.0)


func _draw_bin(r: Rect2) -> void:
	# Poubelle à roulettes : cuve légèrement évasée, couvercle, poignée, roue
	var body := PackedVector2Array([Vector2(r.position.x + 4, r.end.y - 6), Vector2(r.position.x, r.position.y + 8),
		Vector2(r.end.x, r.position.y + 8), Vector2(r.end.x - 4, r.end.y - 6)])
	draw_colored_polygon(body, color)
	draw_rect(Rect2(r.position.x - 3, r.position.y + 2, r.size.x + 6, 7), color)     # couvercle
	draw_line(Vector2(r.position.x - 3, r.position.y + 2), Vector2(r.end.x + 3, r.position.y + 2), rim_color, 2.0)
	draw_rect(Rect2(r.position.x - 7, r.position.y + 10, 5, 6), color)               # poignée
	for i in range(1, 4):
		var y := r.position.y + 8 + (r.size.y - 14) * i / 4.0
		draw_line(Vector2(r.position.x + 3, y), Vector2(r.end.x - 3, y), plank_color, 1.2)
	draw_circle(Vector2(r.position.x + 9, r.end.y - 6), 6, color.darkened(0.3))      # roue
	draw_circle(Vector2(r.position.x + 9, r.end.y - 6), 2, rim_color)
