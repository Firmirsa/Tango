## Zone de cachette : si la fille s'y accroupit (bas), les ennemis ne la voient plus.
## Utilisée sous les voitures, derrière des poubelles, dans des buissons denses...
class_name HideZone
extends Node2D

@export var size := Vector2(120, 50)   ## rectangle (origine = bas-centre)


func _ready() -> void:
	add_to_group("hide_zone")


func contains(pos: Vector2) -> bool:
	var local := pos - global_position
	return absf(local.x) <= size.x * 0.5 and local.y <= 4.0 and local.y >= -size.y
