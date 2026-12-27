class_name HudWeapons
extends HudWidget
## Guns grouped by kind, missile racks with what is left in them, flares. The bar is time until it fires again.

const ROW := 29.0
const W := 252.0
var _rows: Array = []             ## [key, name, value text, ratio, color, ok]
var _safe := Rect2()


func place(safe: Rect2) -> void:
	_safe = safe
	_fit()


func _fit() -> void:
	size = Vector2(W, maxf(ROW * _rows.size() + 12.0, 92.0))
	position = _safe.end - size


func tick(_delta: float) -> void:
	var s := hud.ship()
	if s == null or s.weapons == null:
		return
	var rows: Array = []
	var held := s.cruise != Ship.Cruise.OFF or s.stalled or s.is_disabled()
	var groups := {}
	for g: Dictionary in s.weapons.guns:
		if not groups.has(g.id): groups[g.id] = [0, 0.0]
		groups[g.id][0] += 1
		groups[g.id][1] = maxf(groups[g.id][1], (float(g.next) - s._t) / float(g.refire) if float(g.refire) >= 0.4 else 0.0)
	for id: StringName in groups:
		var d: Dictionary = Db.gun(id)
		var n: int = groups[id][0]
		rows.append([Controls.key(&"ship_fire"), d.name, "×%d" % n if n > 1 else "", 1.0 - clampf(groups[id][1], 0.0, 1.0), d.color, not held and s.energy >= float(d.energy)])
	var racks := {}
	for r: Dictionary in s.weapons.racks:
		if not racks.has(r.id): racks[r.id] = [0, 0, INF]
		racks[r.id][0] += int(s.ammo[r.slot]) if r.slot < s.ammo.size() else 0
		racks[r.id][1] += int(Db.missile(r.id).ammo)
		racks[r.id][2] = minf(racks[r.id][2], (float(r.next) - s._t) / float(r.refire))
	for id: StringName in racks:
		var d: Dictionary = Db.missile(id)
		rows.append([Controls.key(&"ship_missile"), d.name, "%d" % racks[id][0], 1.0 - clampf(racks[id][2], 0.0, 1.0), d.color, not held and racks[id][0] > 0])
	var wait := clampf((s.flare_ready_at - Ship.now()) / ShipFlight.FLARE_COOLDOWN, 0.0, 1.0)
	rows.append([Controls.key(&"ship_flare"), "Flares", "READY" if wait <= 0.0 else "%d s" % ceili(wait * ShipFlight.FLARE_COOLDOWN), 1.0 - wait, UiKit.GOLD, wait <= 0.0])
	for r: Array in rows: r[3] = snappedf(r[3], 0.02)
	if rows.size() != _rows.size():
		_rows = rows
		_fit()
	_rows = rows
	changed(rows)


func paint() -> void:
	HudInk.plate(self, Rect2(-6, -4, W, size.y + 4), UiKit.COLD, 0.85, true)
	for i in _rows.size():
		var r: Array = _rows[i]
		var y := size.y - ROW * (_rows.size() - i) + 17.0
		var ok: bool = r[5]
		var c: Color = r[4] if ok else UiKit.DIM
		HudInk.key(self, Vector2(12, y - 1), r[0], 14, UiKit.TEXT if ok else UiKit.DIM)
		HudInk.text(self, Vector2(72, y - 1), HudInk.fit(r[1], 16, 118.0), 16, UiKit.TEXT if ok else UiKit.DIM, &"body", -1, 0)
		HudInk.text(self, Vector2(W - 20, y - 1), r[2], 17, UiKit.TEXT if ok else (UiKit.BAD if r[2] == "0" else UiKit.DIM), &"mono", 1, 0)
		HudInk.bar(self, Rect2(72, y + 5, 158, 3), r[3], c)
