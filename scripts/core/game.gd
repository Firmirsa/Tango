## Autoload "Game" : état global du jeu (checkpoint, mort, fondus).
##
## Un "autoload" = un nœud créé automatiquement au lancement et accessible
## partout via son nom (ici `Game`). C'est l'équivalent d'un singleton.
extends Node

signal player_respawned
## Un bruit a été fait à `pos`, audible jusqu'à `radius` px (pas de course,
## réception lourde, caisse qui racle...). Les ennemis l'écoutent.
signal noise(pos: Vector2, radius: float)

## Dernier checkpoint atteint (position des pieds de la fille).
var checkpoint_position := Vector2.ZERO
var has_checkpoint := false

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Calque de fondu au noir, au-dessus de tout (y compris le post-process).
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 128
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(Palette.PARK_SILHOUETTE, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func set_checkpoint(pos: Vector2) -> void:
	checkpoint_position = pos
	has_checkpoint = true


## Mort instantanée : noir, retour au checkpoint, retour de l'image.
func kill_player(player: Node2D) -> void:
	if _busy:
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.12)
	await tw.finished
	if is_instance_valid(player) and has_checkpoint:
		if player.has_method("respawn_at"):
			player.respawn_at(checkpoint_position)
		else:
			player.global_position = checkpoint_position
	player_respawned.emit()
	await get_tree().create_timer(0.45).timeout
	tw = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.6)
	await tw.finished
	_busy = false


func make_noise(pos: Vector2, radius: float) -> void:
	noise.emit(pos, radius)


## Fondu simple (utile pour les cinématiques).
func fade_to(alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", alpha, duration)
	await tw.finished


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quit"):
		get_tree().quit()
