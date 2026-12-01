# Outil : planche-contact des animations de la fille (pour vérifier les poses).
#   godot --path . res://tools/rig_sheet.tscn -- --out=/dossier
extends Node2D

const ANIMS := [["idle", "walk", "run", "push", "pull"], ["jump", "fall", "land", "land_hard"], ["hang", "climb"]]
var COLS := 8
const CELL := Vector2(70, 125)
var ANIMS_USED: Array = ANIMS


func _ready() -> void:
	var out_dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	RenderingServer.set_default_clear_color(Color("#3a4152"))
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.0, 2.0)
	if "--closeup" in OS.get_cmdline_user_args():
		COLS = 4
		cam.zoom = Vector2(4.2, 4.2)
		ANIMS_USED = [["idle", "run"], ["walk", "hang"]]
	add_child(cam)
	var page := 0
	for group in ANIMS_USED:
		for c in get_children():
			if c is GirlRig:
				c.queue_free()
		await get_tree().process_frame
		var rigs := []
		for r in group.size():
			for col in COLS:
				var rig := GirlRig.new()
				rig.night_dim = 0.95
				rig.position = Vector2(col * CELL.x, r * CELL.y + CELL.y * 0.8)
				add_child(rig)
				rigs.append([rig, group[r], float(col) / COLS])
		await get_tree().process_frame
		for e in rigs:
			var rig: GirlRig = e[0]
			rig.anim.play(e[1], 0.0)
			var length := rig.anim.current_animation_length
			rig.anim.seek(length * e[2], true)
			rig.anim.pause()
		cam.position = Vector2((COLS - 1) * CELL.x * 0.5, group.size() * CELL.y * 0.5 + 10.0)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("rig_%d.png" % page))
		page += 1
	get_tree().quit()
