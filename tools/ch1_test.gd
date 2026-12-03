# Test automatique du chapitre 1 (tranche jouable).
#   godot --path . res://tools/ch1_test.tscn -- --out=/dossier [--noshots] [--only=01,04]
extends Node

var girl: Girl
var rab: Rabatteur
var level: Node
var out_dir := "user://captures"
var no_shots := false
var only := PackedStringArray()
var lines := PackedStringArray()
var captures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--noshots":
			no_shots = true
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	level = load("res://scenes/levels/chapter1.tscn").instantiate()
	add_child(level)
	girl = level.get_node("World/Girl")
	rab = level.get_node("World/Rabatteur")
	Game.player_respawned.connect(func(): captures += 1; _log("!!! CAPTURÉE"))
	_run()


func _log(s: String) -> void:
	var line := "[%.1f] %s | girl=%s %s hidden=%s | rab=%s %s" % [Time.get_ticks_msec() / 1000.0, s,
		str(girl.global_position.round()), Girl.State.keys()[girl.state], girl.is_hidden,
		str(rab.global_position.round()), Rabatteur.State.keys()[rab.state]]
	print(line)
	lines.append(line)


func shot(n: String) -> void:
	if no_shots or (only.size() > 0 and not n.substr(0, 2) in only):
		_log("(shot) " + n)
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	_log("shot " + n)
	if only.size() > 0 and n.substr(0, 2) == only[only.size() - 1]:
		_finish()


func wait(t: float) -> void:
	await get_tree().create_timer(t, true, true).timeout


func until(cond: Callable, timeout := 10.0) -> bool:
	var t := 0.0
	while not cond.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if t > timeout:
			_log("TIMEOUT")
			return false
	return true


func _ev(a: String, p: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = p
	e.strength = 1.0 if p else 0.0
	Input.parse_input_event(e)


func tap(a: String, frames := 4) -> void:
	_ev(a, true)
	for i in frames:
		await get_tree().physics_frame
	_ev(a, false)


func _run() -> void:
	await wait(1.0)
	await shot("01_street")
	# A. Pousser la poubelle contre le mur
	_ev("move_right", true)
	await until(func(): return girl.state == Girl.State.PUSH, 6.0)
	await wait(1.0)
	await shot("02_push_bin")
	var bin: PushBox = level.get_node("World/Bin")
	await until(func(): return bin.global_position.x > 860.0, 12.0)
	await wait(0.5)
	_ev("move_right", false)
	await wait(0.3)
	_ev("move_right", true)
	await tap("jump", 14)
	await until(func(): return girl.is_on_floor() and girl.global_position.y < -50, 2.0)
	await wait(0.2)
	_ev("jump", true)
	await until(func(): return girl.state == Girl.State.HANG, 2.0)
	_ev("jump", false)
	await wait(0.2)
	await shot("03_wall_hang")
	await tap("jump", 6)
	await until(func(): return girl.state == Girl.State.GROUND and girl.global_position.y < -200, 2.0)
	# B. Jardins : descendre, sauter la clôture
	await until(func(): return girl.global_position.x > 1850.0, 6.0)
	await tap("jump", 14)
	await until(func(): return girl.global_position.x > 2200.0, 6.0)
	_ev("walk", true)       # près de la rue : on marche (discret)
	await until(func(): return girl.global_position.x > 2400.0, 6.0)
	_ev("move_right", false)
	_ev("walk", false)
	await wait(0.5)
	await shot("04_before_patrol")
	# C. Attendre que le Rabatteur reparte vers la droite, puis aller sous la voiture en marchant
	await until(func(): return rab.global_position.x > 3000.0 and rab.facing > 0.0, 25.0)
	_ev("walk", true)
	_ev("move_right", true)
	await until(func(): return girl.global_position.x > 3000.0, 15.0)
	_ev("move_right", false)
	_ev("walk", false)
	await tap("move_down")
	await wait(0.5)
	await shot("05_hidden_under_car")
	# Il revient vers la gauche et passe devant la voiture
	await until(func(): return rab.global_position.x < 2960.0 and rab.facing < 0.0, 30.0)
	await wait(0.4)
	await shot("06_he_passed")
	# Sortir et filer en marchant dans son dos
	await tap("move_up")
	await wait(0.2)
	# Il est à plus de 300 px : il ne l'entend pas courir. On file.
	_ev("move_right", true)
	await until(func(): return girl.global_position.x > 3800.0, 20.0)
	await shot("07_escaped")
	await until(func(): return girl.global_position.x > 4400.0, 10.0)
	_ev("move_right", false)
	_finish()


func _finish() -> void:
	_log("FIN captures=%d" % captures)
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	get_tree().quit()
