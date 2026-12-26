class_name ShopDeck
extends Control
## The plate under the vehicle: what is highlighted, what it does to the numbers, and what pressing Enter will do.
## A stat is [label, value now, value with this, full scale, text], plus true at the end when less is better.

signal go

const ACT := 292.0
const STAT_H := 23.0
var item: ShopItem
var stats: Array = []
var mixing := false                       ## the colour mixer is open: the button sprays
var _bars: Dictionary = {}                ## label -> shown [now, then]
var _over := false


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func show_item(i: ShopItem, p_stats: Array) -> void:
	item = i; stats = p_stats
	for s: Array in stats:
		if not _bars.has(s[0]): _bars[s[0]] = [s[1], s[1]]
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	var k := 1.0 - exp(-16.0 * delta)
	var moving := false
	for s: Array in stats:
		var b: Array = _bars[s[0]]
		for n in 2:
			b[n] = lerpf(b[n], s[n + 1], k)
			if absf(b[n] - s[n + 1]) > 0.002 * float(s[3]): moving = true
			else: b[n] = s[n + 1]
	queue_redraw()
	if not moving: set_process(false)


func _act_rect() -> Rect2: return Rect2(size.x - ACT - 12.0, size.y - 74.0, ACT, 56.0)


func _has_point(p: Vector2) -> bool: return _act_rect().has_point(p)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		go.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		_over = what == NOTIFICATION_MOUSE_ENTER
		queue_redraw()


func _draw() -> void:
	if item == null: return
	MenuKit.slab(self, Rect2(Vector2.ZERO, size), MenuKit.SLAB_DEEP, 22.0)
	MenuKit.glow_line(self, Vector2(size.y * MenuKit.LEAN, 0), Vector2(0, size.y), UiKit.HOT, 3.0)
	var x := 58.0
	var text_w := (300.0 if not stats.is_empty() else size.x - ACT - 110.0)
	MenuKit.text(self, Vector2(x, 42), item.title, 29, UiKit.TEXT, &"title", text_w + 40.0)
	var f := UiKit.font(&"body")
	draw_multiline_string(f, Vector2(x - 8, 70), item.blurb, HORIZONTAL_ALIGNMENT_LEFT, text_w, 18, 4, UiKit.TEXT.lerp(UiKit.DIM, 0.35))
	_draw_stats(x + text_w + 34.0)
	_draw_action()


func _draw_stats(x0: float) -> void:
	if stats.is_empty(): return
	var w := size.x - ACT - 40.0 - x0
	for i in stats.size():
		var s: Array = stats[i]
		var y := 12.0 + i * STAT_H
		var x := x0 - y * MenuKit.LEAN + 14.0
		var b: Array = _bars[s[0]]
		MenuKit.text(self, Vector2(x, y + 15), s[0], 16, UiKit.DIM.lerp(UiKit.TEXT, 0.3))
		var bx := x + 92.0
		var bw := w - 92.0 - 96.0
		var now := clampf(b[0] / float(s[3]), 0.0, 1.0); var then := clampf(b[1] / float(s[3]), 0.0, 1.0)
		MenuKit.slab(self, Rect2(bx, y + 3, bw, 12), Color(1, 1, 1, 0.09))
		var less := s.size() > 5 and bool(s[5])
		if then > now + 0.001:
			MenuKit.slab(self, Rect2(bx, y + 3, bw * then, 12), UiKit.BAD if less else UiKit.GOOD)
		elif then < now - 0.001:
			MenuKit.slab(self, Rect2(bx, y + 3, bw * now, 12), Color(UiKit.GOOD, 0.55) if less else UiKit.BAD)
		MenuKit.slab(self, Rect2(bx, y + 3, bw * minf(now, then), 12), UiKit.TEXT)
		var c := UiKit.TEXT if absf(float(s[2]) - float(s[1])) < 0.001 * float(s[3]) else (UiKit.GOOD if (float(s[2]) > float(s[1])) != less else UiKit.BAD)
		MenuKit.text(self, Vector2(bx + bw + 10, y + 15), s[4], 16, c, &"mono")


func _draw_action() -> void:
	var st := item.state()
	var r := _act_rect()
	var verb := ""
	var c := UiKit.HOT
	match st if item.opens.is_null() else -1:
		ShopItem.State.FITTED: verb = item.verbs[0]; c = UiKit.COLD
		ShopItem.State.OWNED: verb = item.verbs[1]
		ShopItem.State.BUY: verb = item.verbs[2]
		ShopItem.State.SHORT: verb = "Too dear"; c = Color(0.36, 0.30, 0.46)
		ShopItem.State.LOCKED: verb = "Locked"; c = Color(0.36, 0.30, 0.46)
	if item.paint_field != &"": verb = "Spray it" if mixing else "Mix a colour"
	if item.opens.is_valid(): verb = "Choose"; c = UiKit.HOT
	var above := ""
	var ac := UiKit.GOLD
	match st:
		ShopItem.State.BUY: above = UiKit.money(item.price) if item.price > 0 else "Free"
		ShopItem.State.SHORT: above = "%s short" % UiKit.money(item.price - Profile.credits()); ac = UiKit.BAD
		ShopItem.State.LOCKED: above = item.why; ac = UiKit.TEXT.lerp(UiKit.DIM, 0.4)
		ShopItem.State.OWNED: above = "Already yours" if item.owned_word != "" else ""; ac = UiKit.GOOD
	if item.paint_field != &"": above = "%s a respray" % UiKit.money(item.price); ac = UiKit.GOLD
	if item.opens.is_valid(): above = ""
	MenuKit.text(self, Vector2(r.position.x + 10, 46), above, 24 if above.length() < 18 else 17, ac, &"mono", r.size.x - 20, HORIZONTAL_ALIGNMENT_CENTER)
	var solid := st in [ShopItem.State.BUY, ShopItem.State.OWNED] or item.paint_field != &"" or item.opens.is_valid()
	MenuKit.slab(self, r, Color(c, 1.0 if solid else 0.28))
	MenuKit.edge(self, MenuKit.lean_poly(r), Color(c.lerp(Color.WHITE, 0.8 if _over else 0.25), 0.95), 2.5 if _over else 1.5)
	MenuKit.text(self, r.position + Vector2(0, MenuKit.mid(r.size.y, 23)), verb.to_upper(), 23, UiKit.TEXT, &"title", r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
