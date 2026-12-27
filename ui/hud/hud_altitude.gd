class_name HudAltitude
extends HudWidget
## The altitude tape. The lift shard sits still in the middle, because that is the height the ship wants; the ship's
## marker moves, on a tether that heats up. Cyan water is free, everything outside it is marked with bolts: it costs energy.
## The scale is squeezed towards the ends so the free band and the full +-900 m both stay readable.

const BEND := 160.0               ## m; smaller squeezes the far ends harder
const COLUMN := 46.0
const NAMES := 128.0              ## room right of the column for island names

var _scale := Scale.new()
var _alt := 0.0
var _off := 0.0
var _strain := 0.0
var _climb := 0.0
var _state := {}
var _flow := 0.0
var _loud := 0.0
var _col := UiKit.COLD
var half := 180.0
var mid := 0.0
var col_x := 0.0


func _ready() -> void:
	_scale.tape = self
	_scale.hud = hud
	_scale.show_behind_parent = true
	add_child(_scale)


func place(safe: Rect2) -> void:
	size = Vector2(300, minf(safe.size.y - 372.0, 560.0))
	position = Vector2(safe.end.x - size.x, safe.position.y + 172.0)
	_scale.size = size
	half = (size.y - 84.0) * 0.5
	mid = 70.0 + half
	col_x = size.x - NAMES - COLUMN
	_scale.queue_redraw(); queue_redraw()


## Offset from the shard's altitude -> y on the tape.
func y_of(off: float) -> float: return mid - half * squeeze(off)
static func squeeze(off: float) -> float: return clampf(asinh(off / BEND) / asinh(Tuning.FLOAT_FULL / BEND), -1.04, 1.04)


## What the shard is doing to you, in words. flow is energy per second with the lift paid for.
static func lift_state(off: float, band: float, regen: float, base_regen: float, energy: float, level: bool, stalled: bool) -> Dictionary:
	var strain := ShipFlight.strain_at(off, band)
	var flow := regen - ShipFlight.lift_cost(strain, base_regen)
	if stalled:
		return {title = "SHARD DRAGS YOU " + ("DOWN" if off > 0.0 else "UP"), detail = "out of energy, engines beaten", grade = 3, flow = flow}
	if level and strain > 0.0:
		return {title = "DRIFTING HOME", detail = "going with the shard is free", grade = 0, flow = regen}
	if strain <= 0.0:
		return {title = "FREE LIFT", detail = "hovering costs nothing here", grade = 0, flow = regen}
	if flow > 0.0:
		return {title = "TOO HIGH" if off > 0.0 else "TOO LOW", detail = "lift eats %d%% of your recharge" % roundi(100.0 * (1.0 - flow / regen)), grade = 1, flow = flow}
	return {title = "BURNING ENERGY", detail = "dry in %d s: %s" % [ceili(energy / maxf(-flow, 0.1)), "dive" if off > 0.0 else "climb"], grade = 2, flow = flow}


func tick(delta: float) -> void:
	var s := hud.ship()
	if s == null:
		return
	var pos := s.get_global_transform_interpolated().origin.y
	_climb = lerpf(_climb, s.velocity().y, 1.0 - exp(-6.0 * delta))
	_alt = pos
	_off = pos - float(s.stats.float_altitude)
	_state = lift_state(_off, s.stats.float_band, s.stats.regen, Db.SHIPS[StringName(s.build.id)].regen, s.energy, s.input.level, s.stalled)
	_strain = ShipFlight.strain_at(_off, s.stats.float_band)
	_col = [UiKit.COLD, UiKit.GOLD, UiKit.BAD, UiKit.BAD][_state.grade]
	_loud = move_toward(_loud, clampf(float(_state.grade), 0.0, 1.0), delta * 3.0)
	_scale.changed([s.stats.float_altitude, s.stats.float_band, snappedf(s.hover_range(), 1.0), hud.objective_island, size])
	if _strain > 0.0: _flow = fposmod(_flow + delta * lerpf(18.0, 60.0, _strain), 22.0)
	changed([roundi(_alt), snappedf(y_of(_off), 0.25), _state.title, _state.detail, snappedf(_loud, 0.05), snappedf(_flow, 0.5), roundi(_climb * 0.4)])


func paint() -> void:
	if _state.is_empty():
		return
	# words first: the lesson, then the instrument
	var w := size.x - 18.0
	if _loud > 0.02:
		HudInk.plate(self, Rect2(12, 0, w, 50), _col, _loud, true, 10.0)
	var dim := lerpf(0.82, 1.0, _loud)
	HudInk.text(self, Vector2(size.x - 14, 22), _state.title, int(lerpf(17.0, 19.0, _loud)), Color(_col, dim), &"title", 1)
	HudInk.text(self, Vector2(size.x - 16, 42), _state.detail, 14, Color(UiKit.TEXT, dim), &"body", 1)
	# the tether
	var y0 := mid; var y1 := y_of(_off)
	var x := col_x - 9.0
	var heat := UiKit.COLD.lerp(UiKit.GOLD, smoothstep(0.0, 0.3, _strain)).lerp(UiKit.BAD, smoothstep(0.35, 0.8, _strain))
	if absf(y1 - y0) > 4.0:
		HudInk.glow(self, [Vector2(x, y0), Vector2(x, y1)], heat, 2.0 + 2.0 * _strain)
		if _strain > 0.0: # it pulls towards the shard, harder the further you are
			var d := signf(y0 - y1)
			var y := y1 + d * (10.0 + _flow)
			while (y0 - y) * d > 12.0:
				draw_polyline([Vector2(x - 6, y - d * 5), Vector2(x, y), Vector2(x + 6, y - d * 5)], Color(UiKit.INK, 0.7), 5.0, true)
				draw_polyline([Vector2(x - 6, y - d * 5), Vector2(x, y), Vector2(x + 6, y - d * 5)], heat, 2.2, true)
				y += d * 22.0
	HudInk.icon(self, &"diamond", Vector2(x, y0), 13.0, Color(UiKit.INK, 0.9))
	HudInk.icon(self, &"diamond", Vector2(x, y0), 10.0, Color(UiKit.COLD, 0.35))
	HudInk.icon(self, &"diamond", Vector2(x, y0), 10.0, UiKit.COLD, 0.0, true)
	HudInk.icon(self, &"diamond", Vector2(x, y0), 5.0, Color.WHITE)
	# the ship
	var tip := Vector2(col_x - 1.0, y1)
	var body := PackedVector2Array([tip, tip + Vector2(-15, -16), Vector2(col_x - 108, y1 - 16), Vector2(col_x - 111, y1 + 16), tip + Vector2(-15, 16)])
	draw_colored_polygon(body, Color(UiKit.INK, 0.92))
	body.append(body[0])
	draw_polyline(body, heat, 2.0, true)
	draw_line(tip, tip + Vector2(COLUMN, 0), Color(UiKit.INK, 0.7), 6.0)
	draw_line(tip, tip + Vector2(COLUMN, 0), Color.WHITE, 2.4, true)
	HudInk.text(self, Vector2(col_x - 34, y1 + 8), str(roundi(_alt)), 22, UiKit.TEXT, &"mono", 1, 0)
	HudInk.text(self, Vector2(col_x - 31, y1 + 7), "m", 14, UiKit.DIM, &"body", -1, 0)
	if absf(_climb) > 4.0:
		HudInk.icon(self, &"up", Vector2(col_x - 99, y1), 5.0, UiKit.TEXT, 0.0 if _climb > 0.0 else PI)


## The part that only changes with the shard you bought: column, islands, limits.
class Scale extends HudWidget:
	var tape: HudAltitude

	func paint() -> void:
		var s := hud.ship()
		if s == null:
			return
		var alt := float(s.stats.float_altitude)
		var band := float(s.stats.float_band)
		var hold := minf(s.hover_range(), Tuning.FLOAT_FULL)
		var x := tape.col_x; var w := HudAltitude.COLUMN
		var y := tape.y_of
		draw_rect(Rect2(x - 2, tape.mid - tape.half - 6, w + 4, tape.half * 2 + 12), Color(UiKit.INK, 0.72))
		for d: float in [1.0, -1.0]:
			var y_band: float = y.call(band * d); var y_hold: float = y.call(hold * d); var y_end: float = y.call(Tuning.FLOAT_FULL * d)
			var warm := Color(UiKit.GOLD, 0.34); var hot := Color(UiKit.BAD, 0.62)
			draw_polygon([Vector2(x, y_band), Vector2(x + w, y_band), Vector2(x + w, y_hold), Vector2(x, y_hold)], [Color(UiKit.GOLD, 0.05), Color(UiKit.GOLD, 0.05), warm, warm])
			if hold < Tuning.FLOAT_FULL:
				draw_polygon([Vector2(x, y_hold), Vector2(x + w, y_hold), Vector2(x + w, y_end), Vector2(x, y_end)], [Color(UiKit.BAD, 0.36), Color(UiKit.BAD, 0.36), hot, hot])
				HudInk.hatch(self, Rect2(x, minf(y_hold, y_end), w, absf(y_end - y_hold)), Color(UiKit.INK, 0.5), 10.0, 3.0)
				draw_line(Vector2(x - 6, y_hold), Vector2(x + w, y_hold), UiKit.BAD, 2.0)
				var yb := (y_hold + y_end) * 0.5
				if absf(y_end - y_hold) > 24.0:
					for k: float in [-1.0, 1.0]:
						HudInk.badge(self, &"bolt", Vector2(x + w * 0.5 + k * 9.0, yb), 8.0, Color.WHITE)
			if absf(y_hold - y_band) > 30.0:
				HudInk.badge(self, &"bolt", Vector2(x + w * 0.5, (y_band + y_hold) * 0.5), 8.0, UiKit.GOLD)
		# the free water
		var top: float = y.call(band); var bottom: float = y.call(-band)
		var lit := Color(UiKit.COLD, 0.72); var soft := Color(UiKit.COLD, 0.34)
		draw_polygon([Vector2(x, top), Vector2(x + w, top), Vector2(x + w, tape.mid), Vector2(x, tape.mid)], [soft, soft, lit, lit])
		draw_polygon([Vector2(x, tape.mid), Vector2(x + w, tape.mid), Vector2(x + w, bottom), Vector2(x, bottom)], [lit, lit, soft, soft])
		for e: float in [top, bottom]:
			HudInk.glow(self, [Vector2(x - 4, e), Vector2(x + w + 4, e)], UiKit.COLD, 2.0)
		HudInk.text(self, Vector2(x + w * 0.5, tape.mid + 5), "FREE", 14, Color.WHITE, &"mono", 0, 4)
		# islands, nudged apart where they crowd
		var marks: Array = []
		for id: StringName in Db.ISLANDS:
			var def: Dictionary = Db.ISLANDS[id]
			var off := float((def.pos as Vector3).y) - alt
			if absf(off) <= Tuning.FLOAT_FULL:
				marks.append([y.call(off), y.call(off), def, id])
		marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for pass_ in 6:
			for i in marks.size() - 1:
				var gap: float = 19.0 - (marks[i + 1][1] - marks[i][1])
				if gap > 0.0:
					marks[i][1] -= gap * 0.5; marks[i + 1][1] += gap * 0.5
		for m: Array in marks:
			var aimed: bool = m[3] == hud.objective_island
			var c: Color = UiKit.GOLD if aimed else (m[2].key as Color).lerp(Color.WHITE, 0.45)
			draw_line(Vector2(x + w - 8, m[0]), Vector2(x + w + 3, m[0]), c, 2.0)
			draw_polyline([Vector2(x + w + 3, m[0]), Vector2(x + w + 12, m[1]), Vector2(x + w + 17, m[1])], c, 1.6, true)
			HudInk.text(self, Vector2(x + w + 22, m[1] + 5), String(m[2].name).trim_prefix("The "), 14, c, &"body", -1, 5)
