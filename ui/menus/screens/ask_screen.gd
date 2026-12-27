class_name AskScreen
extends MenuScreen
## A question with a few answers. Escape is always the harmless one.

var _text := ""
var _answers: Array = []


## answers: [[label, callable], ...]; the last one is the safe choice and gets the focus.
static func make(p_title: String, p_text: String, answers: Array) -> AskScreen:
	var s := AskScreen.new()
	s._text = p_text; s._answers = answers
	s.name = "Ask"; s.set_meta(&"q", p_title)
	return s


func build() -> void:
	var card := Control.new()
	card.draw.connect(func() -> void:
		MenuKit.slab(card, Rect2(Vector2.ZERO, card.size), MenuKit.SLAB_DEEP, 26.0)
		MenuKit.glow_line(card, Vector2(card.size.y * MenuKit.LEAN, 0), Vector2(0, card.size.y), UiKit.HOT, 3.0))
	body.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -400; card.offset_right = 400; card.offset_top = -150; card.offset_bottom = 150
	var t := UiKit.label(String(get_meta(&"q")).to_upper(), 34, UiKit.TEXT, &"title")
	card.add_child(t); t.position = Vector2(84, 26)
	var l := UiKit.label(_text, 21, UiKit.TEXT.lerp(UiKit.DIM, 0.35))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(l); l.position = Vector2(74, 90); l.size = Vector2(660, 100)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	card.add_child(row); row.position = Vector2(48, 212); row.size = Vector2(670, 58)
	for i in _answers.size():
		var b := SlabButton.make(_answers[i][0], SlabButton.Look.ACTION)
		b.accent = UiKit.COLD if i == _answers.size() - 1 else UiKit.HOT
		b.pressed.connect(func() -> void:
			close()
			if (_answers[i][1] as Callable).is_valid(): (_answers[i][1] as Callable).call())
		row.add_child(b)
		first = b
