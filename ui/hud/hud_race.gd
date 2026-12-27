class_name HudRace
extends HudWidget
## Race left column: place, lap, clock, how much track is left. Right column: who is where and by how much.
## Races.state may grow fields; everything beyond the contract is optional: total, best, progress, wrong_way,
## standings: [{name, gap: s behind the leader, me: bool, out: bool}], points, score, target.

var _s := {}
var _a := 0.0
var _place := 0
var _moved := 0.0
var _up := true
var _wrong := 0.0
var _wrong_for := 0.0


func place(safe: Rect2) -> void:
	size = Vector2(safe.size.x, 330)
	position = safe.position


func tick(delta: float) -> void:
	_a = move_toward(_a, 1.0 if hud.racing else 0.0, delta * 4.0)
	visible = _a > 0.0
	modulate.a = _a
	if hud.racing: _s = Races.state
	if not visible:
		_place = 0
		return
	var now := int(_s.get("position", 0))
	if _place != 0 and now != _place:
		_moved = 1.6; _up = now < _place
	_place = now
	_moved = maxf(_moved - delta, 0.0)
	_wrong_for = _wrong_for + delta if _going_wrong() else 0.0
	_wrong = move_toward(_wrong, 1.0 if _wrong_for > 0.8 else 0.0, delta * 5.0)
	changed([_place, _s.get("racers"), _s.get("lap"), _s.get("checkpoint"), snappedf(float(_s.get("time", 0.0)), 0.05), _s.get("drift_score"), snappedf(_moved, 0.05), snappedf(_wrong, 0.1), _s.get("standings"), size])


## The race may say so itself; otherwise: moving briskly away from the next gate.
func _going_wrong() -> bool:
	if _s.has("wrong_way"): return bool(_s.wrong_way)
	var c := hud.car()
	var next: Variant = _s.get("next_pos")
	if c == null or not next is Vector3 or c.speed() < 9.0 or String(_s.get("phase", "")) != "running": return false
	var to: Vector3 = next - c.global_position
	return to.length() > 60.0 and c.velocity().normalized().dot(to.normalized()) < -0.65 and (-c.global_basis.z).dot(to.normalized()) < -0.5


func paint() -> void:
	var c := UiKit.GOLD if _place == 1 else UiKit.HOT
	var racers := int(_s.get("racers", 0))
	var drift := int(_s.get("drift_score", 0) if _s.get("drift_score") != null else 0)
	HudInk.plate(self, Rect2(0, 0, 318, 132), c, 0.92)
	if racers > 1:
		var w := HudInk.text(self, Vector2(28, 76), str(_place), 74 + int(_moved * 5.0), c.lerp(Color.WHITE, 0.25), &"title", -1, 0)
		HudInk.text(self, Vector2(38 + w, 44), HudInk.ordinal(_place), 24, c, &"title", -1, 0)
		HudInk.text(self, Vector2(38 + w, 76), "of %d" % racers, 20, UiKit.TEXT, &"body", -1, 0)
		if _moved > 0.0:
			HudInk.icon(self, &"up", Vector2(302, 24), 9.0, Color(UiKit.GOOD if _up else UiKit.BAD, minf(_moved, 1.0)), 0.0 if _up else PI)
	else:
		HudInk.text(self, Vector2(28, 70), HudInk.lap_time(float(_s.get("time", 0.0))), 46, UiKit.TEXT, &"title", -1, 0)
	var laps := int(_s.get("laps", 1))
	if laps > 1:
		HudInk.text(self, Vector2(292, 44), "LAP", 15, UiKit.DIM, &"mono", 1, 0)
		HudInk.text(self, Vector2(292, 72), "%d/%d" % [int(_s.get("lap", 1)), laps], 26, UiKit.TEXT, &"title", 1, 0)
	if racers > 1:
		HudInk.icon(self, &"clock", Vector2(31, 100), 7.0, UiKit.TEXT, 0.0, true)
		HudInk.text(self, Vector2(46, 107), HudInk.lap_time(float(_s.get("time", 0.0))), 20, UiKit.TEXT, &"mono", -1, 0)
	if drift > 0:
		HudInk.text(self, Vector2(288, 107), UiKit.money(drift).trim_suffix(" cr"), 22, UiKit.HOT, &"title", 1, 0)
	var gates := maxi(int(_s.get("checkpoints", 0)), 0)
	if gates > 0:
		var done := clampi(int(_s.get("checkpoint", 0)), 0, gates)
		HudInk.bar(self, Rect2(14, 116, 282, 7), float(_s.get("progress", float(done) / gates)), c, 0.0, gates if gates <= 24 else 0)
	_standings()
	if _wrong > 0.0:
		var mid := size.x * 0.5
		draw_colored_polygon(HudInk.slant(Rect2(mid - 176, 232, 340, 58)), Color(UiKit.INK.lerp(UiKit.BAD, 0.35), 0.85 * _wrong))
		HudInk.icon(self, &"warn", Vector2(mid - 134, 261), 14.0, Color(UiKit.BAD, _wrong))
		HudInk.text(self, Vector2(mid + 14, 273), "WRONG WAY", 34, Color(1, 1, 1, _wrong), &"title", 0, 0)


func _standings() -> void:
	var list: Variant = _s.get("standings")
	if not list is Array or (list as Array).is_empty():
		return
	var rows := mini((list as Array).size(), 6)
	var right := size.x
	HudInk.plate(self, Rect2(right - 292, 0, 280, 14 + rows * 28), UiKit.COLD, 0.85, true)
	for i in rows:
		var r: Dictionary = list[i]
		var y := 26.0 + 28.0 * i
		var me := bool(r.get("me", false))
		var c := UiKit.GOLD if me else UiKit.TEXT
		if me:
			draw_colored_polygon(HudInk.slant(Rect2(right - 276, y - 19, 254, 26)), Color(UiKit.GOLD, 0.2))
			HudInk.icon(self, &"up", Vector2(right - 272, y - 6), 5.0, UiKit.GOLD, PI * 0.5)
		HudInk.text(self, Vector2(right - 258, y), str(i + 1), 18, c, &"title", -1, 0)
		HudInk.text(self, Vector2(right - 232, y), HudInk.fit(String(r.get("name", "?")), 17, 126), 17, c, &"body", -1, 0)
		var gap: Variant = r.get("gap")
		var words := "OUT" if r.get("out", false) else ("LEAD" if i == 0 else ("+%.1f" % float(gap) if gap != null else ""))
		HudInk.text(self, Vector2(right - 28, y), words, 16, UiKit.DIM.lerp(c, 0.6), &"mono", 1, 0)
