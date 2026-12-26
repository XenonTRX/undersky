class_name HudStyle
extends HudWidget
## Applause. The open drift chain counts up over the road; banking it slams it into gold, losing it lets it fall.
## Near misses and airtime pop up to the right and drift away.

const POP_LIFE := 1.5
const END_LIFE := 1.5
var _points := 0
var _combo := 1
var _hold := 0.0                  ## 1 while sliding, runs down while you may still link
var _shown := 0.0
var _a := 0.0
var _bump := 0.0
var _end_t := 0.0
var _end_points := 0
var _banked := false
var _pops: Array = []             ## [text, age, color, count]


func _ready() -> void:
	Events.drift_scored.connect(func(points: int, _total: int) -> void:
		_finish(points, true))
	Events.near_miss.connect(func() -> void: _pop("NEAR MISS", UiKit.COLD))
	Events.airtime.connect(func(s: float) -> void: _pop("AIR  %.1f s" % s, UiKit.HOT))


func place(safe: Rect2) -> void:
	size = Vector2(900, 330)
	position = Vector2(safe.get_center().x - 450.0, safe.position.y + 128.0)


func _finish(points: int, banked: bool) -> void:
	_end_points = points; _banked = banked; _end_t = END_LIFE
	_points = 0; _a = 0.0


func _pop(text: String, c: Color) -> void:
	for p: Array in _pops:
		if p[0] == text and p[1] < 1.0:
			p[1] = 0.0; p[3] += 1
			return
	_pops.append([text, 0.0, c, 1])
	if _pops.size() > 4: _pops.pop_front()


func tick(delta: float) -> void:
	var c := hud.car()
	if c == null or c.stunts == null:
		return
	var live := c.stunts.live()
	if c.stunts.combo > _combo: _bump = 1.0
	_combo = c.stunts.combo
	if live <= 0 and _points > CarStunts.MIN_BANK * 3 and _end_t < END_LIFE - 0.1: # gone without being banked: we hit something
		_finish(_points, false)
	_points = live
	_hold = 1.0 if c.drifting else clampf(c.stunts._grace / CarStunts.GRACE, 0.0, 1.0)
	_shown = lerpf(_shown, _points, 1.0 - exp(-16.0 * delta)) if _points > 0 else 0.0
	_a = move_toward(_a, 1.0 if _points >= CarStunts.MIN_BANK else 0.0, delta * 6.0)
	_bump = maxf(_bump - delta * 4.0, 0.0)
	_end_t = maxf(_end_t - delta, 0.0)
	for p: Array in _pops: p[1] += delta
	_pops = _pops.filter(func(p: Array) -> bool: return p[1] < POP_LIFE)
	if _a > 0.0 or _end_t > 0.0 or not _pops.is_empty() or _sig != 0:
		changed([roundi(_shown), _combo, snappedf(_hold, 0.02), snappedf(_a, 0.05), snappedf(_bump, 0.05), snappedf(_end_t, 0.01), _pops.map(func(p: Array) -> Array: return [p[0], snappedf(p[1], 0.01), p[3]])])


func paint() -> void:
	var mid := size.x * 0.5
	if _a > 0.0:
		var big := int(clampf(38.0 + sqrt(_shown) * 0.28, 38.0, 64.0))
		var c := UiKit.TEXT.lerp(UiKit.HOT, clampf(_shown / 6000.0, 0.0, 1.0))
		var w := HudInk.text(self, Vector2(mid, 58), UiKit.money(roundi(_shown)).trim_suffix(" cr"), big, Color(c, _a), &"title", 0, 9)
		if _combo > 1:
			var s := 30 + int(_bump * 14.0)
			HudInk.text(self, Vector2(mid + w * 0.5 + 18, 58), "×%d" % _combo, s, Color(UiKit.GOLD, _a), &"title", -1, 8)
		HudInk.text(self, Vector2(mid - w * 0.5 - 18, 56), "DRIFT", 18, Color(UiKit.HOT.lerp(Color.WHITE, 0.3), _a), &"title", 1, 6)
		HudInk.bar(self, Rect2(mid - 90, 70, 180, 6), _hold, Color(UiKit.HOT if _hold >= 1.0 else UiKit.GOLD, _a))
	if _end_t > 0.0:
		var k := 1.0 - _end_t / END_LIFE
		var fade := 1.0 - smoothstep(0.6, 1.0, k)
		var words := UiKit.money(_end_points).trim_suffix(" cr")
		if _banked:
			var slam := lerpf(1.7, 1.0, smoothstep(0.0, 0.12, k))
			var y := 58.0 - smoothstep(0.5, 1.0, k) * 34.0
			HudInk.text(self, Vector2(mid, y), words, int(50 * slam), Color(UiKit.GOLD, fade), &"title", 0, 9)
			var spread := smoothstep(0.05, 0.4, k) * 170.0
			draw_line(Vector2(mid - 30 - spread, y + 14), Vector2(mid + 30 + spread, y + 14), Color(UiKit.GOLD, fade * 0.8), 3.0, true)
			HudInk.text(self, Vector2(mid, y + 38), _praise(_end_points), 20, Color(UiKit.TEXT, fade), &"title", 0, 6)
		else:
			HudInk.text(self, Vector2(mid, 58 + k * k * 90.0), words, 40, Color(UiKit.BAD, fade * 0.9), &"title", 0, 7)
			HudInk.text(self, Vector2(mid, 84 + k * k * 90.0), "CHAIN LOST", 16, Color(UiKit.TEXT, fade * 0.9), &"mono", 0)
	for i in _pops.size():
		var p: Array = _pops[i]
		var k: float = p[1] / POP_LIFE
		var x := mid + 245.0 + (1.0 - smoothstep(0.0, 0.10, k)) * 60.0
		var y := 250.0 - k * 46.0 - (_pops.size() - 1 - i) * 34.0
		var c := Color(p[2], 1.0 - smoothstep(0.65, 1.0, k))
		var words: String = p[0] + ("  ×%d" % p[3] if p[3] > 1 else "")
		HudInk.text(self, Vector2(x, y), words, 26, c.lerp(Color(1, 1, 1, c.a), 0.25), &"title", -1, 7)
		HudInk.text(self, Vector2(x + 2, y + 21), "+ nitrous", 15, Color(UiKit.GOLD, c.a), &"body", -1, 5)


static func _praise(points: int) -> String:
	for step: Array in [[12000, "THE ISLAND FELT THAT"], [7000, "PURE SMOKE"], [3500, "SIDEWAYS IS A WAY"], [1200, "TIDY"]]:
		if points >= step[0]: return step[1]
	return "BANKED"
