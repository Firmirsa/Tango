# Outil : génère l'Input Map (clavier + manette) dans project.godot.
# Lancer une fois :  godot --headless --path . --script res://tools/setup_input.gd
#
# On utilise des "physical keycodes" : la touche est repérée par sa POSITION
# sur le clavier, pas par la lettre imprimée. Donc WASD (QWERTY) = ZQSD sur
# un clavier AZERTY, sans rien changer.
extends SceneTree

func _key(physical: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = physical
	return e

func _joy_button(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = b
	return e

func _joy_axis(axis: JoyAxis, dir: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = dir
	return e

func _init() -> void:
	var actions := {
		"move_left":  [_key(KEY_A), _key(KEY_LEFT), _joy_button(JOY_BUTTON_DPAD_LEFT), _joy_axis(JOY_AXIS_LEFT_X, -1.0)],
		"move_right": [_key(KEY_D), _key(KEY_RIGHT), _joy_button(JOY_BUTTON_DPAD_RIGHT), _joy_axis(JOY_AXIS_LEFT_X, 1.0)],
		"move_up":    [_key(KEY_W), _key(KEY_UP), _joy_button(JOY_BUTTON_DPAD_UP), _joy_axis(JOY_AXIS_LEFT_Y, -1.0)],
		"move_down":  [_key(KEY_S), _key(KEY_DOWN), _joy_button(JOY_BUTTON_DPAD_DOWN), _joy_axis(JOY_AXIS_LEFT_Y, 1.0)],
		"jump":       [_key(KEY_SPACE), _joy_button(JOY_BUTTON_A)],
		# Attraper / pousser / tirer / interagir
		"grab":       [_key(KEY_E), _key(KEY_CTRL), _joy_button(JOY_BUTTON_X), _joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],
		# Marcher doucement (discret). À la manette, incliner peu le stick suffit.
		"walk":       [_key(KEY_SHIFT), _joy_button(JOY_BUTTON_LEFT_SHOULDER)],
		"restart":    [_key(KEY_R), _joy_button(JOY_BUTTON_BACK)],
		"quit":       [_key(KEY_ESCAPE)],
	}
	for action in actions:
		ProjectSettings.set_setting("input/" + action, {
			"deadzone": 0.25,
			"events": actions[action],
		})
	var err := ProjectSettings.save()
	print("Input map saved: ", error_string(err))
	quit()
