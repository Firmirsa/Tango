## Script du niveau "parc" (prototype de déplacement).
## Gère : ambiance sonore, relance au checkpoint, chute hors du monde.
extends Node2D

@export var kill_y := 700.0

@onready var girl: Girl = $World/Girl


func _ready() -> void:
	var wind_path := "res://assets/audio/wind_loop.wav"
	if ResourceLoader.exists(wind_path):
		var p := AudioStreamPlayer.new()
		var stream: AudioStreamWAV = load(wind_path)
		_make_loop(stream)
		p.stream = stream
		p.volume_db = -12.0
		p.autoplay = true
		add_child(p)


## Rend un son WAV bouclé (le vent tourne en continu).
static func _make_loop(stream: AudioStreamWAV) -> void:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)


func _physics_process(_delta: float) -> void:
	if girl.global_position.y > kill_y:
		Game.kill_player(girl)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		Game.kill_player(girl)
