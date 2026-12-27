class_name HudObjective
extends HudWidget
## Top left: what you are doing and how far away it is.

const W := 440.0
const ICONS := {"goto": &"diamond", "steal": &"crate", "hack": &"bolt", "chase": &"car", "escape": &"home", "kill": &"warn", "deliver": &"crate", "land": &"ship"}
var _title := ""
var _text := ""
var _icon: StringName = &"diamond"
var _dist := ""
var _progress := 0.0
var _left := -1.0
var _loot := 0
var _count := ""                  ## "2/3" when there are several of something
var _a := 0.0
var _fresh := 0.0


func place(safe: Rect2) -> void:
	size = Vector2(W, 150)
	position = safe.position


func tick(delta: float) -> void:
	var o: Dictionary = Missions.objective
	var on := String(o.get("text", "")) != "" and not hud.racing
	_a = move_toward(_a, 1.0 if on else 0.0, delta * 4.0)
	_fresh = maxf(_fresh - delta, 0.0)
	visible = _a > 0.0
	modulate.a = _a
	if on:
		if String(o.text) != _text: _fresh = 1.4
		_text = String(o.text)
		_title = String(Missions.active.get("title", "Job")).to_upper()
		_icon = ICONS.get(String(o.get("kind", "")), &"diamond")
		_progress = clampf(float(o.get("progress", 0.0) if o.get("progress") != null else 0.0), 0.0, 1.0)
		_left = float(o.get("time_left", -1.0) if o.get("time_left") != null else -1.0)
		_loot = int(Missions.loot)
		var total := int(o.get("total", 0) if o.get("total") != null else 0)
		_count = "%d/%d" % [int(o.get("count", 0)), total] if total > 1 else ""
		var v := hud.vehicle()
		_dist = HudInk.metres(snappedf(v.global_position.distance_to(hud.objective_at), 5.0)) if v and hud.objective_at != null else ""
	changed([_title, _text, _dist, snappedf(_progress, 0.01), ceili(_left), _loot, _count, snappedf(_fresh, 0.05)])


func paint() -> void:
	var f := UiKit.font(&"body")
	var box := f.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, W - 58, 19, 2)
	var row := _dist != "" or _count != "" or _left >= 0.0 or _loot > 0
	var h := 38.0 + box.y + (24.0 if row else 4.0) + (14.0 if _progress > 0.0 else 0.0)
	var c := UiKit.GOLD
	if _fresh > 0.0 and _fresh < 1.38:
		HudInk.plate(self, Rect2(0, 0, W - h * HudInk.LEAN, h), c, 0.92)
		var wide := (W - h * HudInk.LEAN - 14.0) * clampf((1.4 - _fresh) * 4.0, 0.0, 1.0)
		draw_colored_polygon([Vector2(h * HudInk.LEAN, 0), Vector2(h * HudInk.LEAN + wide, 0), Vector2(wide, h), Vector2(0, h)], Color(c, 0.30 * minf(_fresh, 1.0)))
	else:
		HudInk.plate(self, Rect2(0, 0, W - h * HudInk.LEAN, h), c, 0.92)
	var k := h * HudInk.LEAN
	HudInk.icon(self, _icon, Vector2(24 + k * 0.7, 21), 8.0, c)
	HudInk.text(self, Vector2(42 + k * 0.7, 27), HudInk.fit(_title, 16, W - 120, &"title"), 16, c, &"title", -1, 0)
	draw_multiline_string(f, Vector2(20 + k * 0.4, 52), _text, HORIZONTAL_ALIGNMENT_LEFT, W - 58, 19, 2, UiKit.TEXT)
	var y := 44.0 + box.y + 10.0
	var x := 22.0
	if _dist != "":
		x += HudInk.text(self, Vector2(x, y), _dist, 17, c, &"mono", -1, 0) + 18.0
	if _count != "":
		x += HudInk.text(self, Vector2(x, y), _count, 17, UiKit.TEXT, &"mono", -1, 0) + 18.0
	if _left >= 0.0:
		var hurry := _left < 15.0
		HudInk.icon(self, &"clock", Vector2(x + 6, y - 6), 7.0, UiKit.BAD if hurry else UiKit.TEXT, 0.0, true)
		x += HudInk.text(self, Vector2(x + 20, y), HudInk.clock(ceilf(_left)), 20 if hurry else 17, UiKit.BAD.lerp(Color.WHITE, 0.25) if hurry else UiKit.TEXT, &"mono", -1, 0) + 38.0
	if _loot > 0:
		HudInk.icon(self, &"crate", Vector2(x + 6, y - 6), 6.0, UiKit.GOOD)
		HudInk.text(self, Vector2(x + 18, y), UiKit.money(_loot), 16, UiKit.GOOD, &"mono", -1, 0)
	if _progress > 0.0:
		HudInk.bar(self, Rect2(12, h - 14, W - 66, 6), _progress, c)
