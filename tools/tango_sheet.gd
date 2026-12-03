# Outil : planche-contact des animations de Tango.
#   godot --path . res://tools/tango_sheet.tscn -- --out=/dossier
extends Node2D

const ANIMS := ["idle", "trot", "run", "sit", "sniff", "bark"]
const COLS := 6
const CELL := Vector2(90, 62)


func _ready() -> void:
	var out_dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	RenderingServer.set_default_clear_color(Color("#3a4152"))
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.0, 3.0)
	add_child(cam)
	var rigs := []
	for r in ANIMS.size():
		for c in COLS:
			var rig := TangoRig.new()
			rig.position = Vector2(c * CELL.x, r * CELL.y + 40)
			add_child(rig)
			rigs.append([rig, ANIMS[r], float(c) / COLS])
	await get_tree().process_frame
	for e in rigs:
		var rig: TangoRig = e[0]
		rig.anim.play(e[1], 0.0)
		rig.anim.seek(rig.anim.current_animation_length * e[2], true)
		rig.anim.pause()
	cam.position = Vector2((COLS - 1) * CELL.x * 0.5, ANIMS.size() * CELL.y * 0.5 + 10)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("tango.png"))
	get_tree().quit()
