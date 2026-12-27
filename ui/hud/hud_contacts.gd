class_name HudContacts
extends HudWidget
## The scanner list, most urgent first. Empty sky, empty list.

const ROW := 27.0
const ROWS := HudRadar.ROWS
const W := 316.0
var _rows: Array = []
var _more := 0
var _a := 0.0


func place(safe: Rect2) -> void:
	size = Vector2(W, ROW * ROWS + 34.0)
	position = Vector2(safe.position.x, safe.end.y - 176.0 - size.y)


func tick(delta: float) -> void:
	var rows: Array = []
	var list := hud.radar.contacts
	for c in hud.radar.rows():
		rows.append([c.name, c.side, HudInk.metres(snappedf(c.dist, 20.0)), c.node == hud.target()])
	_a = move_toward(_a, 0.0 if rows.is_empty() else 1.0, delta * 4.0)
	visible = _a > 0.0
	modulate.a = _a
	if not rows.is_empty():
		_rows = rows
		_more = maxi(list.size() - ROWS, 0)
	changed([_rows, _more, hud.radar.hostiles])


func paint() -> void:
	var top := size.y - ROW * _rows.size() - 30.0 # grows upward from just above the radio
	var h := size.y - top
	var hot := hud.radar.hostiles > 0
	var c := UiKit.BAD if hot else UiKit.COLD
	HudInk.plate(self, Rect2(0, top, W - h * HudInk.LEAN, h), c, 0.95)
	var lean := func(y: float) -> float: return (size.y - y) * HudInk.LEAN
	var x: float = lean.call(top + 14.0) + 14.0
	HudInk.text(self, Vector2(x, top + 20), "%d HOSTILE" % hud.radar.hostiles if hot else "SCANNER", 14, c.lerp(Color.WHITE, 0.3), &"mono", -1, 0)
	if _more > 0:
		HudInk.text(self, Vector2(W - 22, top + 20), "+%d" % _more, 14, UiKit.DIM, &"mono", 1, 0)
	for i in _rows.size():
		var r: Array = _rows[i]
		var y := top + 30.0 + ROW * i
		x = lean.call(y + ROW * 0.5) + 14.0
		var col := HudRadar.side_color(r[1])
		if r[3]:
			draw_colored_polygon(HudInk.slant(Rect2(x - 8, y + 1, W - 34, ROW - 3)), Color(col, 0.26))
			draw_line(Vector2(x - 6, y + 2), Vector2(x - 8, y + ROW - 3), col, 3.0)
		HudInk.text(self, Vector2(x + 1, y + 18), str(i + 1), 13, UiKit.TEXT if r[3] else UiKit.DIM, &"mono", -1, 0) # the key that locks it
		HudInk.icon(self, HudRadar.side_icon(r[1]), Vector2(x + 23, y + 13), 6.5, col, 0.0, r[1] != HudRadar.Stance.HOSTILE)
		HudInk.text(self, Vector2(x + 38, y + 19), HudInk.fit(r[0], 16, 163.0), 16, UiKit.TEXT if r[1] != HudRadar.Stance.NEUTRAL else UiKit.TEXT.darkened(0.2), &"body", -1, 0)
		HudInk.text(self, Vector2(x + W - 56, y + 19), r[2], 15, col.lerp(Color.WHITE, 0.45), &"mono", 1, 0)
