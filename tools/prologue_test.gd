# Test automatique du prologue : joue la scène de bout en bout
# (balle x3, enlèvement, collier, traversée du parc) et prend des captures.
#   godot --path . res://tools/prologue_test.tscn -- --out=/dossier [--noshots] [--only=02,05]
extends Node

var girl: Girl
var level: Node
var out_dir := "user://captures"
var no_shots := false
var only := PackedStringArray()
var lines := PackedStringArray()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--noshots":
			no_shots = true
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	level = load("res://scenes/levels/prologue.tscn").instantiate()
	add_child(level)
	girl = level.get_node("World/Girl")
	_run()


func _log(s: String) -> void:
	var dog: Tango = level.get_node("World/Tango")
	var b: Ball = level.get_node("World/Ball")
	s += " ball=%s" % str(b.global_position.round())
	var line := "[%.1f] %s | girl=%s %s held=%s collar=%s | tango=%s %s | beat=%s" % [
		Time.get_ticks_msec() / 1000.0, s, str(girl.global_position.round()), Girl.State.keys()[girl.state],
		girl.held != null, girl.has_collar, str(dog.global_position.round()), Tango.State.keys()[dog.state],
		level.Beat.keys()[level.beat]]
	print(line)
	lines.append(line)


func shot(n: String) -> void:
	if no_shots or (only.size() > 0 and not n.substr(0, 2) in only):
		_log("(shot) " + n)
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	_log("shot " + n)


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


func walk_to(x: float, timeout := 8.0) -> void:
	var dir := "move_right" if x > girl.global_position.x else "move_left"
	_ev(dir, true)
	await until(func(): return absf(girl.global_position.x - x) < 12.0, timeout)
	_ev(dir, false)
	await wait(0.3)


func _run() -> void:
	await wait(1.2)
	await shot("01_start")
	var ball: Ball = level.get_node("World/Ball")
	for i in 3:
		# Aller à la balle, la ramasser, se tourner vers la droite, lancer.
		await walk_to(ball.global_position.x - 14.0)
		await tap("grab")
		await until(func(): return girl.held != null, 2.0)
		if i == 0:
			await wait(0.3)
			await shot("02_holding_ball")
		_ev("move_right", true)
		await get_tree().physics_frame
		_ev("move_right", false)
		await wait(0.4)
		await tap("grab")
		await wait(0.12)
		if i == 0:
			await shot("03_throw")
		if i < 2:
			await until(func(): return level.get_node("World/Tango").state == Tango.State.RETURN, 8.0)
			if i == 0:
				await wait(0.4)
				await shot("04_tango_fetch")
			await until(func(): return level.get_node("World/Tango").held == null and level.get_node("World/Tango").state != Tango.State.RETURN, 8.0)
			await wait(1.2)
	# Enlèvement
	await until(func(): return not level.get_node("World/Tango").visible, 10.0)
	await wait(2.6)
	await shot("05_bushes")
	await wait(2.2)
	await shot("06_headlights")
	await until(func(): return level.beat == level.Beat.COLLAR, 15.0)
	await wait(0.6)
	await shot("07_collar_on_grass")
	await walk_to(level.collar_point.x - 14.0)
	await tap("grab")
	await until(func(): return girl.has_collar, 2.0)
	await wait(1.2)
	await shot("08_collar_closeup")
	await until(func(): return level.beat == level.Beat.RUN and girl.state == Girl.State.GROUND, 5.0)
	await wait(1.2)
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	get_tree().quit()
