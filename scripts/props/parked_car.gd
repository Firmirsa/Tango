## Voiture garée, vue de profil, en silhouette (premier plan : dessinée PAR-DESSUS
## la fille). Le dessous est assez haut pour qu'elle s'y glisse accroupie :
## une HideZone y est créée automatiquement.
@tool
class_name ParkedCar
extends Node2D

@export var length := 330.0:
	set(v):
		length = v
		queue_redraw()
@export var color := Color("#0e1320"):
	set(v):
		color = v
		queue_redraw()
@export var rim_color := Color("#4F6A8F")
@export var clearance := 46.0           ## hauteur sous la caisse
@export var facing := 1.0

var _zone: HideZone


func _ready() -> void:
	z_index = 7          # devant la fille (z 5)
	light_mask = 3
	if not Engine.is_editor_hint():
		_zone = HideZone.new()
		_zone.size = Vector2(length * 0.62, clearance)
		add_child(_zone)


func _draw() -> void:
	var L := length
	var c := clearance
	var f := facing
	var body := PackedVector2Array([
		Vector2(-L * 0.5, -c), Vector2(-L * 0.5, -c - 34), Vector2(-L * 0.44, -c - 42),
		Vector2(-L * 0.26, -c - 46), Vector2(-L * 0.16, -c - 92), Vector2(L * 0.2, -c - 94),
		Vector2(L * 0.32, -c - 50), Vector2(L * 0.47, -c - 44), Vector2(L * 0.5, -c - 30),
		Vector2(L * 0.5, -c)])
	if f < 0.0:
		for i in body.size():
			body[i].x = -body[i].x
	draw_colored_polygon(body, color)
	# Vitres (reflet froid très discret de la rue)
	var win := PackedVector2Array([Vector2(-L * 0.13, -c - 86), Vector2(L * 0.18, -c - 88), Vector2(L * 0.28, -c - 54), Vector2(-L * 0.21, -c - 52)])
	if f < 0.0:
		for i in win.size():
			win[i].x = -win[i].x
	draw_colored_polygon(win, Color(rim_color, 0.18))
	draw_line(Vector2(L * 0.04 * f, -c - 88), Vector2(L * 0.04 * f, -c - 52), color, 4.0)
	# Liseré du toit / capot (lumière des lampadaires sur la carrosserie mouillée)
	draw_polyline(PackedVector2Array([body[3], body[4], body[5], body[6], body[7]]), Color(rim_color, 0.55), 1.6, true)
	# Bas de caisse + roues (passages de roue, pneus)
	for wx in [-L * 0.32, L * 0.31]:
		draw_circle(Vector2(wx, -c + 6), 26, color.darkened(0.3))
		draw_circle(Vector2(wx, -c + 6), 11, Color(rim_color, 0.25))
		# pneu jusqu'au sol
		draw_colored_polygon(PackedVector2Array([Vector2(wx - 24, -c + 6), Vector2(wx + 24, -c + 6), Vector2(wx + 18, 0), Vector2(wx - 18, 0)]), color.darkened(0.3))
	# Ombre sous la voiture (on s'y cache)
	draw_rect(Rect2(-L * 0.42, -6, L * 0.84, 6), Color(0, 0, 0, 0.5))
