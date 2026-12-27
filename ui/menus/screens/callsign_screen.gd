class_name CallsignScreen
extends MenuScreen
## One text field.

const MAX := 16
var _field: LineEdit


func _init() -> void:
	super()
	title = "Callsign"; kicker = "What should the crew shout"


func build() -> void:
	_field = LineEdit.new()
	_field.text = String(Profile.data.callsign)
	_field.max_length = MAX
	_field.placeholder_text = "Rookie"
	_field.select_all_on_focus = true
	put(_field, Rect2(PAD + 20, 190, 460, 60))
	_field.text_submitted.connect(func(_t: String) -> void: _save())
	var ok := SlabButton.make("Use it", SlabButton.Look.ACTION)
	put(ok, Rect2(PAD + 6, 272, 230, 58))
	ok.pressed.connect(_save)
	first = _field


func enter(instant: bool = false) -> void:
	super.enter(instant)
	_field.edit()


static func apply(raw: String) -> String:
	var s := raw.strip_edges().left(MAX)
	if s == "": s = "Rookie"
	Profile.data.callsign = s
	Profile.save()
	Settings.set_v(&"callsign", s)
	if not Net.online: Net.leave()        # refreshes the solo crew list
	return s


func _save() -> void:
	apply(_field.text)
	Sfx.play(&"ui_accept", -4.0)
	close()


func hints() -> Array: return [["Enter", "Save", _save], ["Esc", "Cancel", go_back]]
