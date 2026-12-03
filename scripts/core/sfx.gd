## Petit utilitaire : jouer un son ponctuel à une position du monde.
## Le lecteur se détruit tout seul à la fin du son.
class_name Sfx
extends RefCounted

static var _cache := {}


static func stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var path := "res://assets/audio/%s.wav" % sound
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_cache[sound] = s
	return s


## Joue `sound` à `pos`. Renvoie le lecteur (pour le déplacer / l'arrêter).
static func play_at(from: Node, sound: String, pos: Vector2, volume_db := 0.0, pitch := 1.0, max_distance := 2000.0) -> AudioStreamPlayer2D:
	var st := stream(sound)
	if st == null or not from.is_inside_tree():
		return null
	var p := AudioStreamPlayer2D.new()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_distance
	from.get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p
