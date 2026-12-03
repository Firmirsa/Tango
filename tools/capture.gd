# Outil de test automatique : lance le parc, "joue" tout seul (fausses
# pressions de touches) et prend des captures d'écran aux moments clés.
#   godot --path . res://tools/capture.tscn -- --out=/chemin/dossier
extends Node

var girl: Girl
var out_dir := "user://captures"
var log_lines := PackedStringArray()
var no_shots := false
var only := PackedStringArray()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		if a == "--noshots":
			no_shots = true
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var park: Node = load("res://scenes/levels/park_prototype.tscn").instantiate()
	add_child(park)
	girl = park.get_node("World/Girl")
	_run()


func _log(s: String) -> void:
	var line := "[%.2f] %s  pos=%s state=%s anim=%s" % [Time.get_ticks_msec() / 1000.0, s, str(girl.global_position.round()), Girl.State.keys()[girl.state], girl.rig.current()]
	var dog := girl.get_parent().get_node_or_null("Tango")
	if dog:
		line += "  tango=%s %s" % [str(dog.global_position.round()), dog.rig.current()]
	print(line)
	log_lines.append(line)


func wait(t: float) -> void:
	await get_tree().create_timer(t, true, true).timeout


func until(cond: Callable, timeout := 8.0) -> bool:
	var t := 0.0
	while not cond.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if t > timeout:
			_log("TIMEOUT")
			return false
	return true


func shot(n: String) -> void:
	if no_shots or (only.size() > 0 and not n.substr(0, 2) in only):
		_log("(shot) " + n)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	_log("shot " + n)
	# Mode --only : on quitte dès que la dernière capture demandée est prise.
	if only.size() > 0 and n.substr(0, 2) == only[only.size() - 1]:
		get_tree().quit()


## On simule de vrais événements d'entrée (comme un clavier) plutôt que
## Input.action_press : c'est plus fidèle au jeu réel.
func _event(a: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = pressed
	e.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(e)


func press(a: String) -> void:
	_event(a, true)


func release(a: String) -> void:
	_event(a, false)


## Appui bref. On presse depuis le signal physics_frame : une pression simulée
## depuis _process ne serait pas vue comme "just_pressed" par _physics_process.
func tap(a: String) -> void:
	press(a)
	for i in (14 if a == "jump" else 4):
		await get_tree().physics_frame
	release(a)


func _run() -> void:
	await wait(1.5)
	await shot("01_idle")
	press("move_right")
	await until(func(): return girl.global_position.x > 560)
	await shot("02_run_lamp")
	await until(func(): return girl.global_position.x > 700)
	await shot("03_under_lamp")
	await until(func(): return girl.global_position.x > 1140)
	press("jump")
	await wait(0.18)
	await shot("04_jump")
	await until(func(): return girl.state == Girl.State.HANG, 2.0)
	release("jump")
	await wait(0.3)
	await shot("05_hang")
	await tap("move_up")
	await wait(0.3)
	await shot("06_climbing")
	await until(func(): return girl.state == Girl.State.GROUND, 2.0)
	await wait(0.2)
	await shot("07_on_wall")
	await until(func(): return girl.state == Girl.State.PUSH, 6.0)
	await wait(1.2)
	await shot("08_push")
	await until(func(): return girl.global_position.x > 2150, 12.0)
	await shot("09_push_lamp")
	await wait(1.2)
	release("move_right")
	await wait(0.3)
	press("move_right")
	await tap("jump")
	await until(func(): return girl.is_on_floor() and girl.global_position.y < -40, 2.0)
	await wait(0.2)
	await shot("10_on_crate")
	press("jump")
	await until(func(): return girl.state == Girl.State.HANG, 2.0)
	release("jump")
	await wait(0.2)
	await shot("11_hang_high")
	await tap("jump")
	await until(func(): return girl.state == Girl.State.GROUND, 2.0)
	await until(func(): return girl.global_position.x > 2850, 6.0)
	await shot("12_terrace_lamp")
	await until(func(): return girl.global_position.x > 3500, 6.0)
	await shot("13_slope")
	await until(func(): return girl.global_position.x > 4250, 8.0)
	await shot("14_last_lamp")
	press("walk")
	await wait(1.0)
	await shot("15_walk")
	release("walk")
	release("move_right")
	await wait(1.5)
	await shot("16_end_idle")
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()
