class_name HudCluster
extends HudWidget
## The car's instrument: revs curl round the left of the map, nitrous round the right, speed and gear beside it.
## One place to glance at, so the eyes stay on the road.

const REV_FROM := deg_to_rad(138.0)
const REV_TO := deg_to_rad(334.0)
const NOS_FROM := deg_to_rad(76.0)      ## empty end, at the bottom
const NOS_TO := deg_to_rad(-16.0)
const R := 136.0
const RED := 0.88                       ## share of the dial where it is time to change up
const TOP_REVS := 8

var map := HudMap.new()
var _dial := Dial.new()
var _mid := Vector2.ZERO
var _rpm := 0.0
var _nos := 0.0
var _ghost := 1.0
var _wait := 0.0
var _v := 0
var _gear := 1
var _armor := 1.0
var _word := ""
var _word_col := UiKit.TEXT
var _gadget: Array = []                 ## [name, ratio, seconds]
var _burn := false
var _kick := 0.0


func _ready() -> void:
	for w: HudWidget in [_dial, map]:
		w.hud = hud
		add_child(w)
	_dial.show_behind_parent = true


func place(safe: Rect2) -> void:
	size = Vector2(590, 340)
	position = safe.end - size + Vector2(6, 6)
	_mid = Vector2(size.x - 172.0, size.y - 170.0)
	_dial.mid = _mid
	map.place_at(_mid)
	_dial.queue_redraw(); queue_redraw()


func tick(delta: float) -> void:
	var c := hud.car()
	if c == null:
		return
	_rpm = lerpf(_rpm, c.rpm, 1.0 - exp(-18.0 * delta))
	_nos = c.nitro_ratio()
	_v = roundi(c.speed() * 3.6)
	if c.gear != _gear: _kick = 0.16
	_kick = maxf(_kick - delta, 0.0)
	_gear = c.gear
	if c.armor_ratio() < _armor - 0.004: _wait = 0.4
	_armor = c.armor_ratio()
	_wait -= delta
	_ghost = maxf(_armor, _ghost if _wait > 0.0 else move_toward(_ghost, _armor, delta * 0.8))
	_burn = c.nitro_active
	var t := Car.now()
	_word = ""
	if c.disabled_until > t: _word = "ENGINE DEAD  %d" % ceili(c.disabled_until - t); _word_col = UiKit.BAD
	elif c.spiked(): _word = "TYRES SHREDDED"; _word_col = UiKit.BAD
	elif c.oiled_until > t: _word = "ON OIL"; _word_col = UiKit.GOLD
	elif c.jammer_until > t: _word = "JAMMING  %d" % ceili(c.jammer_until - t); _word_col = UiKit.GOOD
	_gadget = []
	var id := StringName(c.build.get("gadget", &"none"))
	if id != &"none" and Db.GADGETS.has(id):
		var left := maxf(c.gadget_ready_at - t, 0.0)
		_gadget = [Db.GADGETS[id].name, snappedf(1.0 - left / maxf(float(Db.GADGETS[id].cooldown), 0.1), 0.02), ceili(left)]
	map.tick(delta)
	changed([snappedf(_rpm, 0.008), snappedf(_nos, 0.008), _v, _gear, snappedf(_armor, 0.004), snappedf(_ghost, 0.01), _word, _gadget, _burn, snappedf(_kick, 0.04)])


func paint() -> void:
	# revs
	var span := REV_TO - REV_FROM
	var calm := minf(_rpm, RED)
	HudInk.ring_glow(self, _mid, R, REV_FROM, REV_FROM + span * calm, UiKit.COLD, 13.0)
	var hot := _rpm > RED
	if hot:
		HudInk.ring_glow(self, _mid, R, REV_FROM + span * RED, REV_FROM + span * minf(_rpm, 1.0), UiKit.HOT, 13.0)
	var tip := REV_FROM + span * clampf(_rpm, 0.0, 1.0)
	var d := Vector2.from_angle(tip)
	draw_line(_mid + d * (R - 13), _mid + d * (R + 13), Color.WHITE, 3.0, true)
	# nitrous
	var nos := UiKit.GOLD if _nos > 0.15 else UiKit.BAD
	if _nos > 0.005:
		HudInk.ring_glow(self, _mid, R, NOS_FROM, lerpf(NOS_FROM, NOS_TO, _nos), Color.WHITE if _burn else nos, 13.0 if not _burn else 16.0)
	# speed
	var right := _mid.x - 178.0
	HudInk.text(self, Vector2(right, _mid.y + 62), str(_v), 82, UiKit.TEXT, &"title", 1, 9)
	HudInk.text(self, Vector2(right - 6, _mid.y + 84), "km/h", 17, UiKit.TEXT, &"body", 1)
	# gear, and the shift light around it
	var gc := UiKit.HOT if hot else (UiKit.TEXT if _kick <= 0.0 else UiKit.GOLD)
	var box := Rect2(right - 56, _mid.y - 72, 48, 52)
	draw_colored_polygon(HudInk.slant(box), Color(UiKit.INK.lerp(UiKit.HOT, 0.45 if hot else 0.0), 0.82))
	var edge := HudInk.slant(box); edge.append(edge[0])
	draw_polyline(edge, gc, 3.0 if hot else 1.6, true)
	HudInk.text(self, box.get_center() + Vector2(7, 14), "R" if _gear == 0 else str(_gear), 36, gc.lerp(Color.WHITE, 0.4), &"title", 0, 0)
	if hot:
		HudInk.icon(self, &"up", Vector2(box.position.x - 10, box.get_center().y), 8.0, UiKit.HOT)
	if _word != "":
		HudInk.text(self, Vector2(right, _mid.y - 88), _word, 16, _word_col, &"mono", 1)
	# armour, then the gadget
	var y := _mid.y + 102.0
	var low := UiKit.GOOD.lerp(UiKit.GOLD, smoothstep(0.8, 0.45, _armor)).lerp(UiKit.BAD, smoothstep(0.45, 0.25, _armor))
	HudInk.icon(self, &"car", Vector2(right - 196, y + 6), 9.0, UiKit.INK)
	HudInk.icon(self, &"car", Vector2(right - 196, y + 6), 8.0, low)
	HudInk.bar(self, Rect2(right - 180, y, 182, 11), _armor, low, _ghost, 4)
	if not _gadget.is_empty():
		var ready: bool = _gadget[2] <= 0
		var c := UiKit.COLD if ready else UiKit.DIM
		var kw := HudInk.key(self, Vector2(right - 206, y + 42), Controls.key(&"car_gadget"), 15, UiKit.TEXT if ready else UiKit.DIM, _gadget[1] if not ready else -1.0)
		HudInk.text(self, Vector2(right - 206 + kw + 10, y + 42), HudInk.fit(_gadget[0], 16, 126), 16, UiKit.TEXT if ready else UiKit.DIM)
		HudInk.text(self, Vector2(right, y + 42), "READY" if ready else "%d s" % _gadget[2], 15, c, &"mono", 1)


## Track, ticks and numbers: painted once.
class Dial extends HudWidget:
	var mid := Vector2.ZERO

	func paint() -> void:
		var span := HudCluster.REV_TO - HudCluster.REV_FROM
		HudInk.arc(self, mid, HudCluster.R, HudCluster.REV_FROM - 0.03, HudCluster.REV_TO + 0.03, Color(UiKit.INK, 0.8), 25.0)
		HudInk.arc(self, mid, HudCluster.R, HudCluster.REV_FROM, HudCluster.REV_TO, HudInk.TRACK, 13.0)
		HudInk.arc(self, mid, HudCluster.R, HudCluster.REV_FROM + span * HudCluster.RED, HudCluster.REV_TO, Color(UiKit.HOT, 0.38), 13.0)
		HudInk.arc(self, mid, HudCluster.R, HudCluster.NOS_TO - 0.03, HudCluster.NOS_FROM + 0.03, Color(UiKit.INK, 0.8), 25.0)
		HudInk.arc(self, mid, HudCluster.R, HudCluster.NOS_TO, HudCluster.NOS_FROM, HudInk.TRACK, 13.0)
		for i in HudCluster.TOP_REVS + 1:
			var k := float(i) / HudCluster.TOP_REVS
			var d := Vector2.from_angle(HudCluster.REV_FROM + span * k)
			var c := UiKit.HOT if k >= HudCluster.RED else UiKit.TEXT
			draw_line(mid + d * (HudCluster.R + 9), mid + d * (HudCluster.R + 17), c, 2.0, true)
			HudInk.text(self, mid + d * (HudCluster.R + 28) + Vector2(0, 5), str(i), 15, c, &"mono", 0, 5)
		for i in 3:
			var d := Vector2.from_angle(lerpf(HudCluster.NOS_FROM, HudCluster.NOS_TO, (i + 1) / 4.0))
			draw_line(mid + d * (HudCluster.R + 9), mid + d * (HudCluster.R + 15), UiKit.GOLD, 2.0, true)
		HudInk.text(self, mid + Vector2.from_angle(HudCluster.NOS_FROM) * (HudCluster.R + 4) + Vector2(-30, 9), "N₂O", 15, UiKit.GOLD, &"mono", 1, 5)
