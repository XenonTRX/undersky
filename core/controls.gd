extends Node
## Input map, built in code so it is readable and mergeable. Mouse + keyboard is the tuned default.
## Action names are the contract; ship_* only matter while flying, car_* while driving.

const MAP := {
	# flight: the mouse steers (cursor offset from screen centre), see Ship
	&"ship_throttle_up": [KEY_W], &"ship_throttle_down": [KEY_S],
	&"ship_strafe_left": [KEY_A], &"ship_strafe_right": [KEY_D],
	&"ship_rise": [KEY_R], &"ship_sink": [KEY_CTRL],
	&"ship_roll_left": [KEY_Q], &"ship_roll_right": [KEY_E],
	&"ship_boost": [KEY_SHIFT], &"ship_cruise": [KEY_C],
	&"ship_level": [KEY_H],               # drift back to the shard's altitude
	&"ship_kill": [KEY_X],                # engine kill: keep momentum, turn freely
	&"ship_mouse_free": [KEY_SPACE],      # toggle mouse steering / free cursor
	&"ship_fire": [MOUSE_BUTTON_LEFT], &"ship_missile": [MOUSE_BUTTON_RIGHT],
	&"ship_flare": [KEY_G],
	&"target_nearest": [KEY_T], &"target_next": [KEY_TAB],
	&"target_row": [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6],   # that line of the scanner list
	# driving
	&"car_throttle": [KEY_W, KEY_UP], &"car_brake": [KEY_S, KEY_DOWN],
	&"car_left": [KEY_A, KEY_LEFT], &"car_right": [KEY_D, KEY_RIGHT],
	&"car_handbrake": [KEY_SPACE], &"car_nitro": [KEY_SHIFT],
	&"car_gadget": [KEY_E], &"car_reset": [KEY_R], &"car_look_back": [KEY_C], &"car_horn": [KEY_H],
	# shared
	&"interact": [KEY_F], &"camera": [KEY_V], &"map": [KEY_M], &"jobs": [KEY_J],
	&"wingmen": [KEY_Z], &"chat": [KEY_ENTER], &"pause": [KEY_ESCAPE], &"skip_radio": [KEY_BACKSPACE],
}
const PAD_BUTTONS := {
	&"ship_fire": JOY_BUTTON_RIGHT_SHOULDER, &"ship_missile": JOY_BUTTON_LEFT_SHOULDER, &"ship_boost": JOY_BUTTON_A,
	&"ship_cruise": JOY_BUTTON_Y, &"ship_kill": JOY_BUTTON_B, &"ship_flare": JOY_BUTTON_DPAD_DOWN, &"target_next": JOY_BUTTON_DPAD_RIGHT,
	&"car_handbrake": JOY_BUTTON_A, &"car_nitro": JOY_BUTTON_B, &"car_gadget": JOY_BUTTON_Y, &"car_look_back": JOY_BUTTON_RIGHT_STICK,
	&"interact": JOY_BUTTON_X, &"pause": JOY_BUTTON_START, &"map": JOY_BUTTON_BACK, &"camera": JOY_BUTTON_DPAD_UP,
}
const PAD_AXES := {
	&"car_throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0], &"car_brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	&"car_left": [JOY_AXIS_LEFT_X, -1.0], &"car_right": [JOY_AXIS_LEFT_X, 1.0],
	&"ship_throttle_up": [JOY_AXIS_TRIGGER_RIGHT, 1.0], &"ship_throttle_down": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	&"ship_strafe_left": [JOY_AXIS_LEFT_X, -1.0], &"ship_strafe_right": [JOY_AXIS_LEFT_X, 1.0],
	&"ship_rise": [JOY_AXIS_LEFT_Y, -1.0], &"ship_sink": [JOY_AXIS_LEFT_Y, 1.0],
}


func _enter_tree() -> void:
	for action: StringName in MAP:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.15)
		for code: int in MAP[action]:
			if code < 16:
				var mb := InputEventMouseButton.new()
				mb.button_index = code as MouseButton
				InputMap.action_add_event(action, mb)
			else:
				var k := InputEventKey.new()
				k.physical_keycode = code as Key
				InputMap.action_add_event(action, k)
	for action: StringName in PAD_BUTTONS:
		var b := InputEventJoypadButton.new()
		b.button_index = PAD_BUTTONS[action]
		InputMap.action_add_event(action, b)
	for action: StringName in PAD_AXES:
		var a := InputEventJoypadMotion.new()
		a.axis = PAD_AXES[action][0]
		a.axis_value = PAD_AXES[action][1]
		InputMap.action_add_event(action, a)


## Human-readable key for prompts, e.g. key(&"interact") -> "F".
func key(action: StringName) -> String:
	var code: int = MAP[action][0]
	match code:
		MOUSE_BUTTON_LEFT: return "LMB"
		MOUSE_BUTTON_RIGHT: return "RMB"
	return OS.get_keycode_string(code)
