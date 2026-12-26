class_name HudCards
extends HudWidget
## The big moments, one at a time in the middle of the screen: arriving somewhere, a job done or blown, race countdown
## and result, being shot down, wrecked or arrested. Less important ones wait, or give way.

enum Card { NONE, ISLAND, RELIC, FAILED, DONE, RESULT, BUSTED, DEAD }
const LIFE := {Card.ISLAND: 4.2, Card.RELIC: 5.5, Card.FAILED: 5.0, Card.DONE: 6.5, Card.RESULT: 7.5, Card.BUSTED: 4.0, Card.DEAD: 9.0}

var _card := Card.NONE
var _d := {}
var _t := 0.0
var _count := -1                  ## race countdown digit, -1 none
var _count_t := 0.0
var _was_dead := false
var _busted_at := -10.0
var _dead_from := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Events.island_entered.connect(func(id: StringName) -> void:
		if hud.radar.hostiles == 0 and Heat.state == Heat.State.CLEAR: show_card(Card.ISLAND, Db.ISLANDS[id]))
	Events.mission_completed.connect(func(m: Dictionary, payout: int) -> void:
		show_card(Card.DONE, {title = m.get("title", "Job"), payout = payout, giver = m.get("giver", &"")}))
	Events.mission_failed.connect(func(m: Dictionary, reason: String) -> void:
		show_card(Card.FAILED, {title = m.get("title", "Job"), reason = reason}))
	Events.relic_found.connect(func(id: StringName) -> void: show_card(Card.RELIC, Db.RELICS.get(id, {})))
	Events.race_countdown.connect(func(n: int) -> void: _count = n; _count_t = 0.0)
	Events.race_finished.connect(func(r: Dictionary) -> void: show_card(Card.RESULT, r))
	Events.busted.connect(func() -> void:
		_busted_at = _now()
		show_card(Card.BUSTED, {}))


## True while a card has the middle of the screen.
func busy() -> bool: return _card != Card.NONE and _t < float(LIFE[_card]) - 0.4


func show_card(c: Card, data: Dictionary) -> void:
	if _card != Card.NONE and c < _card and _t < float(LIFE[_card]) - 0.5:
		return
	_card = c; _d = data; _t = 0.0


func tick(delta: float) -> void:
	_t += delta
	_count_t += delta
	if _count >= 0 and _count_t > (0.95 if _count > 0 else 1.3): _count = -1
	var p := hud.player()
	var dead := p.mode == PlayerController.Mode.DEAD
	if dead and not _was_dead:
		_dead_from = _now()
		if _now() - _busted_at > 1.0 and _card != Card.BUSTED:
			show_card(Card.DEAD, {car = is_instance_valid(p.vehicle) and p.vehicle is Car})
	elif not dead and _was_dead and _card in [Card.DEAD, Card.BUSTED]:
		_t = maxf(_t, float(LIFE[_card]) - 0.4)
	_was_dead = dead
	if _card != Card.NONE and _t > float(LIFE[_card]): _card = Card.NONE
	if _card != Card.NONE or _count >= 0 or _sig != 0:
		changed([_card, snappedf(_t, 0.016) if _card != Card.NONE else 0.0, _count, snappedf(_count_t, 0.016) if _count >= 0 else 0.0, size])


func paint() -> void:
	if _card != Card.NONE:
		var left := float(LIFE[_card]) - _t
		var k := smoothstep(0.0, 0.28, _t) * smoothstep(0.0, 0.4, left)
		match _card:
			Card.ISLAND: _island(k)
			Card.RELIC: _relic(k)
			Card.DONE: _done(k)
			Card.FAILED: _failed(k)
			Card.RESULT: _result(k)
			Card.BUSTED: _ended(k, "BUSTED", "The loot is gone. The car is impounded. You are not.", UiKit.LAW, true)
			Card.DEAD: _ended(k, "WRECKED" if _d.get("car", false) else "SHIP DOWN", "Bram is already on the way with the tow." if _d.get("car", false) else "The shard always floats home. So do you.", UiKit.BAD, false)
	if _count >= 0:
		_countdown()


# ------------------------------------------------------------------ pieces
## A band across the middle that fades out to both sides.
func _band(y: float, h: float, c: Color, a: float, reach: float = 0.5) -> void:
	var mid := size.x * 0.5; var w := size.x * reach
	var solid := Color(c, 0.86 * a); var none := Color(c, 0.0)
	draw_polygon([Vector2(mid - w, y), Vector2(mid - w * 0.45, y), Vector2(mid - w * 0.45, y + h), Vector2(mid - w, y + h)], [none, solid, solid, none])
	draw_rect(Rect2(mid - w * 0.45, y, w * 0.9, h), solid)
	draw_polygon([Vector2(mid + w * 0.45, y), Vector2(mid + w, y), Vector2(mid + w, y + h), Vector2(mid + w * 0.45, y + h)], [solid, none, none, solid])


func _rule(y: float, half: float, c: Color) -> void:
	var mid := size.x * 0.5
	draw_polyline_colors([Vector2(mid - half, y), Vector2(mid - half * 0.5, y), Vector2(mid + half * 0.5, y), Vector2(mid + half, y)], [Color(c, 0), c, c, Color(c, 0)], 2.0, true)


func _island(k: float) -> void:
	var y := size.y * 0.285
	var c := (_d.key as Color).lerp(Color.WHITE, 0.2)
	var slide := (1.0 - smoothstep(0.0, 0.5, _t)) * 40.0
	_band(y - 14, 122, UiKit.INK, k * 0.8, 0.36)
	HudInk.text(self, Vector2(size.x * 0.5 - slide, y + 40), String(_d.name).to_upper(), 46, Color(c, k), &"title", 0, 9)
	_rule(y + 54, 260.0 * smoothstep(0.1, 0.7, _t), Color(c, k))
	HudInk.text(self, Vector2(size.x * 0.5 + slide, y + 78), String(_d.tagline), 19, Color(UiKit.TEXT, k), &"body", 0, 5)
	var law := int(_d.get("police", 0))
	var words := "NO LAW HERE" if law == 0 else "LAW"
	var w := HudInk.width(words, 15, &"mono") + (0.0 if law == 0 else 12.0 + 5 * 19.0)
	var x := size.x * 0.5 - w * 0.5
	x += HudInk.text(self, Vector2(x, y + 101), words, 15, Color(UiKit.TEXT, 0.85 * k), &"mono") + 20.0
	if law > 0:
		for i in 5: HudInk.icon(self, &"star", Vector2(x + i * 19.0, y + 95), 7.0, Color(UiKit.GOLD, k * (1.0 if i < law else 0.35)), 0.0, i >= law)


func _relic(k: float) -> void:
	var y := size.y * 0.285
	_band(y - 14, 116, UiKit.INK, k, 0.4)
	HudInk.icon(self, &"diamond", Vector2(size.x * 0.5, y - 14), 17.0 + 4.0 * sin(_t * 2.0), Color(UiKit.GOLD, k))
	HudInk.text(self, Vector2(size.x * 0.5, y + 46), String(_d.get("name", "Relic")).to_upper(), 40, Color(UiKit.GOLD, k), &"title", 0, 8)
	HudInk.text(self, Vector2(size.x * 0.5, y + 78), String(_d.get("desc", "")), 19, Color(UiKit.TEXT, k), &"body", 0, 5)


func _done(k: float) -> void:
	var y := size.y * 0.29
	_band(y - 20, 186, UiKit.INK, k, 0.42)
	_rule(y - 20, 380, Color(UiKit.GOLD, k)); _rule(y + 166, 380, Color(UiKit.GOLD, k))
	var slam := lerpf(1.6, 1.0, smoothstep(0.0, 0.2, _t))
	HudInk.text(self, Vector2(size.x * 0.5, y + 44), "CLEAN GETAWAY", int(48 * slam), Color(UiKit.GOLD, k), &"title", 0, 9)
	HudInk.text(self, Vector2(size.x * 0.5, y + 78), String(_d.title), 21, Color(UiKit.TEXT, k), &"body", 0, 5)
	var paid := int(float(_d.payout) * smoothstep(0.5, 1.9, _t))
	HudInk.text(self, Vector2(size.x * 0.5, y + 136), "+" + UiKit.money(paid), 46, Color(UiKit.GOOD, k), &"title", 0, 8)


func _failed(k: float) -> void:
	var y := size.y * 0.285
	_band(y - 16, 128, UiKit.INK, k, 0.4)
	_rule(y - 16, 340, Color(UiKit.BAD, k)); _rule(y + 112, 340, Color(UiKit.BAD, k))
	HudInk.text(self, Vector2(size.x * 0.5, y + 40), "JOB BLOWN", 44, Color(HudInk.ALARM, k), &"title", 0, 9)
	HudInk.text(self, Vector2(size.x * 0.5, y + 72), String(_d.title), 20, Color(UiKit.TEXT, k), &"body", 0, 5)
	HudInk.text(self, Vector2(size.x * 0.5, y + 98), String(_d.reason), 18, Color(UiKit.TEXT, 0.85 * k), &"body", 0, 5)


func _result(k: float) -> void:
	var y := size.y * 0.29
	var place_ := int(_d.get("position", _d.get("place", 0)))
	var c := UiKit.GOLD if place_ <= 1 else (UiKit.TEXT if place_ <= 3 else UiKit.DIM.lerp(Color.WHITE, 0.3))
	var lines: Array = []
	if _d.get("time") != null: lines.append(["Time", HudInk.lap_time(float(_d.time)), UiKit.TEXT])
	if _d.get("best") != null and float(_d.best) > 0.0: lines.append(["Best lap", HudInk.lap_time(float(_d.best)), UiKit.TEXT])
	var score: Variant = _d.get("drift_score", _d.get("score"))
	if score != null and int(score) > 0: lines.append(["Drift score", UiKit.money(int(score)).trim_suffix(" cr"), UiKit.HOT])
	if int(_d.get("prize", _d.get("payout", 0))) > 0: lines.append(["Winnings", "+" + UiKit.money(int(_d.get("prize", _d.get("payout", 0)))), UiKit.GOOD])
	var h := 150.0 + 30.0 * lines.size()
	_band(y - 20, h, UiKit.INK, k, 0.4)
	_rule(y - 20, 360, Color(c, k)); _rule(y - 20 + h, 360, Color(c, k))
	var slam := lerpf(1.7, 1.0, smoothstep(0.0, 0.22, _t))
	var head := "FINISHED" if place_ <= 0 else ("FIRST" if place_ == 1 else "%d%s" % [place_, HudInk.ordinal(place_)])
	if _d.get("out", false): head = "DID NOT FINISH"
	HudInk.text(self, Vector2(size.x * 0.5, y + 62), head, int(64 * slam), Color(c, k), &"title", 0, 10)
	HudInk.text(self, Vector2(size.x * 0.5, y + 98), String(_d.get("name", "Street race")), 20, Color(UiKit.TEXT, k), &"body", 0, 5)
	for i in lines.size():
		var a := k * smoothstep(0.35 + i * 0.18, 0.55 + i * 0.18, _t)
		HudInk.text(self, Vector2(size.x * 0.5 - 14, y + 136 + i * 30), lines[i][0], 18, Color(UiKit.TEXT, 0.75 * a), &"body", 1, 5)
		HudInk.text(self, Vector2(size.x * 0.5 + 14, y + 136 + i * 30), lines[i][1], 22, Color(lines[i][2], a), &"mono", -1, 5)


func _ended(k: float, head: String, line: String, c: Color, law: bool) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.INK, 0.52 * k))
	var y := size.y * 0.40
	_band(y - 26, 172, UiKit.INK, k, 0.5)
	_rule(y - 26, 520, Color(c, k))
	_rule(y + 146, 520, Color(UiKit.BAD if law else c, k))
	var slam := lerpf(1.5, 1.0, smoothstep(0.0, 0.25, _t))
	HudInk.text(self, Vector2(size.x * 0.5, y + 54), head, int(76 * slam), Color(c.lerp(Color.WHITE, 0.25), k), &"title", 0, 10)
	HudInk.text(self, Vector2(size.x * 0.5, y + 92), line, 20, Color(UiKit.TEXT, k), &"body", 0, 5)
	var p := hud.player()
	var wait := p._respawn_at - _now()
	if p.mode == PlayerController.Mode.DEAD and wait > 0.0:
		var total := maxf(p._respawn_at - _dead_from, 0.1)
		HudInk.bar(self, Rect2(size.x * 0.5 - 130, y + 112, 260, 8), 1.0 - wait / total, Color(UiKit.TEXT, k))
		HudInk.text(self, Vector2(size.x * 0.5 + 146, y + 121), "%d" % ceili(wait), 17, Color(UiKit.TEXT, k), &"mono", -1)


func _countdown() -> void:
	var k := clampf(_count_t / 0.95, 0.0, 1.0)
	var c := UiKit.GOOD if _count == 0 else (UiKit.GOLD if _count == 1 else UiKit.HOT)
	var s := lerpf(1.5, 1.0, smoothstep(0.0, 0.16, k)) * (1.0 + k * 0.06)
	var a := 1.0 - smoothstep(0.7, 1.0, k)
	var at := Vector2(size.x * 0.5, size.y * 0.36)
	HudInk.ring_glow(self, at, 92.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), Color(c, 0.8 * a), 6.0)
	HudInk.text(self, at + Vector2(0, 44), "GO" if _count == 0 else str(_count), int(120 * s), Color(c.lerp(Color.WHITE, 0.3), a), &"title", 0, 12)


func _now() -> float: return Time.get_ticks_msec() / 1000.0
