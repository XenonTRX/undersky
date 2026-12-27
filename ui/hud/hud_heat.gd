class_name HudHeat
extends HudWidget
## The law's opinion of you, top centre: stars, what they are doing about it, and how close you are to getting away
## or getting caught. Nothing at all while they have not noticed.

const GAP := 34.0
var fake_bust := -1.0             ## bots
var _a := 0.0
var _level := 0
var _progress := 0.0
var _state := 0
var _evade := 0.0
var _bust := 0.0
var _pop := 0.0
var _beat := 0.0


func place(safe: Rect2) -> void:
	size = Vector2(420, 92)
	position = Vector2(safe.get_center().x - 210.0, safe.position.y - 6.0)


func tick(delta: float) -> void:
	if Heat.level > _level: _pop = 1.0
	_level = Heat.level
	_state = Heat.state
	_progress = Heat.progress
	_evade = lerpf(_evade, Heat.evade, 1.0 - exp(-8.0 * delta))
	var b: Variant = Heat.get(&"bust")
	_bust = fake_bust if fake_bust >= 0.0 else (float(b) if b != null else 0.0)
	_pop = maxf(_pop - delta * 1.6, 0.0)
	_a = move_toward(_a, 1.0 if _level > 0 or _progress > 0.02 or _state != Heat.State.CLEAR else 0.0, delta * 3.0)
	visible = _a > 0.0
	modulate.a = _a
	_beat = fposmod(_beat + delta * 1.1, 1.0) if _state == Heat.State.PURSUIT else 0.0
	changed([_level, snappedf(_progress, 0.01), _state, snappedf(_evade, 0.005), snappedf(_bust, 0.01), snappedf(_pop, 0.05), snappedf(_beat, 0.04)])


func paint() -> void:
	var mid := size.x * 0.5
	draw_colored_polygon(HudInk.slant(Rect2(mid - 104, 4, 200, 38)), HudInk.SHADE)
	for i in 5:
		var at := Vector2(mid - GAP * 2.0 + GAP * i, 24)
		var on := i < _level
		var grow := 1.0 + (0.55 * _pop if on and i == _level - 1 else 0.0)
		HudInk.icon(self, &"star", at, 13.0, Color(UiKit.TEXT, 0.30), 0.0, true)
		if on:
			HudInk.icon(self, &"star", at, 14.0 * grow, UiKit.GOLD if _state != Heat.State.COOLDOWN else UiKit.GOLD.darkened(0.25))
		elif i == _level and _progress > 0.02: # the next star fills from below
			draw_rect(Rect2(at.x - 11, 40, 22.0 * _progress, 3), UiKit.GOLD)
	if _state == Heat.State.CLEAR:
		return
	# red one side, blue the other: they trade places slowly while the chase is on
	var swing := 0.5 + 0.5 * sin(_beat * TAU)
	if _state == Heat.State.PURSUIT:
		for side: float in [-1.0, 1.0]:
			var k := swing if side < 0.0 else 1.0 - swing
			var lamp := Color(UiKit.BAD if side < 0.0 else UiKit.LAW, 0.35 + 0.6 * k)
			var x := mid + side * 118.0
			draw_colored_polygon(HudInk.slant(Rect2(minf(x, x + side * 44.0), 12, 44, 20)), Color(UiKit.INK, 0.7))
			draw_colored_polygon(HudInk.slant(Rect2(minf(x, x + side * 44.0) + 2, 14, 40, 16)), lamp)
	if _bust > 0.03:
		var hot := UiKit.BAD.lerp(Color.WHITE, 0.25 * swing)
		HudInk.bar(self, Rect2(mid - 150, 50, 300, 13), _bust, hot, 0.0, 6)
		_say("BOXED IN: BREAK OUT", 84, HudInk.ALARM.lerp(Color.WHITE, 0.35 * swing))
	elif _state == Heat.State.COOLDOWN:
		HudInk.bar(self, Rect2(mid - 110, 50, 220, 9), _evade, UiKit.GOOD)
		_say("STAY OUT OF SIGHT", 80, UiKit.GOOD)
	else:
		_say("PURSUIT", 64, HudInk.ALARM)


## Words over city lights need glass behind them.
func _say(words: String, y: float, c: Color) -> void:
	var w := HudInk.width(words, 16, &"title") + 34.0
	draw_colored_polygon(HudInk.slant(Rect2(size.x * 0.5 - w * 0.5 - 3.0, y - 17.0, w, 23.0)), HudInk.SHADE)
	HudInk.text(self, Vector2(size.x * 0.5, y), words, 16, c, &"title", 0, 0)
