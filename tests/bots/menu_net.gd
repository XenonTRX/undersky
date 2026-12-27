extends Node
## The lobby from both ends. Run on the title: --role=host waits for a crew member and launches; --role=join first walks
## into every kind of failure, then dials the host and must end up in its world; --role=ghost joins and is hung up on.
##   for r in host join; do HEADLESS=1 tools/run.sh --scene=res://ui/menus/main_menu.tscn --bot=res://tests/bots/menu_net.gd --role=$r --port=27555 --profile=n_$r --max=60 & done; wait

var menu: MainMenu
var bad: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _wait(0.4)
	menu = get_tree().current_scene as MainMenu
	match Dev.opt("role", "join"):
		"host": await _host()
		"join": await _join()
		"closer": await _closer()
		"ghost": await _ghost()
	Dev.finish(bad.is_empty(), "lobby, %s" % Dev.opt("role", "join") if bad.is_empty() else "\n  ".join(bad))


func _check(ok: bool, what: String) -> void:
	if not ok: bad.append(what)


func _wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout


## Waits for something to become true.
func _until(what: Callable, seconds: float, note: String) -> bool:
	var t := 0.0
	while not what.call():
		await _wait(0.05)
		t += 0.05
		if t > seconds:
			bad.append("timed out: " + note)
			return false
	return true


func _press(text: String) -> void:
	for b: Node in menu.stack.top().find_children("*", "SlabButton", true, false):
		if (b as SlabButton).text == text:
			(b as SlabButton).press()
			return
	bad.append("no button %s on %s" % [text, menu.stack.top()])


func _host() -> void:
	_press("Host a crew")
	_check(Net.online and Net.is_host() and menu.stack.top() is HostScreen, "hosting did not start")
	if not await _until(func() -> bool: return Net.roster.size() == 2, 30.0, "nobody joined"): return
	await _wait(0.6)
	_press("Launch")
	if not await _until(func() -> bool: return Game.player != null and Net.ready_peers().size() == 1, 30.0, "the crew member never got into the world"): return
	await _until(func() -> bool: return Net.roster.size() == 1, 15.0, "the crew member never left")


func _join() -> void:
	_press("Join a crew")
	var j := menu.stack.top() as JoinScreen
	for c: Array in [["", "Type"], ["what is this", "does not look like"], ["127.0.0.1:99999", "port must be"], ["no-such-machine.invalid", "no machine called"]]:
		j.dial(c[0])
		await _until(func() -> bool: return j.state == JoinScreen.State.FAILED, 8.0, "'%s' never failed" % c[0])
		_check(c[1] in j.message, "'%s' said: %s" % [c[0], j.message])
		_check(not Net.online, "still online after '%s'" % c[0])
	# nobody there
	j.dial("127.0.0.1:%d" % (int(Dev.opt("port")) + 1))
	_check(j.state == JoinScreen.State.CALLING, "not calling")
	await _until(func() -> bool: return j.state == JoinScreen.State.FAILED, 10.0, "a dead address never failed")
	_check("No answer" in j.message and not Net.online, "dead address said: %s" % j.message)
	# hanging up halfway leaves nothing behind
	j.dial("127.0.0.1:%d" % (int(Dev.opt("port")) + 1))
	j.cancel()
	_check(j.state == JoinScreen.State.IDLE and not Net.online, "hanging up did not")
	# the real one, by name
	j.dial("localhost:%s" % Dev.opt("port"))
	if not await _until(func() -> bool: return j.state == JoinScreen.State.WAITING, 10.0, "could not reach the host: %s" % j.message): return
	await _until(func() -> bool: return Net.roster.size() == 2, 3.0, "crew list stayed empty")
	if not await _until(func() -> bool: return Game.player != null, 30.0, "never entered the world"): return
	await _wait(1.0)
	Game.to_menu()
	await _wait(0.5)
	_check(get_tree().current_scene is MainMenu and not Net.online, "leaving did not lead back to the title")


## Hosts, lets somebody in, and closes the lobby on them.
func _closer() -> void:
	_press("Host a crew")
	if not await _until(func() -> bool: return Net.roster.size() == 2, 20.0, "nobody joined"): return
	await _wait(0.5)
	menu.stack.back()
	_check(not Net.online and menu.stack.top() is HomeScreen, "leaving the lobby did not hang up")
	await _wait(1.0)
	# somebody else has the port
	var other := ENetMultiplayerPeer.new()
	other.create_server(int(Dev.opt("port")), 1)
	_press("Host a crew")
	await _wait(0.2)
	_check(menu.stack.top() is AskScreen and not Net.online, "a taken port was not explained")
	menu.stack.back()
	_check(menu.stack.top() is HomeScreen, "no way back from a taken port")
	other.close()


func _ghost() -> void:
	_press("Join a crew")
	var j := menu.stack.top() as JoinScreen
	j.dial("127.0.0.1:%s" % Dev.opt("port"))
	if not await _until(func() -> bool: return j.state == JoinScreen.State.WAITING, 12.0, "could not reach the host"): return
	await _until(func() -> bool: return get_tree().current_scene is MainMenu and (get_tree().current_scene as MainMenu) != menu, 12.0, "nothing happened when the host hung up")
	menu = get_tree().current_scene as MainMenu
	await _wait(0.4)
	_check(menu != null and menu.stack.top() is AskScreen and not Net.online, "being hung up on was not explained: %s" % (menu.stack.top() if menu else null))
