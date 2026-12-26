extends Node
## Comms queue. A line is {who: StringName, text: String, mood: neutral|happy|angry|worried, prio: int}.
## Lines play one at a time; higher prio interrupts lower. The HUD listens to Events.radio_started/finished.

var _queue: Array = []
var current: Dictionary = {}
var _t := 0.0
var _cooldowns: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Say one line locally. key + cooldown stop barks repeating, e.g. say(&"pip", "Behind you!", &"worried", 1, &"behind", 20.0)
func say(who: StringName, text: String, mood: StringName = &"neutral", prio: int = 1, key: StringName = &"", cooldown: float = 0.0) -> void:
	if key != &"":
		var now := Time.get_ticks_msec() / 1000.0
		if now < float(_cooldowns.get(key, -1.0)):
			return
		_cooldowns[key] = now + cooldown
	var line := {who = who, text = text, mood = mood, prio = prio}
	if not current.is_empty() and prio > int(current.prio) and prio >= 3:
		_queue.push_front(line)
		_finish()
		return
	if _queue.size() > 6 and prio < 2:
		return
	_queue.append(line)


## Play a scripted exchange: [["juno", "text", "mood"], ...]. Host calls this to reach the whole crew.
func script(lines: Array, prio: int = 2) -> void:
	_rpc_script.rpc(lines, prio)


@rpc("authority", "reliable", "call_local")
func _rpc_script(lines: Array, prio: int) -> void:
	for l: Array in lines:
		say(StringName(l[0]), String(l[1]), StringName(l[2]) if l.size() > 2 else &"neutral", prio)


func skip() -> void:
	if not current.is_empty():
		_finish()


func clear() -> void:
	_queue.clear()
	if not current.is_empty():
		_finish()


func busy() -> bool: return not current.is_empty() or not _queue.is_empty()


func _process(delta: float) -> void:
	if not current.is_empty():
		_t -= delta
		if _t <= 0.0:
			_finish()
	elif not _queue.is_empty():
		current = _queue.pop_front()
		current.duration = clampf(1.1 + String(current.text).length() * 0.055, 1.8, 8.0)
		_t = current.duration
		Events.radio_started.emit(current)


func _finish() -> void:
	current = {}
	Events.radio_finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"skip_radio"):
		skip()
