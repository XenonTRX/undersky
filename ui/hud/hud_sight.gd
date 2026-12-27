class_name HudSight
extends HudWidget
## Everything round the middle of the screen: cursor, nose marker, the steering line between them, cruise ring,
## lead pip, hit markers, incoming missiles and where the last hit came from. Repaints every frame while flying,
## apart from the cursor and the nose marker, which only move.

const HIT_TIME := 0.22
const KILL_TIME := 0.7
const HURT_TIME := 0.9
const AIM_AT := 1200.0
const AIM := Color("e6ff3d")      ## nothing else in the sky or on the HUD has this colour

var _t := 0.0
var _hit := 0.0
var _kill := 0.0
var _hurts: Array = []            ## [world pos, age, strength]
var _missiles: Array = []
var _ring := 0.0                  ## 0..1 cruise ring presence
var _warn := 0.0
var _phase := 0.0
var _beep: AudioStreamPlayer
var _learning := 12               ## hits until the aiming mark stops saying what it is
var _cursor_mark: CursorMark
var _nose_mark: NoseMark


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_beep = AudioStreamPlayer.new()
	_beep.bus = &"SFX"
	_beep.stream = Sfx.stream(&"lock_warning")
	add_child(_beep)
	_nose_mark = NoseMark.new()
	_cursor_mark = CursorMark.new()
	for m: HudWidget in [_nose_mark, _cursor_mark]:
		m.visible = false
		add_child(m)


func hit() -> void:
	_hit = HIT_TIME
	_learning = maxi(_learning - 1, 0)
func kill() -> void: _kill = KILL_TIME


func hurt(from: Vector3, strength: float) -> void:
	for h: Array in _hurts:
		if (h[0] as Vector3).distance_squared_to(from) < 900.0:
			h[0] = from; h[1] = 0.0; h[2] = maxf(h[2], strength)
			return
	_hurts.append([from, 0.0, strength])
	if _hurts.size() > 5: _hurts.pop_front()


func tick(delta: float) -> void:
	_t += delta
	_hit = maxf(_hit - delta, 0.0)
	_kill = maxf(_kill - delta, 0.0)
	for h: Array in _hurts: h[1] += delta
	_hurts = _hurts.filter(func(h: Array) -> bool: return h[1] < HURT_TIME)
	var s := hud.ship()
	_missiles = hud.fake_missiles if not hud.fake_missiles.is_empty() else (Combat.incoming(s.entity_id, 2500.0) if s and hud.flying else [])
	_warn = move_toward(_warn, 0.0 if _missiles.is_empty() else 1.0, delta * 6.0)
	var urgent := urgency(_missiles[0].eta) if not _missiles.is_empty() else 0.0
	_phase = fposmod(_phase + delta * lerpf(0.9, 3.2, urgent), 1.0)
	if _beep.stream:
		if not _missiles.is_empty():
			_beep.volume_db = lerpf(-16.0, -3.0, urgent)
			_beep.pitch_scale = lerpf(0.85, 1.35, urgent)
			if not _beep.playing: _beep.play()
		elif _beep.playing: _beep.stop()
	if s:
		var busy := s.cruise == Ship.Cruise.CHARGING or s.cruise_locked()
		_ring = move_toward(_ring, 1.0 if busy or s.cruise == Ship.Cruise.ON else 0.0, delta * 5.0)
	queue_redraw()


## 0 = seven seconds or more away, 1 = about to land.
static func urgency(eta: float) -> float: return 1.0 - clampf((eta - 0.6) / 6.4, 0.0, 1.0)


func paint() -> void:
	var s := hud.ship()
	var aiming := hud.flying and s != null and s.state == Ship.State.FLYING
	_nose_mark.visible = aiming
	_cursor_mark.visible = aiming
	if hud.flying and s:
		var at := hud.cursor()
		var nose := s.get_global_transform_interpolated()
		var far := nose.origin - nose.basis.orthonormalized().z * AIM_AT
		var front := hud.eye.at(far) if hud.eye.ahead(far) else hud.eye.centre
		if s.state == Ship.State.FLYING:
			_steering(front, at)
			_cruise(s, front)
			var on_target := _lead(s, at)
			_cursor(s, at, on_target)
		_hits(at)
		_incoming()
	elif _hit > 0.0 or _kill > 0.0:
		_hits(hud.eye.centre)
	_damage()


# ------------------------------------------------------------------ aiming
func _steering(from: Vector2, to: Vector2) -> void:
	var d := from.distance_to(to)
	_nose_mark.position = from
	if d < 34.0:
		return
	var dir := (to - from) / d
	var a := clampf(d / 260.0, 0.25, 1.0)
	var x := 22.0
	var pts := PackedVector2Array()
	var tints := PackedColorArray(); var shades := PackedColorArray()
	var side := dir.orthogonal() * 4.5
	while x < d - 20.0: # chevrons, closer together the harder it is turning
		var p := from + dir * x
		var k := a * lerpf(0.35, 0.95, x / d)
		pts.append_array([p - side - dir * 4.0, p, p, p + side - dir * 4.0])
		for i in 2:
			tints.append(Color(UiKit.COLD, k)); shades.append(Color(UiKit.INK, 0.45 * k))
		x += lerpf(26.0, 15.0, a)
	if not pts.is_empty():
		draw_multiline_colors(pts, shades, 4.0)
		draw_multiline_colors(pts, tints, 1.8, true)


func _cursor(s: Ship, at: Vector2, on_target: bool) -> void:
	_cursor_mark.position = at
	_cursor_mark.show_state(on_target, s.cruise == Ship.Cruise.OFF and not s.stalled and not s.is_disabled(), not PilotInput.mouse_steer)


## Where to shoot so it arrives. Bright and open while the shot would fall right, filled in when the cursor is on it,
## faint when the target is still out of range.
func _lead(s: Ship, at: Vector2) -> bool:
	var t := hud.target()
	if t == null or t is Pickup or HudRadar.side_of(t.faction, s.faction) == HudRadar.Stance.FRIEND or s.weapons == null or s.weapons.guns.is_empty():
		return false
	var gun: Dictionary = Db.gun(s.weapons.guns[0].id)
	var reach := float(gun.get("range", float(gun.speed) * float(gun.life)))
	var from := s.get_global_transform_interpolated().origin
	var to := t.get_global_transform_interpolated().origin
	var d := from.distance_to(to)
	if d > reach * 2.5 or s.cruise == Ship.Cruise.ON:
		return false
	var aim := to if float(gun.speed) <= 0.0 else Combat.lead(from, s.velocity(), to, t.velocity(), gun.speed)
	if not hud.eye.ahead(aim) or not hud.eye.ahead(to):
		return false
	var p := hud.eye.at(aim)
	var q := hud.eye.at(to)
	var near := d <= reach
	var on := near and p.distance_to(at) < 24.0
	var c := UiKit.HOT if on else (AIM if near else Color(AIM, 0.5))
	var r := 17.0 if near else 12.0
	if p.distance_to(q) > r + 16.0: # tied to what it belongs to
		var way := q.direction_to(p)
		draw_line(q + way * 14.0, p - way * (r + 4.0), Color(UiKit.INK, 0.5 * c.a), 5.0)
		draw_line(q + way * 14.0, p - way * (r + 4.0), Color(c, 0.75 * c.a), 2.0, true)
	if on: draw_circle(p, r, Color(c, 0.35))
	HudInk.arc(self, p, r, 0.0, TAU, Color(UiKit.INK, 0.75 * c.a), 7.5 if near else 5.0)
	HudInk.arc(self, p, r, 0.0, TAU, c, 3.2 if near else 1.8)
	if near:
		for k in 4:
			var way := Vector2.from_angle(TAU * k / 4.0)
			draw_line(p + way * (r - 7.0), p + way * (r + 7.0), Color(UiKit.INK, 0.75), 6.0)
			draw_line(p + way * (r - 6.0), p + way * (r + 6.0), c, 2.6, true)
	draw_circle(p, 4.4, Color(UiKit.INK, 0.75 * c.a)); draw_circle(p, 2.8, c)
	if not near: HudInk.text(self, p + Vector2(r + 26, 5), "TOO FAR", 14, Color(AIM, 0.8), &"mono", -1, 6)
	elif _learning > 0 and HudRadar.side_of(t.faction, s.faction) == HudRadar.Stance.HOSTILE: HudInk.text(self, p + Vector2(r + 14, 5), "SHOOT HERE", 15, c, &"mono", -1, 6)
	return on


# ------------------------------------------------------------------ cruise
func _cruise(s: Ship, at: Vector2) -> void:
	if _ring <= 0.0:
		return
	var r := lerpf(66.0, 48.0, _ring)
	var a := _ring
	var top := -PI * 0.5
	if s.cruise_locked():
		var left := s.cruise_locked_until - Ship.now()
		for k in 6: # a broken ring, slowly knitting itself together
			var f := TAU * k / 6.0
			HudInk.arc(self, at, r, f + 0.16, f + 0.24 + 0.8, Color(UiKit.INK, 0.45 * a), 7.0)
			HudInk.arc(self, at, r, f + 0.2, f + 0.2 + lerpf(0.8, 0.25, clampf(left / ShipFlight.DISRUPT_TIME, 0.0, 1.0)), Color(UiKit.BAD, a), 3.0)
		HudInk.text(self, at + Vector2(0, r + 24), "CRUISE JAMMED  %.0f s" % ceilf(maxf(left, 0.0)), 16, Color(HudInk.ALARM, a), &"mono", 0, 7)
	elif s.cruise == Ship.Cruise.CHARGING:
		HudInk.arc(self, at, r, 0.0, TAU, Color(UiKit.INK, 0.55 * a), 8.0)
		HudInk.arc(self, at, r, 0.0, TAU, Color(UiKit.GOLD, 0.22 * a), 3.0)
		HudInk.ring_glow(self, at, r, top, top + TAU * s.cruise_charge, Color(UiKit.GOLD, a), 4.0)
		var tip := at + Vector2.from_angle(top + TAU * s.cruise_charge) * r
		draw_circle(tip, 5.0, Color(1, 1, 1, a))
		HudInk.text(self, at + Vector2(0, r + 26), "CRUISE  %.1f s" % ((1.0 - s.cruise_charge) * Tuning.CRUISE_CHARGE_TIME), 16, Color(UiKit.GOLD, a), &"mono", 0)
	else:
		for k in 3:
			var f := top + TAU * k / 3.0
			HudInk.arc(self, at, r, f + 0.55, f + TAU / 3.0 - 0.55, Color(UiKit.GOLD, 0.55 * a), 2.0)


# ------------------------------------------------------------------ hits, both ways
func _hits(at: Vector2) -> void:
	if _kill > 0.0:
		var k := 1.0 - _kill / KILL_TIME
		var c := Color(UiKit.HOT, 1.0 - k * k)
		_cross(at, lerpf(14.0, 24.0, sqrt(k)), 16.0, c, 3.5)
		HudInk.arc(self, at, lerpf(18.0, 46.0, sqrt(k)), 0.0, TAU, Color(c, c.a * 0.7), 2.5)
	elif _hit > 0.0:
		var k := _hit / HIT_TIME
		_cross(at, lerpf(15.0, 9.0, k), 9.0, Color(1, 1, 1, k), 2.5)


func _cross(at: Vector2, r: float, length: float, c: Color, w: float) -> void:
	for k in 4:
		var d := Vector2.from_angle(TAU * (k + 0.5) / 4.0)
		draw_line(at + d * r, at + d * (r + length), Color(UiKit.INK, 0.5 * c.a), w + 3.0)
		draw_line(at + d * r, at + d * (r + length), c, w, true)


func _damage() -> void:
	for h: Array in _hurts:
		var k := 1.0 - float(h[1]) / HURT_TIME
		var a := hud.eye.bearing(h[0]).angle()
		var c := Color(UiKit.BAD, k * k * 0.95)
		var w := lerpf(5.0, 11.0, h[2])
		var r := hud.eye.size.y * 0.235 + (1.0 - k) * 10.0
		HudInk.arc(self, hud.eye.centre, r, a - 0.24, a + 0.24, Color(UiKit.INK, 0.5 * k), w + 5.0)
		HudInk.arc(self, hud.eye.centre, r, a - 0.22, a + 0.22, c, w)
		var d := Vector2.from_angle(a)
		draw_colored_polygon([hud.eye.centre + d * (r + 20.0), hud.eye.centre + d * (r + 7.0) + d.orthogonal() * 11.0, hud.eye.centre + d * (r + 7.0) - d.orthogonal() * 11.0], c)


func _incoming() -> void:
	if _missiles.is_empty():
		return
	var eye := hud.eye
	var beat := 0.5 + 0.5 * cos(_phase * TAU)
	for i in mini(_missiles.size(), 5):
		var m: Dictionary = _missiles[i]
		var u := urgency(m.eta)
		var c := UiKit.GOLD.lerp(UiKit.BAD, smoothstep(0.25, 0.7, u))
		var size_ := lerpf(9.0, 17.0, u) * (1.0 + 0.14 * beat * u)
		if eye.on_screen(m.pos, 40.0):
			var p := eye.at(m.pos)
			HudInk.icon(self, &"diamond", p, size_ + 6.0, c, 0.0, true)
			HudInk.badge(self, &"warn", p, size_ * 0.55, c)
			HudInk.text(self, p + Vector2(0, size_ + 24), HudInk.metres(m.distance), 17, c.lerp(Color.WHITE, 0.4), &"mono", 0, 7)
		else:
			var p := eye.rim(m.pos, -34.0)
			var d := eye.bearing(m.pos)
			var side := d.orthogonal() * size_
			for k in 1 + int(u * 2.6): # more chevrons the closer it is
				var q := p - d * (k * size_ * 0.95)
				var arrow := PackedVector2Array([q + side, q + d * size_, q - side, q + d * size_ * 0.35])
				var rim := arrow.duplicate(); rim.append(rim[0])
				draw_polyline(rim, Color(UiKit.INK, 0.75), 5.0, true)
				draw_colored_polygon(arrow, Color(c, 1.0 - k * 0.2))
			HudInk.text(self, p - d * (size_ * 3.4 + 18.0) + Vector2(0, 6), HudInk.metres(m.distance), 17, c.lerp(Color.WHITE, 0.4), &"mono", 0, 7)
	var first: Dictionary = _missiles[0]
	var u := urgency(first.eta)
	var c := UiKit.GOLD.lerp(UiKit.BAD, smoothstep(0.25, 0.7, u))
	var at := Vector2(eye.centre.x, eye.centre.y - 152.0)
	var words := "MISSILE" if _missiles.size() == 1 else "%d MISSILES" % _missiles.size()
	var line := "%s   %s" % [words, HudInk.metres(first.distance)]
	var big := int(lerpf(20.0, 27.0, u))
	var half := HudInk.width(line, big, &"title") * 0.5
	draw_colored_polygon(HudInk.slant(Rect2(at.x - half - 40, at.y - big - 3, half * 2 + 80, big + 15)), Color(UiKit.INK.lerp(UiKit.BAD.darkened(0.55), u * (0.55 + 0.45 * beat)), 0.82 * _warn))
	HudInk.icon(self, &"warn", at + Vector2(-half - 18, -big * 0.35), 9.0, c)
	HudInk.icon(self, &"warn", at + Vector2(half + 18, -big * 0.35), 9.0, c)
	HudInk.text(self, at, line, big, c.lerp(Color.WHITE, 0.25 + 0.5 * u), &"title", 0)
	var s := hud.ship()
	var wait := s.flare_ready_at - Ship.now()
	if s.flares_active():
		HudInk.text(self, at + Vector2(0, 32), "FLARES OUT", 16, UiKit.GOOD, &"mono", 0)
	elif wait <= 0.0:
		var w := HudInk.width("FLARE", 16, &"mono") + 40.0
		var kw := HudInk.key(self, at + Vector2(-w * 0.5, 34), Controls.key(&"ship_flare"), 16, UiKit.TEXT)
		HudInk.text(self, at + Vector2(-w * 0.5 + kw + 10, 34), "FLARE", 16, UiKit.TEXT, &"mono")
	else:
		HudInk.text(self, at + Vector2(0, 32), "FLARE IN %.0f s: TURN HARD" % ceilf(wait), 16, UiKit.TEXT, &"mono", 0)


## Gull wings: where the ship points right now.
class NoseMark extends HudWidget:
	func paint() -> void:
		HudInk.stroke(self, [Vector2(-17, 0), Vector2(-7, 0), Vector2(0, 7), Vector2(7, 0), Vector2(17, 0)], Color(UiKit.TEXT, 0.95), 2.0)


## The mouse: where the ship is being asked to point, and where the guns fire.
class CursorMark extends HudWidget:
	var _on := false
	var _armed := true
	var _free_look := false

	func show_state(on_target: bool, armed: bool, free_look: bool) -> void:
		_on = on_target; _armed = armed; _free_look = free_look
		changed([_on, _armed, _free_look])

	func paint() -> void:
		var c := UiKit.HOT if _on else (UiKit.COLD if _armed else UiKit.DIM)
		var r := 13.0 if _on else 16.0
		var ink := Color(UiKit.INK, 0.6)
		for k in 4:
			var a0 := TAU * k / 4.0 + 0.32
			HudInk.arc(self, Vector2.ZERO, r, a0, a0 + TAU / 4.0 - 0.64, ink, 5.0)
			HudInk.arc(self, Vector2.ZERO, r, a0, a0 + TAU / 4.0 - 0.64, c, 2.2)
			if _armed:
				var d := Vector2.from_angle(TAU * k / 4.0)
				var tip := d * (r + (9.0 if _on else 5.0))
				draw_line(d * (r - 2.0), tip, ink, 5.0)
				draw_line(d * (r - 2.0), tip, c, 2.2, true)
		draw_circle(Vector2.ZERO, 3.4, ink)
		draw_circle(Vector2.ZERO, 2.0, c)
		if _free_look:
			HudInk.text(self, Vector2(0, 40), "FREE LOOK", 14, UiKit.TEXT, &"mono", 0)
