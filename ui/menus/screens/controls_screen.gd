class_name ControlsScreen
extends RailScreen
## The key sheet, read straight from Controls.MAP so it cannot go stale.

const NAMES := {
	&"ship_throttle_up": "Throttle up", &"ship_throttle_down": "Throttle down", &"ship_strafe_left": "Slide left", &"ship_strafe_right": "Slide right",
	&"ship_rise": "Rise", &"ship_sink": "Sink", &"ship_roll_left": "Roll left", &"ship_roll_right": "Roll right",
	&"ship_boost": "Afterburner", &"ship_cruise": "Cruise drive", &"ship_level": "Drift to your shard's altitude", &"ship_kill": "Engine kill",
	&"ship_mouse_free": "Mouse steers / aims only", &"ship_fire": "Guns", &"ship_missile": "Missiles", &"ship_flare": "Flares",
	&"target_nearest": "Target under the cursor", &"target_next": "Next target", &"target_row": "From the list",
	&"car_throttle": "Throttle", &"car_brake": "Brake, then reverse", &"car_left": "Steer left", &"car_right": "Steer right",
	&"car_handbrake": "Handbrake", &"car_nitro": "Nitrous", &"car_gadget": "Gadget", &"car_reset": "Back on the road", &"car_look_back": "Look back", &"car_horn": "Horn",
	&"interact": "Use, land, load up", &"camera": "Change camera", &"map": "Map", &"jobs": "Jobs", &"wingmen": "Orders to wingmates",
	&"chat": "Chat", &"pause": "Pause, back", &"skip_radio": "Hang up on the radio",
}
const ADVICE := {
	&"ship": "The ship turns towards the cursor, harder the further out it is. Kill the engines to keep your momentum and point the guns anywhere.",
	&"car": "Tap the handbrake to start a slide, then hold it on the throttle. Sliding, near misses and airtime refill the nitrous.",
	&"shared": "A gamepad works everywhere too. The mouse and keyboard are what it was tuned for.",
}


func _init() -> void:
	super()
	title = "Controls"; kicker = "Mouse and keyboard"
	column_rect = Rect2(346, 150, 900, 0)


func sections() -> Array: return [[&"ship", "Flying"], [&"car", "Driving"], [&"shared", "Everywhere"]]


static func group_of(action: StringName) -> StringName:
	var s := String(action)
	return &"ship" if s.begins_with("ship_") or s.begins_with("target_") else (&"car" if s.begins_with("car_") else &"shared")


static func label_of(action: StringName) -> String: return NAMES.get(action, String(action).capitalize())


static func keys_of(action: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for code: int in Controls.MAP[action]:
		out.append({MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", KEY_ESCAPE: "Esc"}.get(code, OS.get_keycode_string(code)))
	return out


func fill(id: StringName) -> void:
	note(ADVICE[id], UiKit.TEXT.lerp(UiKit.DIM, 0.3)).custom_minimum_size.y = 62
	var sheet := Control.new()
	var list: Array = Controls.MAP.keys().filter(func(a: StringName) -> bool: return group_of(a) == id)
	var per := ceili(list.size() / 2.0)
	sheet.custom_minimum_size.y = per * 46.0 + 8.0
	sheet.draw.connect(func() -> void:
		for i in list.size():
			var at := Vector2((i / per) * 440.0, (i % per) * 46.0)
			MenuKit.slab(sheet, Rect2(at, Vector2(426, 42)), MenuKit.SLAB)
			MenuKit.text(sheet, at + Vector2(22, 28), label_of(list[i]), 18, UiKit.TEXT)
			var x := at.x + 410.0
			var ks := keys_of(list[i])
			for k in range(ks.size() - 1, -1, -1):
				x -= maxf(MenuKit.text_width(ks[k], 15, &"mono") + 20.0, 30.0)
				MenuKit.keycap(sheet, Vector2(x, at.y + 8), ks[k], UiKit.COLD)
				x -= 8.0)
	rows.add_child(sheet)


func hints() -> Array: return [["Up Down", "Section", Callable()], ["Esc", "Back", go_back]]
