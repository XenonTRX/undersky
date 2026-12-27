class_name JoinScreen
extends MenuScreen
## Dial a host. Every way this can go wrong ends in a sentence on this screen, with the address still in the field.

enum State { IDLE, LOOKUP, CALLING, WAITING, FAILED }

const LOOKUP_TIME := 6.0
const CALL_TIME := 9.0
var state := State.IDLE
var message := ""                       ## what the status line says, for tests too
var _field: LineEdit
var _go: SlabButton
var _status: Control
var _crew: CrewList
var _t := 0.0
var _lookup := -1
var _host := ""
var _port := 0


func _init() -> void:
	super()
	title = "Join a crew"; kicker = "Dial the host"


func build() -> void:
	_field = LineEdit.new()
	_field.placeholder_text = "192.168.1.20"
	_field.text = String(Profile.data.flags.get("last_host", ""))
	_field.select_all_on_focus = true
	put(_field, Rect2(PAD + 20, 186, 520, 60))
	_field.text_submitted.connect(func(t: String) -> void: dial(t))
	_go = SlabButton.make("Connect", SlabButton.Look.ACTION)
	put(_go, Rect2(PAD + 560, 185, 250, 62))
	_go.pressed.connect(func() -> void:
		if state in [State.IDLE, State.FAILED]: dial(_field.text)
		else: cancel())
	var l := UiKit.label("The host sees their address on their lobby screen. It must be on your network, on a shared VPN, or a public address with UDP port %d forwarded." % Net.PORT, 18, UiKit.TEXT.lerp(UiKit.DIM, 0.45))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(l, Rect2(PAD + 24, 262, 760, 60))
	_status = Control.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(_status, Rect2(PAD + 12, 344, 800, 100))
	_status.draw.connect(_draw_status)
	_crew = CrewList.new(); _crew.visible = false
	put(_crew, Rect2(PAD + 20, 452, 560, 240))
	first = _field
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(_on_refused)


func enter(instant: bool = false) -> void:
	super.enter(instant)
	_field.edit()


## "host", "host:port" or "[v6]:port" -> [host, port], or [error text].
static func parse(raw: String) -> Array:
	var s := raw.strip_edges().replace("udp://", "")
	if s == "":
		return ["Type the host's address first."]
	var host := s; var port := str(AddressCard.port())
	if s.begins_with("["):
		var e := s.find("]")
		if e < 0: return ["That address has a bracket missing."]
		host = s.substr(1, e - 1)
		if s.substr(e + 1).begins_with(":"): port = s.substr(e + 2)
	elif s.count(":") == 1:
		host = s.get_slice(":", 0); port = s.get_slice(":", 1)
	if host == "" or " " in host:
		return ["That does not look like an address."]
	if not port.is_valid_int() or int(port) < 1 or int(port) > 65535:
		return ["The port must be a number from 1 to 65535."]
	return [host, int(port)]


func dial(raw: String) -> void:
	if state in [State.LOOKUP, State.CALLING, State.WAITING]:
		return
	var a := parse(raw)
	if a.size() == 1:
		_fail(a[0])
		return
	_host = a[0]; _port = a[1]
	Profile.data.flags.last_host = raw.strip_edges()
	Sfx.play(&"ui_accept", -4.0)
	if _host.is_valid_ip_address():
		_call(_host)
	else:
		_lookup = IP.resolve_hostname_queue_item(_host, IP.TYPE_IPV4)
		_set_state(State.LOOKUP, "Looking up %s" % _host)


func _call(ip: String) -> void:
	var err := Net.join(ip, _port)
	if err != OK:
		_fail("This machine could not open a connection (%s)." % error_string(err).to_lower())
		return
	_set_state(State.CALLING, "Calling %s" % _host)


func _on_connected() -> void:
	_set_state(State.WAITING, "On the line. The host will launch when everyone is ready.")
	_crew.visible = true
	Sfx.play(&"radio_open", -4.0)


func _on_refused(_why: String) -> void:
	if state == State.CALLING: _fail(_no_answer())


func _no_answer() -> String:
	return "No answer from %s. Check the address, that the host's lobby is open, and that UDP port %d can get through. A crew of four is full." % [_host, _port]


func cancel() -> void:
	_hang_up()
	_set_state(State.IDLE, "")


func _hang_up() -> void:
	if _lookup >= 0:
		IP.erase_resolve_item(_lookup); _lookup = -1
	if state in [State.CALLING, State.WAITING]:
		Net.leave()


func _fail(why: String) -> void:
	_hang_up()
	_set_state(State.FAILED, why)
	Sfx.play(&"ui_denied", -3.0)
	if stack and stack.top() == self: _field.grab_focus()


func _set_state(s: State, text: String) -> void:
	state = s; message = text; _t = 0.0
	var busy := s in [State.LOOKUP, State.CALLING, State.WAITING]
	_go.text = "Hang up" if busy else "Connect"
	_go.accent = UiKit.COLD if busy else UiKit.HOT
	_field.editable = not busy
	_crew.visible = s == State.WAITING
	if busy and stack and stack.top() == self: _go.grab_focus()
	_status.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	match state:
		State.LOOKUP:
			var st := IP.get_resolve_item_status(_lookup)
			if st == IP.RESOLVER_STATUS_DONE:
				var ip := IP.get_resolve_item_address(_lookup)
				IP.erase_resolve_item(_lookup); _lookup = -1
				if ip == "": _fail("There is no machine called %s. Check the spelling." % _host)
				else: _call(ip)
			elif st == IP.RESOLVER_STATUS_ERROR or _t > LOOKUP_TIME:
				_fail("There is no machine called %s. Check the spelling." % _host)
		State.CALLING:
			if _t > CALL_TIME: _fail(_no_answer())
	if state in [State.LOOKUP, State.CALLING, State.WAITING]:
		_status.queue_redraw()


func _draw_status() -> void:
	if message == "":
		return
	var c: Color = {State.FAILED: UiKit.BAD, State.WAITING: UiKit.GOOD}.get(state, UiKit.COLD)
	var f := UiKit.font(&"body")
	var tall := f.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, 720, 20).y
	MenuKit.slab(_status, Rect2(0, 0, _status.size.x, tall + 30), MenuKit.SLAB_DEEP)
	MenuKit.glow_line(_status, Vector2((tall + 30) * MenuKit.LEAN, 0), Vector2(0, tall + 30), c, 3.0)
	_status.draw_multiline_string(f, Vector2(38, 36), message, HORIZONTAL_ALIGNMENT_LEFT, 720, 20, -1, UiKit.TEXT)
	if state in [State.LOOKUP, State.CALLING]:
		for i in 5:
			var a := 0.25 + 0.75 * maxf(sin(_t * 7.0 - i * 0.9), 0.0)
			MenuKit.slab(_status, Rect2(_status.size.x - 120 + i * 18, 22, 14, 18), Color(c, a))


func back() -> bool:
	_hang_up()
	return false


func hints() -> Array: return [["Enter", "Connect", func() -> void: _go.press()], ["Esc", "Back", go_back]]
