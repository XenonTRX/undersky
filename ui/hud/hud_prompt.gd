class_name HudPrompt
extends HudWidget
## What F does right now. Understands the "[F] Roll out    [W] Launch" strings the controller sends, draws real key
## caps, and closes a ring round the key while it is held.

var _text := ""
var _ratio := 0.0
var _a := 0.0
var _bits: Array = []             ## [[key, words, hold], ...]
var _done := 0.0
var _want := false
var _hint := ""                   ## a key worth knowing, when F has nothing to say
var _hint_t := 0.0


func _ready() -> void:
	Events.interact_prompt.connect(func(text: String, ratio: float) -> void:
		if text == "" and _ratio > 0.9: _done = 0.35
		if text != "" and text != _text:
			_bits = parse(text)
			_text = text
		_ratio = ratio
		_want = text != "")


func place(safe: Rect2) -> void:
	size = Vector2(900, 60)
	position = Vector2(safe.get_center().x - 450.0, safe.end.y - 160.0)


func coach(text: String, secs := 9.0) -> void:
	_hint = text; _hint_t = secs


static func parse(text: String) -> Array:
	var out: Array = []
	for part in text.split("[", false):
		var cut := part.find("]")
		if cut < 0:
			out.append(["", part.strip_edges(), false])
			continue
		var k := part.left(cut).strip_edges()
		var hold := k.begins_with("Hold ")
		out.append([k.trim_prefix("Hold "), part.substr(cut + 1).strip_edges(), hold])
	return out


func tick(delta: float) -> void:
	var hinting := not _want and _hint_t > 0.0 and not hud.cards.busy()
	if hinting:
		_hint_t -= delta
		if _text != _hint: _text = _hint; _bits = parse(_hint); _ratio = 0.0
	_a = move_toward(_a, 1.0 if _want or hinting else 0.0, delta * 7.0)
	_done = maxf(_done - delta, 0.0)
	visible = _a > 0.0
	modulate.a = _a
	changed([_text, snappedf(_ratio, 0.01), snappedf(_done, 0.03)])


func paint() -> void:
	var w := 0.0
	for b: Array in _bits: w += _width(b) + 34.0
	w -= 34.0
	var x := (size.x - w) * 0.5
	HudInk.plate(self, Rect2(x - 26, 4, w + 48, 46), UiKit.COLD, 0.9, false, 10.0)
	for i in _bits.size():
		var b: Array = _bits[i]
		var c := UiKit.TEXT
		if b[0] != "":
			if b[2]:
				var at := Vector2(x + 19, 27)
				HudInk.arc(self, at, 19.0, 0.0, TAU, Color(UiKit.INK, 0.9), 7.0)
				HudInk.arc(self, at, 19.0, 0.0, TAU, Color(UiKit.TEXT, 0.25), 3.0)
				var k := 1.0 if _done > 0.0 else _ratio
				if k > 0.0: HudInk.ring_glow(self, at, 19.0, -PI * 0.5, -PI * 0.5 + TAU * k, UiKit.GOOD if _done > 0.0 else UiKit.GOLD, 4.0)
				HudInk.text(self, at + Vector2(0, 7), b[0], 19, UiKit.TEXT, &"mono", 0, 0)
				x += 50.0
			else:
				x += HudInk.key(self, Vector2(x, 34), b[0], 18, UiKit.COLD if i == 0 else UiKit.TEXT) + 11.0
		x += HudInk.text(self, Vector2(x, 34), b[1], 20, c, &"body", -1, 0)
		if b[2]:
			x += 10.0 + HudInk.text(self, Vector2(x + 10, 34), "hold", 15, UiKit.DIM, &"body", -1, 0)
		x += 34.0


func _width(b: Array) -> float:
	var w := HudInk.width(b[1], 20)
	if b[0] == "": return w
	if b[2]: return w + 60.0 + HudInk.width("hold", 15)
	return w + maxf(HudInk.width(b[0], 18, &"mono") + 16.0, 30.0) + 11.0
