class_name SettingsScreen
extends RailScreen
## Everything in Settings.DEFAULTS, applied the moment it changes. A key this file has never heard of still gets a row.

const SECTIONS := {
	&"picture": [&"quality", &"render_scale", &"fullscreen", &"vsync", &"fov", &"shake"],
	&"sound": [&"vol_master", &"vol_music", &"vol_sfx", &"vol_voice"],
	&"handling": [&"mouse_sens", &"invert_y", &"auto_target", &"car_view"],
	&"comms": [&"callsign", &"subtitles"],
}
## key -> [label, what it does, slider [lo, hi, step] or choices]
const ROWS := {
	&"quality": ["Detail", "Cloud, shadow and reflection quality. High is meant for a recent laptop.", [[0, "Low"], [1, "Medium"], [2, "High"], [3, "Ultra"]]],
	&"render_scale": ["Render scale", "Resolution of the 3D picture. The first thing to lower if the game stutters.", Vector3(0.4, 1.0, 0.05)],
	&"fullscreen": ["Full screen", "", []],
	&"vsync": ["Vertical sync", "Off lowers input lag and allows tearing.", []],
	&"fov": ["Field of view", "Wider feels faster. Boosting widens it further.", Vector3(60, 100, 1)],
	&"shake": ["Camera shake", "0 keeps the camera steady through everything.", Vector3(0, 1.5, 0.1)],
	&"vol_master": ["Everything", "", Vector3(0, 1, 0.05)],
	&"vol_music": ["Music", "Drops by itself while someone is on the radio.", Vector3(0, 1, 0.05)],
	&"vol_sfx": ["Engines and guns", "", Vector3(0, 1, 0.05)],
	&"vol_voice": ["Radio voices", "", Vector3(0, 1, 0.05)],
	&"mouse_sens": ["Mouse steering", "Higher reaches full turn closer to the middle of the screen.", Vector3(0.4, 2.5, 0.05)],
	&"invert_y": ["Invert pitch", "On: pull the mouse back to climb.", []],
	&"auto_target": ["Lock targets by itself", "Picks an enemy when a fight starts and the next one when it is gone.", []],
	&"car_view": ["Car camera", "V changes it while driving.", [[0, "Near"], [1, "Far"], [2, "Hood"]]],
	&"callsign": ["Callsign", "What your crew sees on the radar.", null],
	&"subtitles": ["Radio text", "The words under whoever is talking.", []],
}


func _init() -> void:
	super()
	title = "Settings"; kicker = "Changes apply straight away"
	column_rect = Rect2(346, 160, 780, 0)


func sections() -> Array:
	return [[&"picture", "Picture"], [&"sound", "Sound"], [&"handling", "Handling"], [&"comms", "Comms"], [&"save", "Save file"]]


func fill(id: StringName) -> void:
	if id == &"save":
		note("Your garage, credits and story progress live on this machine, in one file. Starting over clears all of it.")
		var b := SlabButton.make("Start over", SlabButton.Look.ROW)
		b.pressed.connect(_ask_reset)
		if Game.world:
			b.locked = true; b.tag = "From the title screen"
		rows.add_child(b)
		return
	var keys: Array = SECTIONS[id].duplicate()
	if id == &"handling":                 # anything added to Settings later lands here rather than nowhere
		for k: StringName in Settings.DEFAULTS:
			if not ROWS.has(k): keys.append(k)
	for k: StringName in keys:
		rows.add_child(row(k))
		var why := String(ROWS[k][1]) if ROWS.has(k) else ""
		if why != "":
			var l := note(why)
			l.add_theme_font_size_override(&"font_size", 17)
			l.custom_minimum_size.y = 34


static func has_row(key: StringName) -> bool:
	return SECTIONS.values().any(func(a: Array) -> bool: return key in a) and ROWS.has(key)


func row(key: StringName) -> SlabButton:
	var def: Array = ROWS.get(key, [String(key).capitalize(), "", []])
	var v: Variant = Settings.get_v(key)
	var r: SlabButton
	if key == &"callsign":
		r = SlabButton.make(def[0])
		r.tag = String(Profile.data.callsign); r.tag_color = UiKit.COLD
		r.pressed.connect(func() -> void: stack.push(CallsignScreen.new()))
	elif def[2] is Vector3:
		var s: Vector3 = def[2]
		var whole := s.z >= 1.0
		r = SlabValue.slider(def[0], float(v), s.x, s.y, s.z, func(x: Variant) -> String:
			return "%d°" % int(x) if whole else "%d%%" % roundi(float(x) * 100.0))
	else:
		var c: Array = def[2] if not (def[2] as Array).is_empty() else ([[false, "Off"], [true, "On"]] if v is bool else [[v, str(v)]])
		r = SlabValue.choice(def[0], int(v) if key in [&"quality", &"car_view"] else v, c)
	if r is SlabValue:
		(r as SlabValue).changed.connect(func(x: Variant) -> void: Settings.set_v(key, x))
	r.set_meta(&"key", key)
	return r


func shown() -> void:
	for c in rows.get_children():
		if c.get_meta(&"key", &"") == &"callsign": c.tag = String(Profile.data.callsign)


func _ask_reset() -> void:
	if Game.world: return
	stack.push(AskScreen.make("Start over", "Every ship, car, part and credit goes. There is no way to get them back.", [["Erase my save", func() -> void:
		var called := String(Profile.data.callsign)
		Profile.reset()
		Profile.data.callsign = called
		Profile.save()
		stack.toast("A clean slate and 5,000 credits", &"good")], ["Keep it", Callable()]]))


func hints() -> Array: return [["Left Right", "Change", Callable()], ["Q E", "Section", Callable()], ["Esc", "Back", go_back]]
