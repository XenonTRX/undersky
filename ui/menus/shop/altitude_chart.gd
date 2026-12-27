class_name AltitudeChart
extends Control
## Which shard? Islands at their real heights against the shard's free band, so the answer can be read off: green is
## where you float for nothing, the paler zone is where the reactor keeps up, beyond that you are on a clock.

const LO := -640.0
const HI := 660.0
const PLACES := {&"tumbledown": 0.13, &"cinder": 0.30, &"halcyon": 0.47, &"palisade": 0.60, &"mirrorlake": 0.74, &"vantage": 0.89}
var _at := 60.0
var _band := 60.0
var _reach := 480.0
var _to := [60.0, 60.0, 480.0]
var _energy := 100.0
var _regen := 15.0
var _base := 15.0


func show_build(b: Dictionary) -> void:
	var s := Db.ship_stats(b)
	_energy = s.energy; _regen = s.regen; _base = float(Db.SHIPS[StringName(b.id)].regen)
	_to = [s.float_altitude, s.float_band, minf(ShipFlight.hover_range(s.float_band, _regen, _base), 3000.0)]
	if not visible: _at = _to[0]; _band = _to[1]; _reach = _to[2]
	set_process(true)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-10.0 * delta)
	_at = lerpf(_at, _to[0], k); _band = lerpf(_band, _to[1], k); _reach = lerpf(_reach, _to[2], k)
	queue_redraw()
	if absf(_at - _to[0]) + absf(_band - _to[1]) + absf(_reach - _to[2]) < 0.5: set_process(false)


func _y(alt: float) -> float: return remap(clampf(alt, LO, HI), HI, LO, 74.0, size.y - 26.0)


## [word, colour, sentence] for hovering at alt.
func verdict(alt: float) -> Array:
	var off := absf(alt - float(_to[0]))
	if off <= float(_to[1]): return ["Free", UiKit.GOOD]
	if off <= float(_to[2]): return ["Holds", UiKit.GOLD]
	var drain := ShipFlight.lift_cost(ShipFlight.strain_at(off, _to[1]), _base) - _regen
	return ["%d s" % roundi(_energy / maxf(drain, 0.01)), UiKit.BAD]


func _draw() -> void:
	MenuKit.slab(self, Rect2(Vector2.ZERO, size), Color(0.03, 0.018, 0.06, 0.90), 26.0, 0.05)
	MenuKit.text(self, Vector2(52, 42), "WHERE IT FLOATS", 24, UiKit.TEXT, &"title")
	MenuKit.text(self, Vector2(size.x - 420, 40), "at your current reactor", 17, UiKit.DIM, &"body", 390, HORIZONTAL_ALIGNMENT_RIGHT)
	var x0 := 96.0; var x1 := size.x - 40.0
	var zone := func(a: float, b: float, c: Color) -> void:
		draw_rect(Rect2(x0, _y(maxf(a, b)), x1 - x0, _y(minf(a, b)) - _y(maxf(a, b))), c)
	zone.call(_at - _reach, _at + _reach, Color(UiKit.GOLD, 0.09))
	zone.call(_at - _band, _at + _band, Color(UiKit.GOOD, 0.24))
	for e: float in [_at - _band, _at + _band]: draw_line(Vector2(x0, _y(e)), Vector2(x1, _y(e)), Color(UiKit.GOOD, 0.5), 1.0)
	for e: float in [_at - _reach, _at + _reach]:
		if e > LO and e < HI: draw_dashed_line(Vector2(x0, _y(e)), Vector2(x1, _y(e)), Color(UiKit.GOLD, 0.5), 1.0, 7.0)
	for a in range(-600, 601, 200):
		draw_line(Vector2(x0 - 8, _y(a)), Vector2(x1, _y(a)), Color(1, 1, 1, 0.07), 1.0)
		MenuKit.text(self, Vector2(14, _y(a) + 6), MapMenu.metres(a), 15, UiKit.DIM, &"mono", 72, HORIZONTAL_ALIGNMENT_RIGHT)
	MenuKit.glow_line(self, Vector2(x0, _y(_at)), Vector2(x1, _y(_at)), UiKit.GOOD, 2.0)
	for id: StringName in PLACES:
		var d: Dictionary = Db.ISLANDS[id]
		var c := Vector2(lerpf(x0, x1, float(PLACES[id])), _y(d.pos.y))
		var v := verdict(d.pos.y)
		var rock := PackedVector2Array([c + Vector2(-42, 0), c + Vector2(42, 0), c + Vector2(27, 14), c + Vector2(6, 27), c + Vector2(-14, 20), c + Vector2(-32, 9)])
		draw_colored_polygon(rock, Color(0.16, 0.10, 0.22))
		for i in 5: draw_rect(Rect2(c + Vector2(-30 + i * 13, -6.0 - 4.0 * ((i * 3 + int(d.seed)) % 4)), Vector2(8, 6.0 + 4.0 * ((i * 3 + int(d.seed)) % 4))), Color(0.16, 0.10, 0.22))
		MenuKit.glow_line(self, c + Vector2(-42, 0), c + Vector2(42, 0), d.key, 2.0)
		MenuKit.text(self, c + Vector2(-80, 46), String(d.name).trim_prefix("The ").get_slice(" ", 0), 16, UiKit.TEXT, &"body", 160, HORIZONTAL_ALIGNMENT_CENTER)
		var w := MenuKit.text_width(v[0], 17, &"mono") + 26.0
		MenuKit.slab(self, Rect2(c.x - w * 0.5, c.y - 48, w, 24), Color(v[1], 0.92))
		MenuKit.text(self, c + Vector2(-w * 0.5, -30), v[0], 17, UiKit.INK, &"mono", w, HORIZONTAL_ALIGNMENT_CENTER)
