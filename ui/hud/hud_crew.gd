class_name HudCrew
extends HudWidget
## Co-op only: who is with you, what they are in, how they are doing and how far off they are.

const ROW := 41.0
var _rows: Array = []


func place(safe: Rect2) -> void:
	size = Vector2(300, ROW * 3 + 8)
	position = safe.position + Vector2(0, 168)


func tick(_delta: float) -> void:
	visible = not hud.crew.is_empty()
	if not visible:
		return
	var v := hud.vehicle()
	var rows: Array = []
	for m: Dictionary in hud.crew:
		var n: Variant = m.node
		if not HudRadar.alive(n):
			rows.append([m.name, m.color, &"cross", 0.0, "down"])
			continue
		var hp: float = n.hull_ratio() if n is Ship else n.armor_ratio()
		var d: float = n.global_position.distance_to(v.global_position) if v else 0.0
		rows.append([m.name, m.color, &"ship" if n is Ship else &"car", snappedf(hp, 0.01), HudInk.metres(snappedf(d, 10.0))])
	_rows = rows
	changed(rows)


func paint() -> void:
	for i in _rows.size():
		var r: Array = _rows[i]
		var y := ROW * i
		var c := (r[1] as Color).lerp(Color.WHITE, 0.25)
		HudInk.plate(self, Rect2(0, y, 266, ROW - 5), c, 1.0, false, 8.0)
		HudInk.icon(self, r[2], Vector2(21, y + 14), 8.0, c)
		HudInk.text(self, Vector2(38, y + 19), HudInk.fit(r[0], 16, 118), 16, UiKit.TEXT, &"body", -1, 0)
		HudInk.text(self, Vector2(254, y + 19), r[4], 14, UiKit.TEXT if r[3] > 0.0 else UiKit.BAD, &"mono", 1, 0)
		HudInk.bar(self, Rect2(38, y + 26, 212, 4), r[3], UiKit.GOOD.lerp(UiKit.BAD, 1.0 - float(r[3])))
