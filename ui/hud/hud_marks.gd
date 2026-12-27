class_name HudMarks
extends HudWidget
## Labels pinned to things in the world: the objective, contacts, islands, danger clouds, crewmates, your ship.
## What is off screen gets a pointer on an oval round the centre, never at the far edges where nobody looks.

const ISLAND_HIDE := 750.0        ## m beyond the coast at which an island no longer needs a label
const CLOUD_SHOW := 4500.0
const ARROWS := 6

var _used: Array[Rect2] = []
## Brackets of one frame, drawn together: with a dozen ships about, one call each was most of the HUD's cost.
var _lines := PackedVector2Array()
var _tints := PackedColorArray()
var _shades := PackedColorArray()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func tick(_delta: float) -> void: queue_redraw()


func paint() -> void:
	var v := hud.vehicle()
	if v == null:
		return
	_used.clear()
	_lines.clear(); _tints.clear(); _shades.clear()
	_waypoint(v)
	_objective(v)
	if hud.flying:
		_contacts(v)
		_islands(v)
		_clouds(v)
	elif hud.driving:
		_street(v)
	_crew(v)
	if not _lines.is_empty():
		draw_multiline_colors(_lines, _shades, 5.4)
		draw_multiline_colors(_lines, _tints, 2.0)


# ------------------------------------------------------------------ objective
func _objective(v: Node3D) -> void:
	if hud.objective_at == null:
		return
	var pos: Vector3 = hud.objective_at
	var d := pos.distance_to(v.global_position)
	var far_isle: Dictionary = Db.ISLANDS.get(hud.objective_island, {}) if hud.flying else {}
	var isle_says_it: bool = not far_isle.is_empty() and v.global_position.distance_to(far_isle.pos) - float(far_isle.radius) > ISLAND_HIDE
	if hud.driving: pos.y += 4.0
	var c := UiKit.GOLD
	var mine := hud.driving and is_instance_valid(hud.player().ship) and pos.distance_squared_to(hud.player().ship.global_position) < 900.0
	var words := ("SHIP  ·  " if mine else "") + HudInk.metres(d)
	if isle_says_it and hud.eye.on_screen(far_isle.pos + Vector3(0, 150, 0), 60.0):
		return # the island's own label turns gold instead
	if hud.eye.on_screen(pos, 50.0):
		var p := hud.eye.at(pos)
		if hud.driving: # stand it on the spot
			draw_line(p + Vector2(0, 15), p + Vector2(0, 40), Color(c, 0.55), 2.0, true)
		HudInk.icon(self, &"diamond", p, 19.0, Color(UiKit.INK, 0.6))
		HudInk.icon(self, &"diamond", p, 15.0, c, 0.0, true)
		HudInk.icon(self, &"diamond", p, 7.0, c)
		_label(p + Vector2(0, -24), words, "", c, 16)
	else:
		var p := hud.eye.rim(pos, 26.0)
		_arrow(p, hud.eye.bearing(pos), 15.0, c)
		HudInk.text(self, p - hud.eye.bearing(pos) * 46.0 + Vector2(0, 6), words, 16, c, &"mono", 0, 6)


## The place the player picked on the map.
func _waypoint(v: Node3D) -> void:
	if not MapMenu.has_waypoint() or hud.racing:
		return
	var pos := MapMenu.waypoint
	if hud.objective_at != null and pos.distance_squared_to(hud.objective_at) < 900.0:
		return # the objective's own marker says it
	var d := pos.distance_to(v.global_position)
	if hud.driving: pos.y += 4.0
	var c := UiKit.COLD
	if hud.eye.on_screen(pos, 50.0):
		var p := hud.eye.at(pos)
		HudInk.icon(self, &"diamond", p, 15.0, Color(UiKit.INK, 0.6))
		HudInk.icon(self, &"diamond", p, 11.0, c, 0.0, true)
		_label(p + Vector2(0, -20), MapMenu.waypoint_name, HudInk.metres(d), c, 15)
	else:
		var p := hud.eye.rim(pos, 10.0)
		_arrow(p, hud.eye.bearing(pos), 11.0, c)
		HudInk.text(self, p - hud.eye.bearing(pos) * 36.0 + Vector2(0, 5), HudInk.metres(d), 15, c, &"mono", 0, 6)


# ------------------------------------------------------------------ ships
func _contacts(v: Node3D) -> void:
	var here := v.global_position
	var aim := hud.target()
	var arrows := 0
	for c: HudRadar.Contact in hud.radar.contacts:
		if c.node == aim and HudRadar.alive(c.node): # first, so its label gets the room
			_contact(c, here, true)
			break
	for c: HudRadar.Contact in hud.radar.contacts:
		if c.node != aim and HudRadar.alive(c.node):
			if _contact(c, here, false, arrows < ARROWS): arrows += 1


## True if it was off screen and got an arrow.
func _contact(c: HudRadar.Contact, here: Vector3, locked: bool, may_point: bool = true) -> bool:
	var pos := c.node.get_global_transform_interpolated().origin
	var col := HudRadar.side_color(c.side)
	var d := pos.distance_to(here)
	if hud.eye.on_screen(pos, 16.0):
		if c.side == HudRadar.Stance.FRIEND and not locked:
			return false # _crew names them
		var p := hud.eye.at(pos)
		var length := 6.0 if c.side == HudRadar.Stance.LOOT else float(c.node.stats.get("length", 12.0))
		var r := clampf(length * hud.eye.focal / maxf(d, 1.0) * 0.5, 15.0, 120.0)
		if locked:
			_lock(p, r + 9.0, col, c, d)
			return false
		_corners(p, r + 3.0, Color(col, 0.95 if c.side == HudRadar.Stance.HOSTILE else 0.6), 7.0)
		HudInk.badge(self, HudRadar.side_icon(c.side), p + Vector2(0, -r - 13), 5.0, col)
		var tag := Rect2(p.x - 26.0, p.y + r + 6.0, 52.0, 18.0)
		if (c.side != HudRadar.Stance.NEUTRAL or d < 900.0) and _free(tag):
			_used.append(tag)
			HudInk.text(self, p + Vector2(0, r + 21), HudInk.metres(d), 15, HudRadar.sky_color(c.side), &"mono", 0, 6)
		return false
	if not locked and (c.side != HudRadar.Stance.HOSTILE or not may_point):
		return false
	var p := hud.eye.rim(pos)
	var dir := hud.eye.bearing(pos)
	if not locked:
		_arrow(p, dir, 9.0, col, true)
		return true
	p.y = minf(p.y, hud.eye.size.y - 232.0) # clear of the prompt and the gauges
	# The one being hunted: chevrons running the way to turn, its name and how far it is.
	var run := fmod(Time.get_ticks_msec() / 1000.0 * 1.5, 1.0)
	var side := dir.orthogonal()
	for k in 3:
		var at := p - dir * (22.0 + 15.0 * k)
		var lit := 0.35 + 0.65 * maxf(1.0 - absf(run * 3.0 - float(2 - k)), 0.0)
		var v := PackedVector2Array([at + side * 13.0 - dir * 6.0, at + dir * 5.0, at - side * 13.0 - dir * 6.0])
		draw_polyline(v, Color(UiKit.INK, 0.7 * lit), 8.0); draw_polyline(v, Color(col, lit), 3.6, true)
	_arrow(p, dir, 21.0, col)
	var name_w := HudInk.width(c.name, 16)
	var text := p - dir * (78.0 + absf(dir.x) * name_w * 0.5)
	HudInk.text(self, text + Vector2(0, -2), c.name, 16, UiKit.TEXT, &"body", 0, 6)
	HudInk.text(self, text + Vector2(0, 17), HudInk.metres(d), 17, HudRadar.sky_color(c.side), &"mono", 0, 6)
	return true


func _free(r: Rect2) -> bool:
	for u in _used:
		if u.intersects(r): return false
	return true


func _lock(p: Vector2, r: float, col: Color, c: HudRadar.Contact, d: float) -> void:
	_corners(p, r, col, 15.0)
	_used.append(Rect2(p - Vector2(r, r + 26.0), Vector2(r * 2.0, r * 2.0 + 52.0)))
	var hull: float = c.node.hull_ratio() if c.node.has_method(&"hull_ratio") else 1.0
	var shield: float = c.node.shield_ratio() if c.node.has_method(&"shield_ratio") else 0.0
	var w := clampf(r * 1.4, 56.0, 120.0)
	var y := p.y - r - 16.0
	if not c.node is Pickup: HudInk.bar(self, Rect2(p.x - w * 0.5, y, w, 5), hull, UiKit.GOOD.lerp(UiKit.BAD, 1.0 - hull))
	if shield > 0.0 or (c.node is Ship and float(c.node.stats.get("shield", 0.0)) > 0.0):
		HudInk.bar(self, Rect2(p.x - w * 0.5 + 1.0, y - 9.0, w, 5), shield, UiKit.COLD)
	HudInk.text(self, Vector2(p.x, p.y + r + 22), HudInk.metres(d), 17, HudRadar.sky_color(c.side), &"mono", 0, 7)


func _corners(p: Vector2, r: float, c: Color, length: float) -> void:
	length = minf(length, r * 0.8)
	p = p.round()
	var x := Vector2(r, 0); var y := Vector2(0, r)
	var dx := Vector2(length, 0); var dy := Vector2(0, length)
	var e := Vector2(1, 0) # overlap, so the corner has no notch
	var a := p - x - y; var b := p + x - y; var g := p + x + y; var h := p - x + y
	_lines.append_array([a - e, a + dx, a, a + dy, b + e, b - dx, b, b + dy, g + e, g - dx, g, g - dy, h - e, h + dx, h, h - dy])
	var shade := Color(UiKit.INK, 0.6 * c.a)
	for i in 8:
		_tints.append(c); _shades.append(shade)


func _arrow(p: Vector2, d: Vector2, r: float, c: Color, hollow: bool = false) -> void:
	var s := d.orthogonal() * r * 0.85
	var pts := PackedVector2Array([p + d * r, p + s - d * r * 0.5, p - d * r * 0.1, p - s - d * r * 0.5])
	var under := PackedVector2Array([p + d * (r + 5.0), p + s * 1.35 - d * (r * 0.5 + 4.0), p - s * 1.35 - d * (r * 0.5 + 4.0)])
	draw_colored_polygon(under, Color(UiKit.INK, 0.55 * c.a))
	if hollow:
		pts.append(pts[0])
		draw_polyline(pts, c, 2.0, true)
	else:
		draw_colored_polygon(pts, c)


# ------------------------------------------------------------------ places
func _islands(v: Node3D) -> void:
	var here := v.global_position
	var sp: float = v.speed()
	for id: StringName in Db.ISLANDS:
		var def: Dictionary = Db.ISLANDS[id]
		var top: Vector3 = def.pos + Vector3(0, 150, 0)
		var d := maxf(here.distance_to(def.pos) - float(def.radius), 0.0)
		if d < ISLAND_HIDE:
			continue
		var aimed: bool = hud.objective_island == id
		if not hud.eye.on_screen(top, 60.0):
			continue
		var p := hud.eye.at(top)
		var near := 1.0 - smoothstep(0.10, 0.42, hud.eye.off_axis(top)) # speak up only where the pilot is looking
		if hud.radar.hostiles > 0: near *= 0.0 # not now
		if aimed: near = 1.0
		var col: Color = UiKit.GOLD if aimed else (def.key as Color).lerp(Color.WHITE, 0.35)
		var a := lerpf(0.55, 1.0, near)
		HudInk.badge(self, &"island", p, 8.0, Color(col, a))
		var under := HudInk.metres(d)
		if near > 0.3 and sp > 15.0:
			under += "  ·  " + HudInk.clock(d / sp)
		_label(p + Vector2(0, -32 if near > 0.3 else -16), String(def.name).to_upper() if near > 0.3 else "", under, Color(UiKit.GOLD.lerp(Color.WHITE, 0.2) if aimed else UiKit.TEXT, a), 15)


func _clouds(v: Node3D) -> void:
	for id: StringName in Db.CLOUDS:
		var def: Dictionary = Db.CLOUDS[id]
		var d := v.global_position.distance_to(def.pos) - float(def.radius)
		if d < 60.0 or d > CLOUD_SHOW:
			continue
		var pos: Vector3 = def.pos
		if not hud.eye.on_screen(pos, 60.0):
			continue
		var near := 1.0 - smoothstep(0.12, 0.45, hud.eye.off_axis(pos))
		var hot := 1.0 - smoothstep(400.0, 1400.0, d)
		if maxf(near, hot) < 0.05:
			continue
		var c := UiKit.GOLD.lerp(UiKit.BAD, hot)
		var p := hud.eye.at(pos)
		var a := maxf(near, hot)
		HudInk.badge(self, &"warn", p, 9.0 + 3.0 * hot, Color(c, a))
		HudInk.text(self, p + Vector2(0, 6), "!", 14, Color(UiKit.INK, a), &"mono", 0, 0)
		_label(p + Vector2(0, -32), String(def.name).to_upper(), "DANGER  ·  " + HudInk.metres(d), Color(c, a), 15)


# ------------------------------------------------------------------ on the street
func _street(v: Node3D) -> void:
	var p := hud.player()
	if p.ship and is_instance_valid(p.ship):
		var pos := p.ship.global_position + Vector3.UP * 7.0
		var d := pos.distance_to(v.global_position)
		var aimed: bool = hud.objective_at != null and pos.distance_squared_to(hud.objective_at) < 900.0 # then that marker says it
		if d > 45.0 and d < 350.0 and not aimed and not hud.racing and hud.eye.on_screen(pos, 50.0):
			var q := hud.eye.at(pos)
			HudInk.badge(self, &"ship", q, 10.0, UiKit.COLD)
			_label(q + Vector2(0, -18), "", "SHIP  ·  " + HudInk.metres(d), UiKit.COLD, 15)
	var next: Variant = Races.state.get("next_pos") if Races.running() else null
	if next is Vector3:
		var pos: Vector3 = next + Vector3.UP * 5.0
		var d := pos.distance_to(v.global_position)
		if hud.eye.on_screen(pos, 50.0):
			var q := hud.eye.at(pos)
			HudInk.badge(self, &"flag", q, 13.0, UiKit.GOLD)
			_label(q + Vector2(0, -24), "", HudInk.metres(d), UiKit.GOLD, 16)
		else:
			_arrow(hud.eye.rim(pos, 26.0), hud.eye.bearing(pos), 16.0, UiKit.GOLD)
	for c: HudRadar.Contact in hud.radar.contacts:
		if c.node == hud.target() and HudRadar.alive(c.node):
			var pos := c.node.get_global_transform_interpolated().origin + Vector3.UP * 0.8
			if hud.eye.on_screen(pos, 16.0):
				var d := pos.distance_to(v.global_position)
				var r := clampf(5.0 * hud.eye.focal / maxf(d, 1.0) * 0.5, 15.0, 110.0)
				var q := hud.eye.at(pos)
				var col := HudRadar.side_color(c.side)
				_corners(q, r, col, 13.0)
				if c.node.has_method(&"armor_ratio"):
					var k: float = c.node.armor_ratio()
					HudInk.bar(self, Rect2(q.x - 34, q.y - r - 14, 68, 5), k, UiKit.GOOD.lerp(UiKit.BAD, 1.0 - k))
				HudInk.text(self, q + Vector2(0, r + 20), HudInk.metres(d), 15, col, &"mono", 0)


func _crew(v: Node3D) -> void:
	for m: Dictionary in hud.crew:
		var n: Variant = m.node # may have been freed since the last look round
		if not is_instance_valid(n) or not n.visible:
			continue
		var pos: Vector3 = n.get_global_transform_interpolated().origin + Vector3.UP * (3.0 if n is Car else 5.0)
		var d := pos.distance_to(v.global_position)
		var c: Color = (m.color as Color).lerp(Color.WHITE, 0.35)
		if hud.eye.on_screen(pos, 30.0):
			var p := hud.eye.at(pos)
			HudInk.badge(self, &"up", p + Vector2(0, -8), 7.0, c, PI)
			_label(p + Vector2(0, -36), m.name, HudInk.metres(d), c, 15)
		else:
			var p := hud.eye.rim(pos, 10.0)
			_arrow(p, hud.eye.bearing(pos), 9.0, c)
			HudInk.text(self, p - hud.eye.bearing(pos) * 26.0 + Vector2(0, 5), String(m.name).left(3).to_upper(), 14, c, &"mono", 0)


## One or two centred lines ending at at. Slides up out of the way of labels already placed this frame.
func _label(at: Vector2, title: String, under: String, c: Color, size_: int) -> void:
	var w := maxf(HudInk.width(title, size_), HudInk.width(under, size_, &"mono")) + 8.0
	var h := (size_ + 4.0) * (int(title != "") + int(under != ""))
	var r := Rect2(at.x - w * 0.5, at.y - h + 4.0 + (size_ + 3.0 if title != "" and under != "" else 0.0), w, h)
	for i in 4:
		var bumped := false
		for u in _used:
			if u.intersects(r):
				r.position.y = u.position.y - r.size.y - 2.0
				bumped = true
		if not bumped: break
	_used.append(r)
	var y := r.position.y + size_
	if title != "":
		HudInk.text(self, Vector2(at.x, y), title, size_, c, &"body", 0)
		y += size_ + 4.0
	if under != "":
		HudInk.text(self, Vector2(at.x, y), under, size_ if title == "" else size_ - 1, Color(c, c.a * 0.92), &"mono", 0)
