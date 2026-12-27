extends Node
## V goes round near, far and hood with a real key press, says which, and the choice is still there afterwards.
##   HEADLESS=1 tools/run.sh --human --mode=car --bot=res://tests/bots/camera_keys.gd

func _ready() -> void:
	var said := []
	Events.notify.connect(func(t: String, _k: StringName) -> void:
		if t.begins_with("Camera"): said.append(t))
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	await get_tree().create_timer(1.0).timeout
	var was := int(Settings.get_v(&"car_view"))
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
	Settings.set_v(&"car_view", was) # the settings file is the player's own
	Dev.finish(got == [[1, 1], [2, 2], [0, 0]] and said == ["Camera: far", "Camera: hood", "Camera: near"], "%s %s" % [got, said])
