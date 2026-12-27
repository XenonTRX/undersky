extends Node
## V goes round near, far and hood with a real key press and says which. The first drive names the keys. None of it
## touches the settings file, which is the player's own.
##   HEADLESS=1 tools/run.sh --human --coach --mode=car --bot=res://tests/bots/camera_keys.gd

func _ready() -> void:
	var said := []
	Events.notify.connect(func(t: String, _k: StringName) -> void:
		if t.begins_with("Camera"): said.append(t))
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	await get_tree().create_timer(1.0).timeout
	var hud: Hud = get_tree().root.find_children("*", "Hud", true, false)[0]
	var file := FileAccess.get_file_as_string(Settings.PATH)
	Settings.set_v(&"car_view", 0)
	var got := []
	for i in 3:
		for down: bool in [true, false]:
			var e: InputEvent = InputMap.action_get_events(&"camera")[0].duplicate()
			e.set(&"pressed", down)
			Input.parse_input_event(e)
			await get_tree().process_frame
			await get_tree().process_frame
		got.append([int(CarCameraRig.view), int(Settings.get_v(&"car_view"))])
	var parked := hud.prompt._hint
	Input.action_press(&"car_throttle")
	var t := 0.0
	while not hud.prompt._text.contains("Change camera") and t < 15.0: # F's prompt beside the ship goes first
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	var hint := hud.prompt._text
	Input.action_release(&"car_throttle")
	var kept := file == FileAccess.get_file_as_string(Settings.PATH)
	Dev.finish(got == [[1, 1], [2, 2], [0, 0]] and said == ["Camera: far", "Camera: hood", "Camera: near"] and parked == "" and hint.contains("Change camera") and kept,
		"%s %s, parked '%s', driving '%s', settings file %s" % [got, said, parked, hint, "untouched" if kept else "CHANGED"])
