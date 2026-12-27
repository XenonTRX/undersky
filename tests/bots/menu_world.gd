extends Node
## The menus as the player meets them in the world: every key that opens and closes one, the pause, the map and its
## waypoint, the job board, the doors that stay shut in a chase. Takes pictures on the way when there is a window.
##   tools/run.sh --mode=car --bot=res://tests/bots/menu_world.gd --profile=menus --out=/tmp/m

var host: MenuHost
var bad: Array[String] = []
const FAKE := [
	{id = &"x1", title = "The Polite Burglary", giver = &"sable", kind = &"vault", island = &"cinder", payout = 5200, tier = 2, brief = "Mister Quince keeps two sets of books and one safe. We want the safe."},
	{id = &"x2", title = "The Wedding Cake", giver = &"pip", kind = &"courier", island = &"mirrorlake", payout = 2600, tier = 1, brief = "Lady Umber is getting married on Mirrorlake. The cake is on Halcyon."},
	{id = &"x3", title = "Wide Load", giver = &"bram", kind = &"truck", island = &"halcyon", payout = 7400, tier = 3, brief = "Bullion truck on Halcyon. The driver is paid by the hour, so he won't rush."},
	{id = &"x4", title = "Right of Way", giver = &"vesper", kind = &"hunt", island = &"vantage", payout = 9100, tier = 4, brief = "Somebody keeps shooting at the postmen off Vantage. Shoot back."},
	{id = &"x5", title = "Second Verse", giver = &"isolde", kind = &"relic", island = &"palisade", payout = 12800, tier = 5, brief = "Something in the Weeping Choir hums at breakfast. Bring me the tune."},
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	host = get_tree().get_first_node_in_group(&"menu_host")
	if host == null:
		Dev.finish(false, "no menu host in the world")
		return
	Events.menu_closed.connect(func(m: StringName) -> void: closed.append(m))
	if not await _run(): bad.append("the run broke off")
	Dev.finish(bad.is_empty(), "menus in the world" if bad.is_empty() else "\n  ".join(bad))

var closed: Array[StringName] = []


func _check(ok: bool, what: String) -> void:
	if not ok: bad.append(what)


func _wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code; e.keycode = code; e.pressed = down
		e.set_meta(&"bot", true)
		get_viewport().push_input(e)
	await _wait(0.05)


func _snap(n: String, wait: float = 0.6) -> void:
	if DisplayServer.get_name() == "headless": return
	await _wait(wait)
	await Dev.shot(n)


func _open_is(what: StringName, type: Variant, note: String) -> void:
	_check(host.menu == what and Game.in_menu and is_instance_of(host.stack.top(), type), "%s: menu=%s in_menu=%s top=%s" % [note, host.menu, Game.in_menu, host.stack.top()])
	_check(get_tree().paused == not Net.online, "%s: paused=%s" % [note, get_tree().paused])


func _closed_is(note: String) -> void:
	_check(host.menu == &"" and not Game.in_menu and not get_tree().paused and host.stack.screens.is_empty(), "%s: still open (%s)" % [note, host.menu])


func _run() -> bool:
	for i in 60:
		if Game.player.mode in [PlayerController.Mode.DRIVING, PlayerController.Mode.FLYING]: break
		await _wait(0.1)
	await _wait(0.5)
	# pause and everything under it
	await _key(KEY_ESCAPE)
	_open_is(&"pause", PauseScreen, "escape")
	await _snap("pause")
	await _key(KEY_DOWN); await _key(KEY_DOWN); await _key(KEY_ENTER)
	_open_is(&"pause", SettingsScreen, "settings from pause")
	await _key(KEY_ESCAPE)
	_open_is(&"pause", PauseScreen, "back from settings")
	await _key(KEY_ESCAPE)
	_closed_is("escape twice")
	_check(closed == [&"pause"], "menu_closed said %s" % [closed])
	# map
	await _key(KEY_M)
	_open_is(&"map", MapMenu, "map key")
	var map := host.stack.top() as MapMenu
	if Game.player.mode == PlayerController.Mode.DRIVING:
		_check(map.streets, "the map does not open on the streets while driving")
		await _key(KEY_DOWN)
		await _snap("map_streets")
		await _key(KEY_Q)
	_check(not map.streets, "Q does not turn the page")
	await _key(KEY_DOWN); await _key(KEY_DOWN)
	await _snap("map_sky")
	var want: Dictionary = map.picked
	await _key(KEY_ENTER)
	_check(MapMenu.has_waypoint() and MapMenu.waypoint == want.get("pos"), "enter did not set the waypoint")
	await _snap("map_waypoint", 0.3)
	await _key(KEY_ENTER)
	_check(not MapMenu.has_waypoint(), "a second enter did not clear it")
	await _key(KEY_ENTER)
	await _key(KEY_M)
	_closed_is("map key again")
	_check(MapMenu.has_waypoint(), "the waypoint went away with the map")
	MapMenu.set_waypoint(Game.vehicle().global_position, "Here")
	await _wait(0.6)
	_check(not MapMenu.has_waypoint(), "the waypoint outlived arriving")
	# job board
	JobsScreen.stand_in = FAKE if Missions.offers(&"halcyon").is_empty() else []
	Events.open_menu.emit(&"jobs", {island = &"halcyon"})
	_open_is(&"jobs", JobsScreen, "job board")
	var jobs := host.stack.top() as JobsScreen
	_check(not jobs.job.is_empty(), "the board shows no job")
	await _snap("jobs", 1.4)
	await _key(KEY_DOWN); await _key(KEY_DOWN)
	await _snap("jobs_b", 1.2)
	await _key(KEY_ESCAPE)
	_closed_is("job board")
	await _key(KEY_J)
	if Game.player.mode in [PlayerController.Mode.FLYING, PlayerController.Mode.DRIVING]:
		_open_is(&"jobs", JobsScreen, "jobs key")
		await _snap("jobs_remote", 0.8)
		await _key(KEY_J)
		_closed_is("jobs key again")
	# shops over the living world
	Events.open_menu.emit(&"garage_car", {island = &"halcyon"})
	_open_is(&"garage_car", GarageScreen, "garage")
	_check(get_tree().root.disable_3d, "the island is still drawn behind the garage")
	await _snap("garage", 1.0)
	await _key(KEY_ESCAPE)
	_closed_is("garage")
	await _wait(0.3)
	_check(not get_tree().root.disable_3d, "no world after the garage")
	# doors that stay shut
	var was := Heat.state
	Heat.state = Heat.State.PURSUIT
	Events.open_menu.emit(&"garage_car", {island = &"halcyon"})
	_closed_is("garage in a chase")
	await _key(KEY_ESCAPE)
	_open_is(&"pause", PauseScreen, "pause in a chase")
	await _key(KEY_ESCAPE)
	Heat.state = was
	# doors on the islands
	for what: String in ["garage_car", "jobs"]:
		_check(host.get_children().any(func(c: Node) -> bool: return c is Interactable and String(c.name).begins_with(what)), "no %s door on any island" % what)
	await _snap("after", 0.5)
	return true
