class_name HudSpeed
extends HudWidget
## Speed in three gears you can tell apart without reading: engines to 80, burner to 145, cruise to 300.
## Each third of the bar is one of them, so where the light stops is the answer.

const SEG := 74.0
const GAP := 7.0
const EDGES := [0.0, Tuning.SHIP_SPEED, Tuning.BOOST_SPEED, Tuning.CRUISE_SPEED]
var _v := 0.0
var _thr := 0.0
var _word := ""
var _col := UiKit.COLD


func place(safe: Rect2) -> void:
	size = Vector2(250, 92)
	position = Vector2(safe.get_center().x + 262, safe.end.y - size.y)


## 0..3: whole part is the segment, the rest how far through it.
static func gear(v: float) -> float:
	for i in 3:
		if v < EDGES[i + 1] - 0.4:
			return i + clampf((v - EDGES[i]) / (EDGES[i + 1] - EDGES[i]), 0.0, 1.0)
	return 3.0


func tick(delta: float) -> void:
	var s := hud.ship()
	if s == null:
		return
	_v = lerpf(_v, s.speed(), 1.0 - exp(-14.0 * delta))
	_thr = s.input.throttle
	_word = "THRUST"; _col = UiKit.COLD
	if s.is_disabled(): _word = "NO ENGINES"; _col = UiKit.BAD
	elif s.cruise == Ship.Cruise.ON: _word = "CRUISE"; _col = UiKit.GOLD
	elif s.cruise == Ship.Cruise.CHARGING: _word = "SPOOLING"; _col = UiKit.GOLD
	elif s.cruise_locked(): _word = "JAMMED"; _col = UiKit.BAD
	elif s.coasting: _word = "COASTING"; _col = UiKit.TEXT
	elif s.boosting: _word = "BURNER"; _col = UiKit.HOT
	elif s.state == Ship.State.LANDING: _word = "LANDING"; _col = UiKit.GOOD
	elif _thr < 0.02 and _v < 3.0: _word = "HOVER"
	changed([roundi(_v), snappedf(gear(_v), 0.02), roundi(_thr * 50.0), _word])


func paint() -> void:
	HudInk.plate(self, Rect2(-4, -4, 248, 96), _col, 0.85)
	HudInk.text(self, Vector2(114, 43), str(roundi(_v)), 46, UiKit.TEXT, &"title", 1, 0)
	HudInk.text(self, Vector2(122, 43), "m/s", 15, UiKit.DIM, &"body", -1, 0)
	HudInk.text(self, Vector2(236, 20), _word, 15, _col, &"mono", 1, 0)
	var g := gear(_v)
	var cols := [UiKit.COLD, UiKit.HOT, UiKit.GOLD]
	for i in 3:
		var x := 9.0 + (SEG + GAP) * i
		var on := g > i + 0.01
		HudInk.bar(self, Rect2(x, 54, SEG - 3.0, 13), clampf(g - i, 0.0, 1.0), cols[i])
		HudInk.text(self, Vector2(x + SEG - 6, 86), str(int(EDGES[i + 1])), 15, (cols[i] as Color).lerp(Color.WHITE, 0.3) if on else UiKit.DIM, &"mono", 1, 0)
	var tx := 9.0 + (SEG - 3.0) * _thr # where the throttle is set
	draw_colored_polygon([Vector2(tx + 2, 55), Vector2(tx + 9, 45), Vector2(tx - 3, 45)], UiKit.TEXT)
