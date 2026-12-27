class_name HudVitals
extends HudWidget
## Shield, hull and energy, bottom centre. Losses leave a white ghost behind so a hit is felt in the corner of the eye.
## Energy also shows what the shard is costing, in the same amber and with the same bolt as the altitude tape.

const W := 470.0
var _g := PackedFloat32Array([1, 1, 1])
var _v := PackedFloat32Array([1, 1, 1])
var _wait := PackedFloat32Array([0, 0, 0])
var _n: Array = [0, 0, 0]
var _note := ""
var _note_col := UiKit.DIM
var _beat := 0.0


func place(safe: Rect2) -> void:
	size = Vector2(W, 92)
	position = Vector2(safe.get_center().x - W * 0.5, safe.end.y - size.y)


func tick(delta: float) -> void:
	var s := hud.ship()
	if s == null:
		return
	var now := [s.shield_ratio(), s.hull_ratio(), s.energy_ratio()]
	for i in 3:
		if now[i] < _v[i] - 0.004: _wait[i] = 0.35
		_v[i] = now[i]
		_wait[i] -= delta
		_g[i] = maxf(now[i], _g[i] if _wait[i] > 0.0 else move_toward(_g[i], now[i], delta * 0.9))
	_n = [roundi(s.shield), ceili(s.hull), roundi(s.energy)]
	var st := HudAltitude.lift_state(s.altitude_offset(), s.stats.float_band, s.stats.regen, Db.SHIPS[StringName(s.build.id)].regen, s.energy, s.input.level, s.stalled)
	_note = ""
	if s.stalled:
		_note = "DRY: GUNS OFFLINE"; _note_col = UiKit.BAD
	elif s.boosting:
		_note = "BURNER"; _note_col = UiKit.HOT
	elif st.grade > 0:
		_note = "LIFT %d/s" % -roundi(float(s.stats.regen) - float(st.flow)); _note_col = UiKit.GOLD if st.grade == 1 else UiKit.BAD
	var low := s.hull_ratio() < 0.3
	_beat = fposmod(_beat + delta * 0.7, 1.0) if low else 0.0
	changed([_n, snappedf(_g[0], 0.004), snappedf(_g[1], 0.004), snappedf(_g[2], 0.004), _note, snappedf(_beat, 0.04)])


func paint() -> void:
	var low := _v[1] < 0.3
	var cols := [UiKit.COLD, UiKit.GOOD.lerp(UiKit.GOLD, smoothstep(0.8, 0.45, _v[1])).lerp(UiKit.BAD, smoothstep(0.45, 0.25, _v[1])), UiKit.GOLD]
	if _v[2] < 0.15: cols[2] = UiKit.BAD
	var icons := [&"shield", &"ship", &"bolt"]
	HudInk.plate(self, Rect2(-6, -4, W + 8, 96), UiKit.BAD if low else UiKit.COLD, 0.85)
	for i in 3:
		var y := 8.0 + 27.0 * i
		var c: Color = cols[i]
		var k := 1.0 - 0.3 * (0.5 - 0.5 * cos(_beat * TAU)) if i == 1 and low else 1.0
		HudInk.icon(self, icons[i], Vector2(26 - i * 2.4, y + 7), 9.0, c)
		HudInk.bar(self, Rect2(46 - i * 2.4, y, 340, 13), _v[i], Color(c, k), _g[i], [4, 4, 5][i])
		HudInk.text(self, Vector2(W - 12 - i * 2.4, y + 14), str(_n[i]), 19, UiKit.TEXT if _v[i] > 0.3 else c, &"mono", 1, 0)
	if _v[0] <= 0.001:
		HudInk.text(self, Vector2(216, 20), "SHIELD DOWN", 14, UiKit.TEXT, &"mono", 0, 4)
	if low:
		HudInk.text(self, Vector2(376, 48), "HULL CRITICAL", 14, HudInk.ALARM.lerp(Color.WHITE, 0.3), &"mono", 1, 5)
	if _note != "":
		HudInk.text(self, Vector2(376, 75), _note, 15, _note_col.lerp(Color.WHITE, 0.25), &"mono", 1, 6)
