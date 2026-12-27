class_name PauseScreen
extends MenuScreen
## Solo stops the world; with a crew the world goes on without you, and says so.

var _job: Control


func _init() -> void:
	super()
	title = "Paused"


func build() -> void:
	var solo := not Net.online
	set_title("Paused" if solo else "Stepped out", "The sky can wait" if solo else "The world is still running")
	var rows: Array = [
		["Resume", close],
		["Map", func() -> void: stack.push(MapMenu.new())],
		["Settings", func() -> void: stack.push(SettingsScreen.new())],
		["Controls", func() -> void: stack.push(ControlsScreen.new())],
		["Leave to title", _ask_leave],
		["Quit game", _ask_quit],
	]
	var y := 186.0
	for r: Array in rows:
		var b := SlabButton.make(r[0], SlabButton.Look.BIG)
		put(b, Rect2(PAD + 96.0 - (y - 186.0) * MenuKit.LEAN, y, 430, 58))
		b.pressed.connect(r[1])
		if first == null: first = b
		y += 64.0
	put(UiKit.label("CREW", 16, UiKit.COLD, &"mono"), Rect2(850, 150, 300, 26))
	var crew := CrewList.new()
	put(crew, Rect2(836, 184, 560, 240))
	if solo:
		crew.empty_text = "Flying alone"
		_job_card(446)
	elif Net.is_host():
		put(AddressCard.new(), Rect2(836, 440, 640, 300))
	else:
		_job_card(446)


func _job_card(y: float) -> void:
	_job = Control.new()
	_job.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(_job, Rect2(836, y, 560, 150))
	_job.draw.connect(func() -> void:
		var m: Dictionary = Missions.active
		MenuKit.text(_job, Vector2(14, 16), "CURRENT JOB", 16, UiKit.COLD, &"mono")
		MenuKit.slab(_job, Rect2(0, 30, _job.size.x, 104), MenuKit.SLAB)
		if m.is_empty():
			MenuKit.text(_job, Vector2(44, 88), "Nothing on. Job boards are on every island.", 19, UiKit.DIM)
			return
		MenuKit.text(_job, Vector2(44, 70), String(m.get("title", "Job")), 25, UiKit.TEXT, &"title", 490)
		MenuKit.text(_job, Vector2(38, 104), String(Missions.objective.get("text", "")), 18, UiKit.TEXT.lerp(UiKit.DIM, 0.3), &"body", 490))


func _leave_warning() -> String:
	var s := "Your garage and credits are saved."
	if not Missions.active.is_empty(): s += " The job you are on is not."
	if Net.online and Net.is_host(): s += " You are the host, so the whole crew goes with you."
	return s


func _ask_leave() -> void:
	stack.push(AskScreen.make("Leave to title", _leave_warning(), [["Leave", Game.to_menu], ["Stay", Callable()]]))


func _ask_quit() -> void:
	stack.push(AskScreen.make("Quit game", _leave_warning(), [["Quit", Game.quit], ["Stay", Callable()]]))


func hints() -> Array: return [["Enter", "Select", Callable()], ["Esc", "Resume", go_back]]
