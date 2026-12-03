## PROLOGUE — Le parc. Le "metteur en scène" du niveau.
##
## Déroulé (sans aucun texte, tout passe par l'image et le son) :
## 1. Jeu de la balle : elle la ramasse (E), la lance (E), Tango la rapporte.
##    C'est le tuto : courir, sauter, ramasser.
## 2. Au 3e lancer, la balle file dans les buissons. Tango plonge derrière la haie.
## 3. Jappement. Silence. Deux portières. Un moteur. Des phares balaient la haie
##    et s'éloignent. Plus rien.
## 4. Le collier rouge est resté dans l'herbe. Elle le ramasse (gros plan).
## 5. Elle traverse le parc jusqu'à la grille : fin du prologue.
##
## Concept : une "coroutine" GDScript. Avec `await`, une fonction peut
## attendre (un timer, un signal) puis reprendre là où elle s'était arrêtée.
## Parfait pour écrire une cinématique comme une recette, étape par étape.
extends "res://scripts/world/park_level.gd"

enum Beat { PLAY, ABDUCTION, COLLAR, RUN, END }

## Point où la balle disparaît dans les buissons (derrière la haie)
@export var bush_point := Vector2(1080, -30)
@export var collar_point := Vector2(1060, -1)
@export var exit_x := 4880.0
@export var throws_before_abduction := 3

@onready var tango: Tango = $World/Tango
@onready var ball: Ball = $World/Ball
@onready var cam: FollowCamera = $World/Camera

var beat := Beat.PLAY
var _throws := 0


func _ready() -> void:
	super._ready()
	girl.has_collar = false
	girl.threw.connect(_on_threw)
	girl.picked_up.connect(_on_picked_up)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if beat == Beat.RUN and girl.global_position.x > exit_x:
		_end_prologue()


func _on_threw(item: Node2D) -> void:
	if item != ball or beat != Beat.PLAY:
		return
	_throws += 1
	if _throws >= throws_before_abduction:
		_abduction()
	else:
		tango.fetch(ball)


func _on_picked_up(kind: String) -> void:
	if kind == "collar" and beat == Beat.COLLAR:
		_collar_moment()


# -----------------------------------------------------------------------------
# L'enlèvement
# -----------------------------------------------------------------------------
func _abduction() -> void:
	beat = Beat.ABDUCTION
	# La balle part loin, vers les buissons : on remplace sa trajectoire.
	var dx := bush_point.x - ball.global_position.x
	ball.launch(Vector2(clampf(dx * 1.05, 380.0, 900.0), -430.0))
	tango.fetch(ball)
	# On attend que la balle approche des buissons, puis elle "rentre" dans la haie.
	while ball.global_position.x < bush_point.x - 30.0:
		await get_tree().physics_frame
	ball.freeze = true
	ball.z_index = -7
	var tw := create_tween()
	tw.tween_property(ball, "global_position", bush_point, 0.35).set_ease(Tween.EASE_OUT)
	await tw.finished
	ball.visible = false

	# Tango arrive et plonge dans la haie
	tango.state = Tango.State.CUTSCENE
	tango.velocity = Vector2.ZERO
	var dog_tw := create_tween()
	dog_tw.tween_property(tango, "global_position:x", bush_point.x - 10.0, 0.6)
	await dog_tw.finished
	tango.z_index = -7
	tango.rig.play("trot")
	dog_tw = create_tween().set_parallel()
	dog_tw.tween_property(tango, "global_position", Vector2(bush_point.x + 40.0, -16.0), 0.7)
	dog_tw.tween_property(tango, "modulate:a", 0.0, 0.7)
	await dog_tw.finished
	tango.visible = false
	tango.set_physics_process(false)

	# La fille se fige ; la caméra se resserre sur les buissons.
	girl.set_cutscene(true)
	cam.frame(1.5, Vector2((bush_point.x - girl.global_position.x) * 0.45, -10.0))
	await _wait(0.9)
	Sfx.play_at(self, "yelp", bush_point, -2.0)
	await _wait(1.6)      # le silence fait peur
	Sfx.play_at(self, "door_slam", bush_point + Vector2(140, 0), -4.0)
	await _wait(0.55)
	Sfx.play_at(self, "door_slam", bush_point + Vector2(160, 0), -6.0, 0.92)
	await _wait(0.7)

	# La camionnette démarre derrière la haie. Ses phares s'allument face à
	# elle (éblouissement), balaient la haie, puis la camionnette s'en va.
	var lights := Headlights.new()
	lights.z_index = -5
	lights.direction = -1.0
	lights.beam_length = 1050.0
	lights.beam_width = 260.0
	$World.add_child(lights)
	lights.global_position = bush_point + Vector2(150, -22)
	lights.rotation = 0.12
	lights.intensity = 0.0
	var engine := Sfx.play_at(self, "engine", lights.global_position, -6.0, 1.0, 2600.0)
	var lt := create_tween()
	lt.tween_property(lights, "intensity", 1.0, 0.25)
	lt.tween_property(lights, "rotation", -0.08, 1.6).set_trans(Tween.TRANS_SINE)
	# Elle s'en va : les phares se détournent et s'éteignent en s'éloignant.
	lt.tween_property(lights, "rotation", -0.6, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	lt.parallel().tween_property(lights, "global_position:x", bush_point.x + 900.0, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lt.parallel().tween_property(lights, "intensity", 0.0, 1.6).set_delay(0.8)
	cam.shake(2.5)
	while lt.is_running():
		if is_instance_valid(engine):
			engine.global_position = lights.global_position
		await get_tree().process_frame
	if is_instance_valid(engine):
		var et := create_tween()
		et.tween_property(engine, "volume_db", -40.0, 1.5)
		et.tween_callback(engine.queue_free)
	lights.queue_free()
	await _wait(1.2)

	# Le collier, tombé dans l'herbe, tinte une fois.
	var collar := CollarPickup.new()
	collar.name = "Collar"
	$World.add_child(collar)
	collar.global_position = collar_point
	Sfx.play_at(self, "bell", collar_point, -10.0)
	cam.reset_frame()
	girl.set_cutscene(false)
	beat = Beat.COLLAR


func _collar_moment() -> void:
	beat = Beat.RUN
	Sfx.play_at(self, "bell", girl.global_position + Vector2(0, -40), -14.0, 0.9)
	# Gros plan sur elle, le collier dans la main. Puis elle repart.
	girl.set_cutscene(true)
	cam.frame(1.7, Vector2(0, 40))
	await _wait(2.2)
	cam.reset_frame()
	girl.set_cutscene(false)
	Game.set_checkpoint(girl.global_position)


func _end_prologue() -> void:
	beat = Beat.END
	girl.set_cutscene(true)
	await Game.fade_to(1.0, 2.0)
	await _wait(1.0)
	# Enchaînement : chapitre 1, les rues.
	get_tree().change_scene_to_file("res://scenes/levels/chapter1.tscn")
	Game.fade_to(0.0, 1.5)


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout
