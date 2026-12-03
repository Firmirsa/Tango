## CHAPITRE 1 — Les rues. Banlieue pavillonnaire, nuit froide, pluie.
##
## Tranche jouable actuelle :
##  A. Un mur de jardin trop haut : pousser la poubelle contre, grimper.
##  B. Les jardins (petite clôture à sauter).
##  C. La rue : un Rabatteur fait sa ronde avec sa frontale. Se cacher sous
##     la voiture garée pendant qu'il passe (bas), puis filer dans son dos.
##     Courir fait du bruit : il l'entend. Marcher (Shift) est discret.
##  D. Fin de la tranche : fondu.
extends "res://scripts/world/park_level.gd"

## Checkpoints : dès qu'elle dépasse ces x, on enregistre sa position.
@export var checkpoints: PackedFloat32Array = PackedFloat32Array([1350.0, 2450.0, 3750.0])
@export var exit_x := 4500.0

var _next_cp := 0
var _ended := false


func _ready() -> void:
	super._ready()
	girl.has_collar = true
	var rain_path := "res://assets/audio/rain_loop.wav"
	if ResourceLoader.exists(rain_path):
		var p := AudioStreamPlayer.new()
		var st: AudioStreamWAV = load(rain_path)
		_make_loop(st)
		p.stream = st
		p.volume_db = -14.0
		p.autoplay = true
		add_child(p)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _next_cp < checkpoints.size() and girl.global_position.x > checkpoints[_next_cp] and girl.is_on_floor():
		Game.set_checkpoint(girl.global_position)
		_next_cp += 1
	if not _ended and girl.global_position.x > exit_x:
		_end()


func _end() -> void:
	_ended = true
	girl.set_cutscene(true)
	await Game.fade_to(1.0, 2.0)
	await get_tree().create_timer(1.0).timeout
	get_tree().reload_current_scene()
	Game.fade_to(0.0, 1.0)
