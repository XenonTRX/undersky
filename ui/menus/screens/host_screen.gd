class_name HostScreen
extends MenuScreen
## Lobby on the host's side. The line is open from the moment this screen is; leaving it hangs up.

var _launch: SlabButton
var _failed := false


func _init() -> void:
	super()
	title = "Host a crew"; kicker = "The line is open"


func build() -> void:
	var err := Net.host(AddressCard.port())
	if err != OK:
		_failed = true
		_explain.call_deferred(err)
		return
	put(UiKit.label("YOUR ADDRESS", 16, UiKit.COLD, &"mono"), Rect2(PAD + 24, 150, 400, 26))
	put(AddressCard.new(), Rect2(PAD + 10, 184, 640, 330))
	put(UiKit.label("CREW", 16, UiKit.COLD, &"mono"), Rect2(850, 150, 400, 26))
	put(CrewList.new(), Rect2(836, 184, 560, 240))
	_launch = SlabButton.make("Launch", SlabButton.Look.ACTION)
	put(_launch, Rect2(836, 448, 330, 64))
	_launch.pressed.connect(_go)
	var l := UiKit.label("Launch whenever you like. Anyone can still join once you are in the air.", 18, UiKit.TEXT.lerp(UiKit.DIM, 0.45))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(l, Rect2(850, 528, 520, 60))
	first = _launch


func _go() -> void:
	LoadingScreen.ensure(get_tree())
	Game.start_world()


func _explain(err: Error) -> void:
	close()
	stack.push(AskScreen.make("No line out", "UDP port %d is already in use on this machine (%s). Is another copy of the game hosting?" % [AddressCard.port(), error_string(err).to_lower()], [["Back", Callable()]]))


func back() -> bool:
	if not _failed: Net.leave()
	return false


func hints() -> Array: return [["Enter", "Launch", _go], ["Esc", "Hang up", go_back]]
