class_name HudNotices
extends HudWidget
## News, top centre: one line each, at most three at once, the rest wait their turn. Repeats are counted, not repeated.
## A card in the middle of the screen has the floor: news steps aside and keeps for afterwards.

const LIFE := 3.4
const MAX := 3
const ROW := 38.0
const LOOKS := {
	&"info": [&"square", UiKit.COLD, &""], &"good": [&"tick", UiKit.GOOD, &"notify_good"], &"bad": [&"warn", UiKit.BAD, &"notify_bad"],
	&"money": [&"coin", UiKit.GOLD, &"cash"], &"kill": [&"cross", UiKit.HOT, &""],
}
var _live: Array = []             ## {text, kind, t, n, y}
var _queue: Array = []


func _ready() -> void:
	Events.notify.connect(push)


func place(safe: Rect2) -> void:
	size = Vector2(640, ROW * MAX)
	position = Vector2(safe.get_center().x - 320.0, safe.position.y + 92.0)


func push(text: String, kind: StringName) -> void:
	if not LOOKS.has(kind): kind = &"info"
	for n: Dictionary in _live + _queue:
		if n.text == text:
			n.n += 1; n.t = minf(n.t, 0.25)
			return
	_queue.append({text = text, kind = kind, t = 0.0, n = 1, y = -1.0})
	if _queue.size() > 8: _queue.pop_front()


func tick(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 0.0 if hud.cards.busy() else 1.0, delta * 6.0)
	visible = modulate.a > 0.0
	if hud.cards.busy():
		return
	while _live.size() < MAX and not _queue.is_empty():
		var n: Dictionary = _queue.pop_front()
		n.y = float(_live.size())
		_live.append(n)
		var s: StringName = LOOKS[n.kind][2]
		if s != &"": Sfx.play(s, -6.0)
	for i in _live.size():
		_live[i].t += delta * (1.8 if _queue.size() > 1 else 1.0)
		_live[i].y = lerpf(_live[i].y, float(i), 1.0 - exp(-12.0 * delta))
	_live = _live.filter(func(n: Dictionary) -> bool: return n.t < LIFE)
	if not _live.is_empty() or _sig != 0:
		var sig: Array = []
		for n: Dictionary in _live:
			var moving: bool = n.t < 0.3 or n.t > LIFE - 0.4
			sig.append([n.text, n.n, snappedf(n.y, 0.01), snappedf(n.t, 0.01) if moving else 1.0])
		changed(sig)


func paint() -> void:
	for n: Dictionary in _live:
		var k := smoothstep(0.0, 0.22, n.t) * (1.0 - smoothstep(LIFE - 0.4, LIFE, n.t))
		if k <= 0.01:
			continue
		var look: Array = LOOKS[n.kind]
		var c := Color(look[1], k)
		var words: String = HudInk.fit(n.text, 18, 540.0) + ("  ×%d" % n.n if n.n > 1 else "")
		var w := HudInk.width(words, 18) + 62.0
		var x := (size.x - w) * 0.5 + (1.0 - smoothstep(0.0, 0.22, n.t)) * -30.0
		var y: float = n.y * ROW
		HudInk.plate(self, Rect2(x, y, w, 31), look[1], k, false, 8.0)
		HudInk.icon(self, look[0], Vector2(x + 25, y + 15), 8.0, c)
		HudInk.text(self, Vector2(x + 42, y + 22), words, 18, Color(UiKit.TEXT, k), &"body", -1, 0)
