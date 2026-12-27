class_name HomeScreen
extends MenuScreen
## The title screen's own list.

const ROW := 70.0
var _call: SlabButton


func _init() -> void:
	super()
	veil = Veil.NONE


func build() -> void:
	put(Wordmark.new(), Rect2(PAD + 16, 74, 760, 130))
	var line := UiKit.label("Freelance heists across the floating islands", 22, UiKit.TEXT.lerp(UiKit.HOT, 0.25))
	put(line, Rect2(PAD + 14, 208, 640, 32))
	var fresh := not FileAccess.file_exists(Profile.path)
	var isl: Dictionary = Db.ISLANDS.get(Profile.data.last_island, Db.ISLANDS[&"halcyon"])
	var rows: Array = [
		["Fly solo" if fresh else "Continue", "A courier ship, a dented hatchback and no plan" if fresh else "%s   %s" % [isl.name, UiKit.money(Profile.credits())], _solo],
		["Host a crew", "Two to four players, your world", func() -> void: stack.push(HostScreen.new())],
		["Join a crew", "You need the host's address", func() -> void: stack.push(JoinScreen.new())],
		["Callsign", " ", func() -> void: stack.push(CallsignScreen.new())],
		["Settings", "", func() -> void: stack.push(SettingsScreen.new())],
		["Controls", "", func() -> void: stack.push(ControlsScreen.new())],
		["Quit", "", _quit],
	]
	var y := 288.0
	var x0 := PAD + 110.0
	for i in rows.size():
		var b := SlabButton.make(rows[i][0], SlabButton.Look.BIG, rows[i][1])
		var h := ROW if rows[i][1] != "" else 52.0
		put(b, Rect2(x0 - (y - 288.0) * MenuKit.LEAN, y, 470, h))   # the list leans with the type
		b.pressed.connect(rows[i][2])
		y += h + 6.0
		if i == 0: first = b
		if rows[i][0] == "Callsign": _call = b


func shown() -> void:
	if _call: _call.sub = String(Profile.data.callsign); _call.queue_redraw()


func hints() -> Array: return [["Up Down", "Choose", Callable()], ["Enter", "Select", Callable()]]


func back() -> bool:
	_quit()
	return true


func _solo() -> void:
	Net.leave()                          # refreshes the crew list with the current callsign
	LoadingScreen.ensure(get_tree())
	Game.start_world()


func _quit() -> void:
	stack.push(AskScreen.make("Quit", "The islands will still be floating when you get back.", [["Quit", Game.quit], ["Stay", Callable()]]))
