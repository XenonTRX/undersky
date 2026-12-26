class_name HudInk
## The HUD's drawing vocabulary: leaning dark glass, slanted meters, neon lines, small icons. Everything on the HUD is
## made of these, so it reads as one instrument and matches the comm window. All sizes are canvas units (900 tall).

const LEAN := 0.10                ## sideways per unit of height, same angle as the comm window
const SHADE := Color(0.035, 0.024, 0.075, 0.80)
## Alarm red for words and arrows over the open sky, which is itself pink and orange.
const ALARM := Color("ff8a90")
const TRACK := Color(0.72, 0.66, 0.95, 0.20)

## Icons in a -1..1 box. Each entry is a list of polygons; "line" ones are stroked instead of filled.
const ICONS := {
	&"diamond": [[0, -1, 0.72, 0, 0, 1, -0.72, 0]],
	&"square": [[-0.7, -0.7, 0.7, -0.7, 0.7, 0.7, -0.7, 0.7]],
	&"up": [[0, -0.9, 0.85, 0.7, 0, 0.3, -0.85, 0.7]],
	&"bolt": [[0.25, -1, -0.6, 0.15, -0.05, 0.15, -0.25, 1, 0.6, -0.2, 0.05, -0.2]],
	&"shield": [[0, -1, 0.8, -0.65, 0.8, 0.1, 0.45, 0.65, 0, 1, -0.45, 0.65, -0.8, 0.1, -0.8, -0.65]],
	&"hull": [[-0.95, -0.35, -0.35, -0.8, 0.35, -0.8, 0.95, -0.35, 0.95, 0.45, 0.35, 0.85, -0.35, 0.85, -0.95, 0.45]],
	&"ship": [[0, -1, 0.22, -0.15, 1, 0.45, 1, 0.7, 0.25, 0.5, 0.2, 0.9, -0.2, 0.9, -0.25, 0.5, -1, 0.7, -1, 0.45, -0.22, -0.15]],
	&"car": [[-0.5, -1, 0.5, -1, 0.62, -0.5, 0.62, 0.85, 0.45, 1, -0.45, 1, -0.62, 0.85, -0.62, -0.5]],
	&"star": [[0, -1, 0.25, -0.34, 0.95, -0.31, 0.4, 0.13, 0.59, 0.81, 0, 0.42, -0.59, 0.81, -0.4, 0.13, -0.95, -0.31, -0.25, -0.34]],
	&"warn": [[0, -0.95, 1, 0.8, -1, 0.8]],
	&"island": [[-1, -0.75, 1, -0.75, 1, -0.4, -1, -0.4], [-0.72, -0.15, 0.72, -0.15, 0, 0.9]],
	&"crate": [[-0.8, -0.8, 0.8, -0.8, 0.8, -0.2, -0.8, -0.2], [-0.8, 0, 0.8, 0, 0.8, 0.8, -0.8, 0.8]],
	&"flag": [[-0.7, -1, -0.45, -1, -0.45, 1, -0.7, 1], [-0.35, -0.95, 0.85, -0.55, -0.35, -0.05]],
	&"fist": [[-0.8, -0.5, 0.5, -0.5, 0.95, 0, 0.5, 0.5, -0.8, 0.5]],
	&"cross": [[-0.95, -0.6, -0.6, -0.95, 0, -0.35, 0.6, -0.95, 0.95, -0.6, 0.35, 0, 0.95, 0.6, 0.6, 0.95, 0, 0.35, -0.6, 0.95, -0.95, 0.6, -0.35, 0]],
	&"clock": [[0, -1, 0.7, -0.7, 1, 0, 0.7, 0.7, 0, 1, -0.7, 0.7, -1, 0, -0.7, -0.7]],
	&"home": [[0, -0.95, 1, 0, 0.7, 0, 0.7, 0.85, -0.7, 0.85, -0.7, 0, -1, 0]],
	&"tick": [[-0.95, 0.05, -0.6, -0.3, -0.2, 0.1, 0.6, -0.75, 0.95, -0.4, -0.2, 0.8]],
	&"coin": [[0, -0.95, 0.67, -0.67, 0.95, 0, 0.67, 0.67, 0, 0.95, -0.67, 0.67, -0.95, 0, -0.67, -0.67]],
}
static var _icons := {}
static var _solid := {}            ## id -> ArrayMesh, so icons are not triangulated again on every repaint


# ------------------------------------------------------------------ text
static func width(s: String, size: int, style: StringName = &"body") -> float:
	return UiKit.font(style).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## at is on the baseline. align: -1 starts there, 0 centres, 1 ends there. halo > 0 keeps it legible over open sky.
static func text(ci: CanvasItem, at: Vector2, s: String, size: int, color: Color, style: StringName = &"body", align: int = -1, halo: int = 5) -> float:
	var f := UiKit.font(style)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x = roundf(at.x - w * (align + 1) * 0.5)
	at.y = roundf(at.y)
	if halo > 0:
		ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, halo, Color(UiKit.INK, 0.85 * color.a))
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w


## Shortens s with an ellipsis until it fits.
static func fit(s: String, size: int, room: float, style: StringName = &"body") -> String:
	if width(s, size, style) <= room:
		return s
	while s.length() > 1 and width(s + "…", size, style) > room:
		s = s.left(-1)
	return s.strip_edges() + "…"


# ------------------------------------------------------------------ surfaces
## Dark glass with a lit edge and one cut corner. flip puts the lit edge on the right, for panels on that side.
static func plate(ci: CanvasItem, r: Rect2, accent: Color, alpha: float = 1.0, flip: bool = false, cut: float = 14.0) -> void:
	var p := r.position; var w := r.size.x; var h := r.size.y; var k := h * LEAN
	cut = minf(cut, h * 0.5)
	var dense := Color(SHADE, SHADE.a * alpha); var thin := Color(SHADE, SHADE.a * 0.86 * alpha)
	var poly: PackedVector2Array; var cols: PackedColorArray
	if flip:
		poly = [p + Vector2(k, 0), p + Vector2(w + k, 0), p + Vector2(w, h), p + Vector2(cut, h), p + Vector2(cut * LEAN, h - cut)]
		cols = [thin, dense, dense, thin, thin]
	else:
		poly = [p + Vector2(k, 0), p + Vector2(w + k, 0), p + Vector2(w + cut * LEAN, h - cut), p + Vector2(w - cut, h), p + Vector2(0, h)]
		cols = [dense, thin, thin, thin, dense]
	ci.draw_polygon(poly, cols)
	var edge := PackedVector2Array([poly[1], poly[2]] if flip else [poly[4], poly[0]])
	glow(ci, edge, Color(accent, 0.95 * alpha), 2.5)
	var a := 3 if flip else 2; var b := 4 if flip else 3
	ci.draw_line(poly[a], poly[b], Color(accent, 0.7 * alpha), 2.0, true)


static func glow(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float) -> void:
	ci.draw_polyline(pts, Color(c, c.a * 0.10), w * 5.0, true)
	ci.draw_polyline(pts, Color(c, c.a * 0.22), w * 2.6, true)
	ci.draw_polyline(pts, c, w, true)


static func slant(r: Rect2) -> PackedVector2Array:
	var k := r.size.y * LEAN * 2.6
	return [r.position + Vector2(k, 0), r.position + Vector2(r.size.x + k, 0), r.end, r.position + Vector2(0, r.size.y)]


## A leaning meter: track, the amount just lost (ghost), the amount left with a hot leading edge.
static func bar(ci: CanvasItem, r: Rect2, v: float, c: Color, ghost: float = 0.0, notches: int = 0) -> void:
	v = clampf(v, 0.0, 1.0)
	ci.draw_colored_polygon(slant(r.grow(2.0)), Color(UiKit.INK, 0.72 * c.a))
	ci.draw_colored_polygon(slant(r), Color(TRACK, TRACK.a * c.a))
	if ghost > v + 0.002:
		ci.draw_colored_polygon(slant(Rect2(r.position, Vector2(r.size.x * minf(ghost, 1.0), r.size.y))), Color(1, 1, 1, 0.6 * c.a))
	if v > 0.002:
		var f := slant(Rect2(r.position, Vector2(maxf(r.size.x * v, 1.0), r.size.y)))
		var deep := Color(c.darkened(0.35), c.a)
		ci.draw_polygon(f, PackedColorArray([deep, c, c, deep]))
		if v < 0.998:
			ci.draw_line(f[1], f[2], Color(c.lerp(Color.WHITE, 0.7), c.a), 2.0, true)
	for i in range(1, notches):
		var x := r.position.x + r.size.x * i / notches
		ci.draw_line(Vector2(x + r.size.y * LEAN * 2.6, r.position.y), Vector2(x, r.end.y), Color(UiKit.INK, 0.6 * c.a), 1.5)


## Lines with a dark twin underneath, for anything drawn straight onto the world.
static func stroke(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float) -> void:
	ci.draw_polyline(pts, Color(UiKit.INK, 0.62 * c.a), w + 3.4, true)
	ci.draw_polyline(pts, c, w, true)


## Diagonal warning hatch inside r.
static func hatch(ci: CanvasItem, r: Rect2, c: Color, step: float = 9.0, w: float = 2.0) -> void:
	var lines := PackedVector2Array()
	var d := r.size.x
	var y := r.position.y - d
	while y < r.end.y:
		var a := Vector2(r.position.x, y + d); var b := Vector2(r.end.x, y)
		if a.y > r.end.y: a = Vector2(a.x + (a.y - r.end.y), r.end.y)
		if b.y < r.position.y: b = Vector2(b.x - (r.position.y - b.y), r.position.y)
		if a.x < b.x:
			lines.append(a); lines.append(b)
		y += step
	if not lines.is_empty():
		ci.draw_multiline(lines, c, w)


# ------------------------------------------------------------------ small things
static func icon(ci: CanvasItem, id: StringName, at: Vector2, r: float, c: Color, angle: float = 0.0, outline: bool = false) -> void:
	if not _icons.has(id):
		_bake(id)
	var t := Transform2D(angle, Vector2(r, r), 0.0, at)
	if not outline:
		ci.draw_mesh(_solid[id], null, t, c)
		return
	for p: PackedVector2Array in _icons[id]:
		var q := t * p
		q.append(q[0])
		ci.draw_polyline(q, c, 1.6, true)


static func _bake(id: StringName) -> void:
	var polys: Array[PackedVector2Array] = []
	var verts := PackedVector2Array()
	var index := PackedInt32Array()
	for flat: Array in ICONS[id]:
		var p := PackedVector2Array()
		for i in range(0, flat.size(), 2): p.append(Vector2(flat[i], flat[i + 1]))
		polys.append(p)
		for i in Geometry2D.triangulate_polygon(p): index.append(verts.size() + i)
		verts.append_array(p)
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = verts
	parts[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_icons[id] = polys
	_solid[id] = mesh


## Icon on a dark twin of itself, for use over the open world.
static func badge(ci: CanvasItem, id: StringName, at: Vector2, r: float, c: Color, angle: float = 0.0) -> void:
	icon(ci, id, at, r + 3.0, Color(UiKit.INK, 0.75 * c.a), angle)
	icon(ci, id, at, r, c, angle)


## A key cap. Returns how wide it was. at is the left end of the text baseline it sits on.
static func key(ci: CanvasItem, at: Vector2, name: String, size: int = 16, c: Color = UiKit.TEXT, ratio: float = -1.0) -> float:
	var w := maxf(width(name, size, &"mono") + 16.0, size + 12.0)
	var r := Rect2(at.x, at.y - size - 3.0, w, size + 10.0)
	var line := PackedVector2Array([r.position + Vector2(4, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - 4), Vector2(r.end.x - 4, r.end.y), Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y + 4)])
	ci.draw_colored_polygon(line, Color(c, 0.16 * c.a))
	if ratio >= 0.0:
		ci.draw_rect(Rect2(r.position.x, r.end.y - r.size.y * ratio, w, r.size.y * ratio), Color(c, 0.45 * c.a))
	line.append(line[0])
	ci.draw_polyline(line, Color(c, 0.9 * c.a), 1.5, true)
	text(ci, Vector2(r.position.x + w * 0.5, at.y), name, size, c, &"mono", 0, 0)
	return w


static func arc(ci: CanvasItem, at: Vector2, r: float, from: float, to: float, c: Color, w: float) -> void:
	if absf(to - from) > 0.005:
		ci.draw_arc(at, r, from, to, maxi(int(absf(to - from) * r / 7.0), 3), c, w, true)


static func ring_glow(ci: CanvasItem, at: Vector2, r: float, from: float, to: float, c: Color, w: float) -> void:
	arc(ci, at, r, from, to, Color(c, c.a * 0.16), w * 3.4)
	arc(ci, at, r, from, to, c, w)


# ------------------------------------------------------------------ words
static func metres(d: float) -> String:
	return "%d m" % int(d) if d < 1000.0 else "%.1f km" % (d / 1000.0)


static func clock(t: float) -> String:
	t = maxf(t, 0.0)
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


static func lap_time(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]: return "TH"
	return ["TH", "ST", "ND", "RD", "TH", "TH", "TH", "TH", "TH", "TH"][n % 10]
