class_name MenuHost
extends CanvasLayer
## Lives in the world and answers Events.open_menu. The only place that sets Game.in_menu, the mouse mode and the pause,
## so every way in and out of a menu leaves them right. Also puts the garage and job board Interactables on the islands.
##
## Menus: pause | map | jobs | garage_car | garage_ship | hangar | settings | controls. context may carry {island, section}.
## "jobs" with {remote = true} is the job list opened away from a board.

const CLOSED_TO_THE_WANTED := [&"garage_car", &"jobs"]
var stack: MenuStack
var menu: StringName = &""                 ## the menu that was opened, empty when none is
var _tick := 0


func _ready() -> void:
	MapMenu.clear_waypoint(false)          # they belong to a session
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"menu_host")
	stack = MenuStack.new()
	add_child(stack)
	stack.emptied.connect(_on_emptied)
	Events.open_menu.connect(open)
	Net.disconnected.connect(func(reason: String) -> void: MainMenu.notice = reason)
	for isl: Island in Game.world.islands.values():
		for t: Transform3D in isl.places(&"garage"): _spot(t, "Garage", 11.0, &"garage_car", isl.id)
		for t: Transform3D in isl.places(&"jobs"): _spot(t, "Job board", 10.0, &"jobs", isl.id)


func _exit_tree() -> void:
	if menu != &"":
		Game.in_menu = false
		get_tree().paused = false


func _spot(t: Transform3D, prompt: String, radius: float, what: StringName, island: StringName) -> void:
	var i := Interactable.make(prompt, radius)
	i.name = "%s_%s" % [what, island]
	add_child(i, true)
	i.global_transform = t
	i.used.connect(func(_p: PlayerController) -> void: Events.open_menu.emit(what, {island = island}))


static func make_screen(id: StringName, ctx: Dictionary) -> MenuScreen:
	match id:
		&"pause": return PauseScreen.new()
		&"settings": return SettingsScreen.new()
		&"controls": return ControlsScreen.new()
		&"garage_car": return GarageScreen.new()
		&"garage_ship", &"hangar": return HangarScreen.new()
		&"jobs": return JobsScreen.new()
		&"map": return MapMenu.new()
	return null


func open(id: StringName, ctx: Dictionary = {}) -> void:
	if id in CLOSED_TO_THE_WANTED and Heat.state == Heat.State.PURSUIT and not ctx.get("remote", false):
		Events.notify.emit("Nobody opens the door to sirens. Lose them first.", &"bad")
		Sfx.play(&"ui_denied")
		return
	var s := make_screen(id, ctx)
	if s == null:
		return
	if menu != &"":                        # one menu asking for another: swap, stay open
		stack.push(s, ctx)
		return
	menu = id
	Game.in_menu = true
	_mouse(Input.MOUSE_MODE_VISIBLE)
	if not Net.online:
		get_tree().paused = true
	Sfx.play(&"ui_open", -4.0)
	stack.push(s, ctx)


func close() -> void: stack.clear()


func _on_emptied() -> void:
	if menu == &"":
		return
	var was := menu
	menu = &""
	Game.in_menu = false
	get_tree().paused = false
	var flying := Game.player != null and Game.player.mode == PlayerController.Mode.FLYING
	_mouse(Input.MOUSE_MODE_CONFINED_HIDDEN if flying else Input.MOUSE_MODE_HIDDEN)
	Events.menu_closed.emit(was)


## A waypoint has done its job once you are there.
func _physics_process(_d: float) -> void:
	_tick = (_tick + 1) % 15
	if _tick != 0 or not MapMenu.has_waypoint() or Game.vehicle() == null:
		return
	var near := 26.0 if Game.player.mode == PlayerController.Mode.DRIVING else 420.0
	if Game.vehicle().global_position.distance_to(MapMenu.waypoint) < near:
		Events.notify.emit("You are there: %s" % MapMenu.waypoint_name, &"good")
		MapMenu.clear_waypoint(false)


## Automated runs leave the real pointer alone.
func _mouse(mode: Input.MouseMode) -> void:
	if not Dev.active or Dev.has("human"):
		Input.mouse_mode = mode


func _unhandled_input(e: InputEvent) -> void:
	if menu != &"" or Game.player == null or not e.is_pressed() or e.is_echo():
		return
	if Dev.active and not Dev.has("human") and not e.has_meta(&"bot"):
		return
	if e.is_action(&"pause"): _open_by_key(&"pause")
	elif e.is_action(&"map"): _open_by_key(&"map")
	elif e.is_action(&"jobs") and Game.player.mode in [PlayerController.Mode.FLYING, PlayerController.Mode.DRIVING]: _open_by_key(&"jobs", {remote = true})


func _open_by_key(id: StringName, ctx: Dictionary = {}) -> void:
	get_viewport().set_input_as_handled()
	Events.open_menu.emit(id, ctx)
