class_name IslandCity
extends RefCounted
## Fills the land between the roads: buildings, street furniture, signs, lights and their collision.
## Collects instance data only; IslandBuilder turns the batches into MultiMeshes.

const CHUNK := 300.0
## Draw distance per piece; 0 = always visible and batched for the whole island.
const RANGE := {&"cone": 220.0, &"crate": 320.0, &"bench": 260.0, &"barrier": 420.0, &"traffic_light": 520.0, &"street_lamp": 700.0, &"container": 1300.0,
	&"tree_a": 600.0, &"tree_b": 3600.0, &"rock_a": 1000.0, &"rock_b": 1200.0, &"terminal_kiosk": 500.0, &"scrap_pile": 1000.0, &"stilt_house": 2600.0, &"silo": 0.0, &"crane": 0.0, &"radar_dish": 0.0,
	&"garage_building": 1800.0, &"police_station": 0.0, &"vault_building": 0.0, &"fortress_wall": 0.0, &"fortress_tower": 0.0, &"bridge_pylon": 0.0, &"gantry": 0.0}
const MODEL_RANGE := 600.0
const SHADE := {&"tower_a": Vector2(0.5, 0.86), &"tower_b": Vector2(0.6, 0.62), &"tower_c": Vector2(0.62, 0.95), &"factory_a": Vector2(0.7, 0.34)} ## share of width and height
const WIN_OFFICE := 0.0
const WIN_RIBBON := 1.0
const WIN_GLASS := 2.0
const WIN_PLANT := 3.0
const WIN_HOME := 4.0
const WIN_SLIT := 5.0
const BLANK := 6.0
const SHOP := 1
const CROWN := 2
const EDGE := 4
const ALT := 8

## Defaults for a district. kind: tower mid low shed factory house glass fort. Pairs are [min, max] in metres.
const STYLE := {kind = &"mid", w = [18.0, 30.0], d = [16.0, 26.0], h = [16.0, 40.0], gap = [0.5, 4.0], setback = 1.0, win = 0.0, lit = 0.42,
	tints = [Color(0.17, 0.17, 0.21), Color(0.21, 0.18, 0.2), Color(0.14, 0.17, 0.22)], neon = 0.3, shop = 0.6, sign = 0.5, models = [], fill = 0.7}

var plan: IslandPlan
var land: IslandLand
var net: RoadNet
var rng: RandomNumberGenerator
var batches := {}            ## key -> {piece or shape, buf, n, range}
var boxes: Array = []        ## [Transform3D of the centre, Vector3 size]
var rects: Array[Dictionary] = []
var glows: Array = []        ## [x, z, Color, radius]
var lamps := PackedVector3Array()
var lamp_cols := PackedColorArray()
var texts: Array = []        ## [String, Transform3D, height, Color]
var beams: Array = []        ## [Transform3D, Color, spin deg/s]
var lamp_color := Color(1.0, 0.78, 0.52)
var _rect_hash := {}
var _seed := 0.0


func _init(p: IslandPlan) -> void:
	plan = p; land = p.land; net = p.net
	rng = RandomNumberGenerator.new(); rng.seed = int(p.def.seed) * 7919


static func style(o: Dictionary) -> Dictionary: return STYLE.merged(o, true)


# ------------------------------------------------------------------ raw instances
func put(key: Variant, info: Dictionary, t: Transform3D, c: Color, custom: Color) -> void:
	var b: Dictionary = batches.get(key, {})
	if b.is_empty():
		b = info.duplicate(); b.buf = PackedFloat32Array(); b.n = 0
		batches[key] = b
	var x := t.basis.x; var y := t.basis.y; var z := t.basis.z; var o := t.origin
	b.buf.append_array(PackedFloat32Array([x.x, y.x, z.x, o.x, x.y, y.y, z.y, o.y, x.z, y.z, z.z, o.z, c.r, c.g, c.b, c.a, custom.r, custom.g, custom.b, custom.a]))
	b.n += 1


## Building part. off = centre of its base relative to t, y above the street; found = how far it reaches below.
func part(shape: StringName, t: Transform3D, off: Vector3, size: Vector3, tint: Color, win: float = BLANK, lit: float = 0.0, flags: int = 0, found: float = 0.0, far_only: bool = false) -> void:
	var b := Basis(t.basis.x * size.x, t.basis.y * (size.y + found), t.basis.z * size.z)
	var key: Variant = shape
	var info := {shape = shape, mat = &"building", range = 0.0}
	if far_only:
		key = [shape, _chunk(t.origin)]; info.begin = MODEL_RANGE; info.at = _chunk(t.origin)
	put(key, info, Transform3D(b, t * (off + Vector3.DOWN * found)), tint, Color(_seed, found - off.y, win + clampf(lit, 0.0, 0.97), flags))


func _chunk(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))


## A Blender model. White means "as painted"; its neon takes the island's key colour unless told otherwise.
func prop(n: StringName, t: Transform3D, tint: Color = Color.WHITE, solid: bool = false, neon: Color = plan.key) -> void:
	var rg: float = RANGE.get(n, 900.0)
	put([n, _chunk(t.origin)], {piece = n, mat = &"model", range = rg, at = _chunk(t.origin)}, t, IslandKit.pieces[n].tint if tint == Color.WHITE else tint, Color(rng.randf(), neon.r, neon.g, neon.b))
	if solid: solid_piece(n, t)


func solid_piece(n: StringName, t: Transform3D) -> void:
	var p: Dictionary = IslandKit.pieces[n]; var s: Vector3 = p.size
	if n in [&"tree_a", &"tree_b"]: # only the trunk stops a car
		boxes.append([t * Transform3D(Basis.IDENTITY, Vector3.UP * 1.5), Vector3(0.6, 3.0, 0.6)])
		return
	boxes.append([Transform3D(t.basis.orthonormalized(), t * (p.offset + Vector3.UP * s.y * 0.5)), s * t.basis.get_scale()])


func sign_box(t: Transform3D, size: Vector3, c: Color, lights: float = 9.0) -> void:
	put(&"sign", {shape = &"box", mat = &"sign", range = 0.0}, Transform3D(Basis(t.basis.x * size.x, t.basis.y * size.y, t.basis.z * size.z), t.origin), c, Color(rng.randf(), 0, 0, 0))
	if lights > 0.0: glow(t.origin, c, lights)


func glow(p: Vector3, c: Color, radius: float) -> void: glows.append([p.x, p.z, c, radius])


func beacon(p: Vector3, c: Color, size: float = 1.2, blink: float = 0.0) -> void:
	put(&"point", {shape = &"point", mat = &"points", range = 0.0}, Transform3D(Basis.IDENTITY, p), c, Color(blink, size, rng.randf(), 0))


func text(s: String, t: Transform3D, h: float, c: Color) -> void: texts.append([s, t, h, c])


func ground(x: float, z: float) -> float: return land.height_at(x, z)


func on_ground(x: float, z: float, yaw: float = 0.0, scale: float = 1.0, sink: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), Vector3(x, ground(x, z) - sink, z))


# ------------------------------------------------------------------ occupancy
func claim(rect: Dictionary) -> void:
	rects.append(rect)
	var i := rects.size() - 1
	var rr := Vector2(rect.w, rect.d).length() * 0.5
	for x in range(floori((rect.c.x - rr) / 48.0), floori((rect.c.x + rr) / 48.0) + 1):
		for z in range(floori((rect.c.y - rr) / 48.0), floori((rect.c.y + rr) / 48.0) + 1):
			var k := Vector2i(x, z)
			if not _rect_hash.has(k): _rect_hash[k] = PackedInt32Array()
			_rect_hash[k].append(i)


func is_free(rect: Dictionary, gap: float) -> bool:
	var rr := Vector2(rect.w, rect.d).length() * 0.5 + gap
	var seen := {}
	for x in range(floori((rect.c.x - rr) / 48.0), floori((rect.c.x + rr) / 48.0) + 1):
		for z in range(floori((rect.c.y - rr) / 48.0), floori((rect.c.y + rr) / 48.0) + 1):
			for i: int in _rect_hash.get(Vector2i(x, z), PackedInt32Array()):
				if seen.has(i): continue
				seen[i] = true
				if IslandSites.overlap(rect, rects[i], gap): return false
	return true


## Whole rectangle on land, off every road, on ground that is not too broken. Returns [lowest, highest] or [].
func fits(rect: Dictionary, margin: float, coast: float = 9.0, broken: float = 16.0) -> Array:
	var lo := 1e9; var hi := -1e9
	var nx := maxi(ceili(rect.w / 11.0), 2); var nz := maxi(ceili(rect.d / 11.0), 2)
	for i in nx + 1:
		for j in nz + 1:
			if i > 0 and i < nx and j > 0 and j < nz and (rect.w < 30.0 or rect.d < 30.0): continue
			var p: Vector2 = rect.c + rect.right * rect.w * (float(i) / nx - 0.5) + rect.back * rect.d * (float(j) / nz - 0.5)
			var near := land.clear_at(p.x, p.y)
			if near < margin - 7.1: return []
			if near < margin + 7.1 and net.clearance(p) < margin: return []
			if land.inside(p.x, p.y) < coast: return []
			var h := land.height_at(p.x, p.y)
			lo = minf(lo, h); hi = maxf(hi, h)
	return [] if hi - lo > broken else [lo, hi]


static func rect_at(c: Vector2, back: Vector2, w: float, d: float) -> Dictionary:
	return {c = c, back = back, right = Vector2(back.y, -back.x), w = w, d = d}


static func rect_xform(rc: Dictionary, y: float) -> Transform3D:
	var z := Vector3(rc.back.x, 0, rc.back.y)
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(rc.c.x, y, rc.c.y))


# ------------------------------------------------------------------ filling
func fill() -> void:
	for lot in plan.sites.lots:
		claim(lot)
		if lot.kind == &"pad": # nothing in front of the nose
			claim(rect_at(lot.front + lot.back * (lot.d + 30.0), lot.back, lot.w + 20.0, 60.0))
		dress(lot)
	for rc in plan.sites.keep_clear: claim(rc)
	for r in net.roads: _billboards(r)
	for r in net.roads:
		if r.opts.get("line", r.kind in [&"street", &"alley", &"highway"]) and not r.ghost:
			for sgn: float in [1.0, -1.0]: _line(r, sgn)
	_infill()
	for t in pylons: prop(&"bridge_pylon", t, Color.WHITE, false, plan.accent); for x: float in [-13.5, 13.5]: boxes.append([(t * Transform3D(Basis.IDENTITY, Vector3(x, 25.0, 0))).orthonormalized(), Vector3(2.4, 50.0 * t.basis.y.length(), 3.0)])
	for r in net.roads: _furnish(r)
	_junction_lights()


func _pick(st: Dictionary) -> Dictionary:
	var model: StringName = &""
	if not (st.models as Array).is_empty() and rng.randf() < float(st.get("model_share", 0.62)): model = st.models[rng.randi() % st.models.size()]
	var k := rng.randf(); var out := {model = model, scale = 1.0}
	out.w = lerpf(st.w[0], st.w[1], rng.randf()); out.d = lerpf(st.d[0], st.d[1], rng.randf()); out.h = lerpf(st.h[0], st.h[1], k * k)
	if model != &"":
		var s := IslandKit.size(model)
		out.scale = clampf(minf(out.w / s.x, out.d / s.z), 0.75, 1.35)
		out.w = s.x * out.scale; out.d = s.z * out.scale
		out.tall = clampf(out.h / s.y, 0.75, 1.5)
		out.h = s.y * out.tall
	return out


## Buildings shoulder to shoulder along one side of a road.
func _line(r: RoadNet.Road, sgn: float) -> void:
	var s := r.trim_a + 1.5; var end := r.length - r.trim_b - 1.5; var tries := 0
	while s < end - 7.0:
		var probe := r.point(minf(s + 9.0, end), sgn * (r.half() + 12.0))
		var st := plan.district(probe.x, probe.z)
		if st.is_empty() or r.mode_at(s + 5.0) != RoadNet.GROUND: s += 12.0; continue
		var pk := _pick(st)
		if s + pk.w > end:
			if tries < 2: tries += 1; continue
			break
		tries = 0
		var mid: float = s + pk.w * 0.5
		var back := r.side_at(mid) * sgn
		var placed := false
		for push: float in [0.0, 2.5, 6.0]:
			var c: Vector2 = r.at(mid) + back * (r.half() + float(st.setback) + push + pk.d * 0.5)
			var rc := rect_at(c, back, pk.w, pk.d)
			if not is_free(rc, 0.4): continue
			var g := fits(rc, 0.5)
			if g.is_empty(): continue
			erect(rc, pk, st, r.height_at(mid, sgn * r.half()) + RoadNet.KERB, g[0], g[1], true)
			placed = true
			break
		s += pk.w + lerpf(st.gap[0], st.gap[1], rng.randf()) if placed else 5.0


## Second and third rows behind the street fronts.
func _infill() -> void:
	const STEP := 27.0
	var half := -land.org
	for iz in range(int(-half / STEP), int(half / STEP) + 1):
		for ix in range(int(-half / STEP), int(half / STEP) + 1):
			var x := ix * STEP + rng.randf_range(-8, 8); var z := iz * STEP + rng.randf_range(-8, 8)
			var roll := rng.randf()
			if land.inside(x, z) < 22.0 or land.clear_at(x, z) < 12.0: continue
			var st := plan.district(x, z)
			if st.is_empty() or roll > float(st.fill): continue
			var pk := _pick(st)
			var near := net.beside(Vector2(x, z)) if land.clear_at(x, z) < IslandLand.REACH - 1.0 else {}
			var back := Vector2.from_angle(plan.yaw(x, z))
			if not near.is_empty():
				back = (near.road as RoadNet.Road).side_at(near.s) * (signf(near.u) if near.u != 0.0 else 1.0)
			for q in 2:
				var rc := rect_at(Vector2(x, z), back, pk.w, pk.d)
				if is_free(rc, 1.6):
					var g := fits(rc, 2.0, 14.0)
					if not g.is_empty():
						erect(rc, pk, st, g[1], g[0], g[1], false)
						break
				pk.w *= 0.7; pk.d *= 0.7
				if pk.model != &"": break


## Nothing may stand in the strip where cars from a long jump come down and brake.
func _in_run_out(rc: Dictionary) -> bool:
	for j in plan.jumps:
		if j.has("strip") and IslandSites.overlap(rc, j.strip): return true
	return false


## Runs a builder and throws away what it made. The random numbers are still drawn, so the rest of the city stays put.
func _discard(build: Callable) -> void:
	var keep := [batches, boxes, hard, glows, texts, beams]
	batches = {}; boxes = []; hard = MeshBuf.new(); glows = []; texts = []; beams = []
	build.call()
	batches = keep[0]; boxes = keep[1]; hard = keep[2]; glows = keep[3]; texts = keep[4]; beams = keep[5]


func erect(rc: Dictionary, pk: Dictionary, st: Dictionary, street: float, lo: float, hi: float, front: bool) -> void:
	if _in_run_out(rc): _discard(_erect.bind(rc, pk, st, street, lo, hi, front))
	else: _erect(rc, pk, st, street, lo, hi, front)


func _erect(rc: Dictionary, pk: Dictionary, st: Dictionary, street: float, lo: float, _hi: float, front: bool) -> void:
	claim(rc)
	_seed = rng.randf()
	var t := rect_xform(rc, street)
	var found: float = maxf(street - lo, 0.0) + 1.5
	boxes.append([t.translated_local(Vector3(0, (pk.h - found) * 0.5, 0)), Vector3(pk.w, pk.h + found, pk.d)])
	if pk.model != &"":
		var p: Dictionary = IslandKit.pieces[pk.model]
		var neon := plan.key if rng.randf() < 0.6 else plan.accent
		var m := Transform3D(Basis(t.basis.x * pk.scale, t.basis.y * pk.tall, t.basis.z * pk.scale), t * (-(p.offset as Vector3) * pk.scale))
		var tint: Color = (st.tints as Array)[rng.randi() % st.tints.size()]; tint = tint * rng.randf_range(0.85, 1.3); tint.a = 1.0
		var info := {piece = pk.model, mat = &"model", range = MODEL_RANGE, at = _chunk(t.origin)}
		# A plain box inside the walls throws the shadow, for 10 triangles instead of 2000 per cascade. It has to stay
		# within the narrowest tier, or it would shade the model's own walls.
		var fit: Vector2 = SHADE.get(pk.model, Vector2(0.84, 0.95)); info.proxy = true
		put([&"shade", _chunk(t.origin)], {shape = &"box", mat = &"building", range = MODEL_RANGE, shadow = true, at = _chunk(t.origin)}, t * Transform3D(Basis.from_scale(Vector3(pk.w * fit.x, pk.h * fit.y, pk.d * fit.x)), Vector3.ZERO), Color.WHITE, Color(0, 0, 0, 0))
		put([pk.model, _chunk(t.origin)], info, m, tint, Color(_seed, neon.r, neon.g, neon.b))
		part(&"box", t, Vector3.ZERO, Vector3(pk.w * 0.94, pk.h * 0.94, pk.d * 0.94), tint, st.win, st.lit, CROWN | (ALT if neon == plan.accent else 0) if pk.h > 30.0 else 0, found, true)
		part(&"box", t, Vector3(0, -0.02, 0), Vector3(pk.w * 0.98, 0.02, pk.d * 0.98), tint * 0.8, BLANK, 0.0, 0, found)
		if front: glow(t * Vector3(0, 0, -pk.d * 0.5 - 4.0), neon.lerp(Color(1, 0.75, 0.5), 0.5), clampf(pk.w * 0.6, 8.0, 16.0))
		if front and rng.randf() < float(st.sign): _blade(t, pk.w, pk.d, pk.h)
		return
	mass(t, pk.w, pk.d, pk.h, st, found, front)


## The procedural building itself: a few stacked shapes per kind.
func mass(t: Transform3D, w: float, d: float, h: float, st: Dictionary, found: float, front: bool) -> void:
	var tint: Color = (st.tints as Array)[rng.randi() % st.tints.size()]
	tint = tint * rng.randf_range(0.8, 1.2); tint.a = 1.0
	var lit: float = clampf(st.lit * rng.randf_range(0.6, 1.4), 0.03, 0.95); var win: float = st.win
	var shop := SHOP if front and rng.randf() < float(st.shop) else 0
	var alt := ALT if rng.randf() < 0.45 else 0
	var neon := rng.randf() < float(st.neon)
	var up := Vector3.UP
	match st.kind:
		&"tower":
			var ph := minf(rng.randf_range(8, 15), h * 0.3)
			part(&"box", t, Vector3.ZERO, Vector3(w, ph, d), tint * 0.9, win, lit, shop | (CROWN | alt if neon else 0), found)
			var sh: StringName = &"cut" if rng.randf() < 0.35 else &"box"
			var k := rng.randf_range(0.68, 0.86); var h1 := h * rng.randf_range(0.62, 0.86)
			var o := Vector3(w * (1.0 - k) * rng.randf_range(-0.3, 0.3), ph, d * (1.0 - k) * rng.randf_range(-0.3, 0.3))
			part(sh, t, o, Vector3(w * k, h1 - ph, d * k), tint, win, lit, (EDGE | alt) if neon and rng.randf() < 0.6 else 0)
			part(sh, t, Vector3(o.x, h1, o.z), Vector3(w * k * 0.72, h - h1, d * k * 0.72), tint * 1.08, win, lit, (CROWN | alt) if neon else 0)
			_roof(t.translated_local(Vector3(o.x, h, o.z)), w * k * 0.7, d * k * 0.7, tint)
			if h > 70.0:
				var mast := rng.randf_range(8, 22)
				part(&"round", t, Vector3(o.x, h, o.z), Vector3(0.7, mast, 0.7), tint * 0.6)
				beacon(t * Vector3(o.x, h + mast, o.z), Color(1, 0.16, 0.12), 1.4, 0.5)
		&"glass":
			var r0 := rng.randf(); var sh: StringName = &"round" if r0 < 0.3 else (&"cut" if r0 < 0.72 else &"box")
			var ph := rng.randf_range(6, 9)
			part(&"box", t, Vector3.ZERO, Vector3(w, ph, d), tint * 1.1, WIN_GLASS, 0.85, shop | CROWN | alt, found)
			var side := minf(w, d) * 0.86; var sz := Vector2(side, side) if sh == &"round" else Vector2(w * 0.84, d * 0.84)
			var levels := 1 + rng.randi() % 3; var y := ph
			for q in levels:
				var hh: float = (h - ph) * [[1.0], [0.62, 0.38], [0.45, 0.33, 0.22]][levels - 1][q]; var k: float = 1.0 - q * 0.2
				part(sh, t, up * y, Vector3(sz.x * k, hh, sz.y * k), tint, win, lit, (CROWN | alt) | (EDGE if neon and sh != &"round" else 0))
				y += hh
			if rng.randf() < 0.5:
				part(&"cone", t, up * h, Vector3(3.0, h * 0.16, 3.0), Color(0.6, 0.62, 0.68)); beacon(t * Vector3(0, h * 1.17, 0), Color(1, 0.2, 0.16), 1.6, 0.4)
			else: _roof(t.translated_local(up * h), sz.x * 0.5, sz.y * 0.5, tint)
		&"shed":
			part(&"box", t, Vector3.ZERO, Vector3(w, h, d), tint, WIN_PLANT, lit, 0, found)
			part(&"gable", t, up * h, Vector3(w + 0.8, h * 0.28, d + 0.8), tint * 0.8)
			if front: # loading doors
				for i in maxi(int(w / 11.0), 1):
					var x := (i - (maxi(int(w / 11.0), 1) - 1) * 0.5) * 11.0
					var open := rng.randf() < 0.45
					var up_by := rng.randf_range(1.6, 3.4) if open else 0.0 # a roller door, left part way up
					hard_box(t, Vector3(x, 0.1 + up_by, -d * 0.5 - 0.05), Vector3(6.0, 5.0 - up_by, 0.2), Color(tint.r * 0.55, tint.g * 0.55, tint.b * 0.55))
					if open: hard_box(t, Vector3(x, 0.1, -d * 0.5 - 0.03), Vector3(6.0, up_by, 0.1), RoadMesher.glow(Color(1, 0.56, 0.22), 0.26))
					if open: glow(t * Vector3(x, 0, -d * 0.5 - 4.0), Color(1, 0.7, 0.4), 12.0)
		&"factory":
			part(&"box", t, Vector3.ZERO, Vector3(w, h, d), tint, WIN_PLANT, lit, (CROWN | alt) if neon else 0, found)
			for i in 3: part(&"gable", t, Vector3(0, h, d * (i - 1) / 3.0), Vector3(w, h * 0.2, d / 3.0), tint * 0.75)
			part(&"box", t, Vector3(w * 0.3, h, d * 0.25), Vector3(w * 0.3, h * 0.45, d * 0.3), tint * 0.9, WIN_PLANT, lit)
			if rng.randf() < 0.6: stack(t * Vector3(-w * 0.3, 0, d * 0.3), h * rng.randf_range(2.0, 3.2), 2.6)
		&"house":
			part(&"box", t, Vector3.ZERO, Vector3(w, h, d), tint, WIN_HOME, lit, shop, found)
			part(&"gable", t, up * h, Vector3(w + 1.4, w * 0.24 + 1.4, d + 1.6), Color(st.get("roof", Color(0.12, 0.07, 0.08))))
			if rng.randf() < 0.5: part(&"box", t, Vector3(w * 0.28, h, d * 0.2), Vector3(1.1, w * 0.24 + 2.8, 1.1), tint * 0.7)
		&"fort":
			part(&"box", t, Vector3.ZERO, Vector3(w, h, d), tint, WIN_SLIT, lit, (CROWN | alt) if neon else 0, found)
			part(&"box", t, Vector3.ZERO, Vector3(w + 1.6, 2.4, d + 1.6), tint * 0.8, BLANK, 0.0, 0, found)
			if h > 14.0: part(&"cut", t, up * h, Vector3(w * 0.5, h * 0.3, d * 0.5), tint * 1.1, WIN_SLIT, lit)
			_roof(t.translated_local(up * h), w * 0.9, d * 0.9, tint)
		_:
			var two := h > 14.0 and rng.randf() < 0.55
			var h1 := h * (rng.randf_range(0.6, 0.82) if two else 1.0)
			part(&"box", t, Vector3.ZERO, Vector3(w, h1, d), tint, win, lit, shop | ((CROWN | alt) if neon else 0), found)
			if two: part(&"box", t, Vector3(w * rng.randf_range(-0.12, 0.12), h1, d * 0.12), Vector3(w * 0.72, h - h1, d * 0.72), tint * 1.1, win, lit, (CROWN | alt) if neon and rng.randf() < 0.5 else 0)
			_roof(t.translated_local(up * h), w * 0.66, d * 0.66, tint)
	if shop:
		var c: Color = [plan.key, plan.accent, Color(1, 0.72, 0.42)][rng.randi() % 3]
		glow(t * Vector3(0, 0, -d * 0.5 - 4.0), c, clampf(w * 0.6, 8.0, 18.0))
	if front and rng.randf() < float(st.sign): _blade(t, w, d, h)
	if front and h > 8.0 and h < 60.0 and w > 13.0 and st.kind in [&"mid", &"low", &"factory", &"shed"] and rng.randf() < float(st.sign) * 0.4:
		var k := clampf(w * 0.7 / 12.9, 0.8, 1.5)
		prop(&"neon_sign_c", (t * Transform3D(Basis.IDENTITY, Vector3(0, h - 0.1, -d * 0.3))).scaled_local(Vector3.ONE * k), Color.WHITE, false, plan.accent if rng.randf() < 0.5 else plan.key)


func _blade(t: Transform3D, w: float, d: float, h: float) -> void:
	var c := plan.key if rng.randf() < 0.55 else plan.accent
	if rng.randf() < 0.12: c = Color(1.0, 0.75, 0.3)
	var sx := 1.0 if rng.randf() < 0.5 else -1.0
	if h > 9.0:
		var l := clampf(h * rng.randf_range(0.25, 0.5), 4.0, 22.0); var bw := rng.randf_range(1.5, 2.4)
		var b := Transform3D(t.basis * Basis(Vector3.UP, PI * 0.5), t * Vector3(sx * (w * 0.5 - 1.0), minf(5.6, h - l), -d * 0.5 - bw * 0.5 - 0.15))
		sign_box(b, Vector3(bw, l, 0.36), c, 11.0)
	if rng.randf() < 0.6:
		sign_box(t.translated_local(Vector3(-sx * w * 0.16, minf(5.4, h - 2.0), -d * 0.5 - 0.22)), Vector3(w * rng.randf_range(0.35, 0.6), rng.randf_range(1.2, 2.2), 0.3), c, 9.0)


func _roof(t: Transform3D, w: float, d: float, tint: Color) -> void:
	for i in 1 + rng.randi() % 3:
		var s := Vector3(rng.randf_range(2, 5), rng.randf_range(1.4, 3.6), rng.randf_range(2, 5))
		part(&"box", t, Vector3(rng.randf_range(-0.36, 0.36) * w, 0, rng.randf_range(-0.36, 0.36) * d), s, tint * 0.7)


## Chimney with a red-lit rim.
func stack(p: Vector3, h: float, r: float) -> void:
	var t := Transform3D(Basis.IDENTITY, p)
	part(&"cone", t, Vector3.ZERO, Vector3(r * 2.4, h, r * 2.4), Color(0.2, 0.17, 0.17), BLANK, 0.0, 0, 3.0)
	part(&"round", t, Vector3.UP * (h - 1.0), Vector3(r * 1.75, 1.6, r * 1.75), Color(0.1, 0.08, 0.08), BLANK, 0.0, CROWN)
	beacon(p + Vector3.UP * (h + 1.0), Color(1, 0.2, 0.1), 1.5, 0.45)
	boxes.append([Transform3D(Basis.IDENTITY, p + Vector3.UP * h * 0.5), Vector3(r * 2.0, h, r * 2.0)])


var pylons: Array[Transform3D] = [] ## from the road mesher
var hard: MeshBuf ## vertex-coloured one-off geometry, shared with the road mesher
func hard_box(t: Transform3D, off: Vector3, size: Vector3, c: Color) -> void: hard.box(t.translated_local(off), size, c)


# ------------------------------------------------------------------ gameplay places
func dress(lot: Dictionary) -> void:
	var t := IslandSites.xform(lot) # at the focus, -Z toward the road
	var w: float = lot.w; var back: float = lot.d - lot.focus
	var warm := Color(1.0, 0.74, 0.45); var k := plan.key; var a := plan.accent
	_seed = rng.randf()
	match lot.kind:
		&"pad":
			for i in 20:
				var q := t * (Basis(Vector3.UP, TAU * i / 20.0) * Vector3(0, 0, 21.5))
				hard.box(Transform3D(Basis.IDENTITY, q), Vector3(0.5, 0.16, 0.5), RoadMesher.glow(k if i % 2 else a, 0.8))
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var c := t * Vector3(x * (w * 0.5 - 1.5), 0, z * 25.0)
					hard.box(Transform3D(Basis.IDENTITY, c), Vector3(0.8, 3.2, 0.8), Color(0.16, 0.16, 0.2)); hard.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * 3.2), Vector3(0.6, 0.6, 0.6), RoadMesher.glow(a, 0.9))
					beacon(c + Vector3.UP * 3.6, a, 1.3, 0.8 if z > 0.0 else 0.0)
			glow(t.origin, k, 26.0)
			var hut := t.translated_local(Vector3(w * 0.5 - 7.0, 0, -29.0))
			block(hut, 9.0, 8.0, 4.4, Color(0.2, 0.2, 0.24), WIN_RIBBON, 0.9, CROWN)
			for i in 3: prop(&"crate", t.translated_local(Vector3(-w * 0.5 + 4.0 + i * 1.5, 0, -27.0 + (i % 2) * 1.4)), Color.WHITE, true)
		&"garage":
			_landmark(&"garage_building", lot, t, k)
			for i in 3: prop(&"cone", t.translated_local(Vector3(-w * 0.42, 0, -4.0 + i * 3.0)))
			glow(t.origin, warm, 15.0); glow(t.origin, k, 12.0)
		&"police":
			_landmark(&"police_station", lot, t, Color(0.16, 0.34, 1.0))
			glow(t.origin, Color(0.25, 0.45, 1.0), 24.0)
		&"vault":
			var m := _landmark(&"vault_building", lot, t, a)
			text(plan.vault_name(), m * Transform3D(Basis.IDENTITY, Vector3(0, 27.0, -9.2)), 2.4, a)
			glow(t.origin, Color(1, 0.8, 0.45), 20.0)
		&"jobs":
			var d := 13.0; var bt := t.translated_local(Vector3(0, 0, back - d * 0.5 - 0.5))
			block(bt, w - 3.0, d, 8.5, Color(0.2, 0.13, 0.17), WIN_HOME, 0.8, SHOP | CROWN)
			sign_box(bt.translated_local(Vector3(0, 8.7, -d * 0.36)), Vector3(9.0, 3.2, 0.4), k)
			glow(t.origin, k, 14.0)
		&"terminal":
			prop(&"terminal_kiosk", t.translated_local(Vector3(0, 0, 2.6)), Color.WHITE, true)
			for x: float in [-1.0, 1.0]: hard.box(t.translated_local(Vector3(x * 3.4, 0, 3.4)), Vector3(0.35, 4.2, 0.35), RoadMesher.glow(a, 0.6))
			hard.box(t.translated_local(Vector3(0, 4.2, 3.4)), Vector3(7.2, 0.3, 0.5), RoadMesher.glow(a, 0.6))
			glow(t.origin, a, 11.0)
		&"stash":
			var c := Color(0.42, 0.16, 0.12) if rng.randf() < 0.5 else Color(0.14, 0.27, 0.34)
			prop(&"container", t.translated_local(Vector3(-4.4, 0, 1.0)), c, true)
			prop(&"container", Transform3D(t.basis * Basis(Vector3.UP, PI * 0.5), t * Vector3(0.6, 0, 5.0)), c.lightened(0.12), true)
			for q: Array in [[3.4, 2.4], [3.6, 1.0], [2.2, 2.8]]: prop(&"crate", t.translated_local(Vector3(q[0], 0, q[1])), Color.WHITE, true)
			hard.box(t.translated_local(Vector3(4.6, 0, 3.4)), Vector3(0.2, 2.6, 0.2), Color(0.1, 0.1, 0.1)); hard.box(t.translated_local(Vector3(4.6, 2.6, 3.0)), Vector3(0.3, 0.2, 0.8), RoadMesher.glow(warm, 0.85))
			glow(t.origin, warm, 8.0)
		&"hideout": # a roof to disappear under
			var y := 5.4; var tint := Color(0.13, 0.12, 0.15)
			for x: float in [-1.0, 1.0]:
				hard_box(t, Vector3(x * (w * 0.5 - 1.0), -0.5, 1.0), Vector3(0.8, y + 0.5, back * 2.0 - 4.0), tint)
				boxes.append([t.translated_local(Vector3(x * (w * 0.5 - 1.0), y * 0.5, 1.0)), Vector3(0.8, y, back * 2.0 - 4.0)])
			hard_box(t, Vector3(0, -0.5, back - 1.0), Vector3(w - 2.0, y + 0.5, 0.8), tint); boxes.append([t.translated_local(Vector3(0, y * 0.5, back - 1.0)), Vector3(w - 2.0, y, 0.8)])
			hard.box(t.translated_local(Vector3(0, y, 0.8)), Vector3(w, 0.7, back * 2.0 - 2.4), tint.lightened(0.05), Vector2.ZERO, true)
			boxes.append([t.translated_local(Vector3(0, y + 0.35, 0.8)), Vector3(w, 0.7, back * 2.0 - 2.4)])
			for x: float in [-0.25, 0.25]: hard.box(t.translated_local(Vector3(x * w, y - 0.18, 2.0)), Vector3(0.25, 0.12, 8.0), RoadMesher.glow(a, 0.5), Vector2.ZERO, true)
			hard.box(t.translated_local(Vector3(0, y + 0.1, -back + 1.9)), Vector3(w * 0.7, 0.3, 0.2), RoadMesher.glow(k, 0.45))
			prop(&"crate", t.translated_local(Vector3(w * 0.36, 0, back - 3.0)), Color.WHITE, true); prop(&"crate", t.translated_local(Vector3(w * 0.36, 1.1, back - 3.1)), Color.WHITE)
			glow(t.origin, a, 9.0)
		&"truck_depot":
			_landmark(&"warehouse_b", lot, t, a)
			for i in 4: prop(&"container", Transform3D(t.basis, t * Vector3(-w * 0.5 + 3.0 + i * 3.0, 0, 5.0)), [Color(0.5, 0.18, 0.1), Color(0.14, 0.3, 0.42), Color(0.45, 0.36, 0.12), Color(0.2, 0.3, 0.2)][i], true)
			glow(t.origin, warm, 24.0)
		&"race_start":
			for x: float in [-1.0, 1.0]: hard.box(t.translated_local(Vector3(x * w * 0.42, 0, 3.6)), Vector3(0.4, 5.6, 0.4), Color(0.1, 0.1, 0.13))
			sign_box(t.translated_local(Vector3(0, 3.4, 3.6)), Vector3(w * 0.84, 2.2, 0.3), a, 12.0)
			for i in 10: hard.box(t.translated_local(Vector3((i - 4.5) * w * 0.084, 5.6, 3.6)), Vector3(w * 0.084, 0.6, 0.42), RoadMesher.glow(Color(1, 1, 1), 0.35) if i % 2 else Color(0.03, 0.03, 0.03))


## One of the big models at the back of its lot, scaled to fit.
func _landmark(n: StringName, lot: Dictionary, t: Transform3D, neon: Color) -> Transform3D:
	var p: Dictionary = IslandKit.pieces[n]; var s: Vector3 = p.size; var room: float = lot.d - lot.focus - 4.0
	var k := clampf(minf((lot.w - 2.0) / s.x, room / s.z), 0.5, 1.4)
	var m := Transform3D(t.basis.scaled_local(Vector3.ONE * k), t * (Vector3(0, 0, lot.d - lot.focus - s.z * k * 0.5 - 0.5) - (p.offset as Vector3) * k))
	prop(n, m, Color.WHITE, true, neon)
	return m


## A plain building with collision, for landmarks.
func block(t: Transform3D, w: float, d: float, h: float, tint: Color, win: float = BLANK, lit: float = 0.0, flags: int = 0, found: float = 2.0, shape: StringName = &"box") -> void:
	part(shape, t, Vector3.ZERO, Vector3(w, h, d), tint, win, lit, flags, found)
	boxes.append([t.translated_local(Vector3(0, (h - found) * 0.5, 0)), Vector3(w, h + found, d)])
	claim({c = Vector2(t.origin.x, t.origin.z), right = Vector2(t.basis.x.x, t.basis.x.z), back = Vector2(t.basis.z.x, t.basis.z.z), w = w, d = d})


## Advertising beside the fast roads, angled at oncoming traffic, wherever there is room.
func _billboards(r: RoadNet.Road) -> void:
	if r.ghost or r.width < 18.0 or r.opts.get("gantry", true) == false or not plan.billboards: return
	var s := r.trim_a + rng.randf_range(20.0, 90.0)
	while s < r.length - r.trim_b - 16.0:
		var n: StringName = &"billboard_a" if rng.randf() < 0.6 else &"billboard_b"; var size := IslandKit.size(n)
		var out := r.half() + 2.5 + size.x * 0.5; var sgn := 1.0 if rng.randf() < 0.5 else -1.0 # seen by whoever drives on that side
		if r.mode_at(s) == RoadNet.GROUND:
			var back := r.forward(s) * sgn; var side := r.side_at(s); var c := r.at(s) + side * out * sgn
			var yaw := Vector2(back.x, back.z).rotated(0.3).normalized(); var rc := rect_at(c, yaw, size.x, size.z)
			if is_free(rc, 1.0) and not fits(rc, 0.6).is_empty():
				claim(rc)
				var neon := plan.key if rng.randf() < 0.5 else plan.accent; var t := rect_xform(rc, ground(c.x, c.y) - 0.3)
				prop(n, t, Color.WHITE, false, neon); boxes.append([t.translated_local(Vector3.UP * 3.0), Vector3(2.2 if n == &"billboard_a" else 5.0, 6.0, 2.0)])
				glow(t * Vector3(0, 0, -6), neon, 16.0)
		s += rng.randf_range(150.0, 280.0)


# ------------------------------------------------------------------ street furniture
func _furnish(r: RoadNet.Road) -> void:
	if r.ghost: return
	var gap: float = r.opts.get("lamps", {&"highway": 46.0, &"bridge": 40.0, &"street": 36.0, &"alley": 58.0, &"dirt": 0.0}[r.kind])
	if gap <= 0.0: return
	var s := r.trim_a + 5.0; var side := 1.0 if r.id % 2 else -1.0
	while s < r.length - r.trim_b - 3.0:
		if r.mode_at(s) != RoadNet.BORE:
			var u := side * (r.half() - (0.5 if r.kind in [&"highway", &"bridge"] else 0.9))
			var p := r.point(s, u, RoadNet.KERB); var sd := r.side_at(s) * side
			var blocked := false
			for lot in plan.sites.lots: # keep driveways open
				if lot.road == r and lot.sgn == side and absf(float(lot.s) - s) < lot.w * 0.5: blocked = true
			if not blocked:
				var z := Vector3(sd.x, 0, sd.y)
				var t := Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), p)
				prop(&"street_lamp", t)
				var head := t * Vector3(0, 8.7, -3.4)
				lamps.append(head); lamp_cols.append(lamp_color)
				beacon(head, lamp_color, 1.1)
				glow(head, lamp_color, 17.0)
		s += gap; side = -side
	if r.kind == &"highway" and r.length > 170.0 and r.opts.get("gantry", true):
		var m := r.length * 0.5
		if r.mode_at(m) != RoadNet.BORE:
			if _in_run_out({c = r.at(m), right = r.side_at(m), back = r.side_at(m).orthogonal(), w = r.half() * 2.0, d = 3.0}): _discard(gantry.bind(r, m))
			else: gantry(r, m)
	if r.kind == &"street" and r.walk > 2.0 and r.width >= 13.0:
		var at := r.trim_a + 16.0
		while at < r.length - r.trim_b - 8.0:
			var p := r.point(at, -side * (r.half() + 8.0)); var st := plan.district(p.x, p.z)
			if r.mode_at(at) == RoadNet.GROUND and rng.randf() < float(st.get("sign", 0.0)) * 0.45:
				var z := r.forward(at) * -side; z.y = 0.0; z = z.normalized(); var q := r.point(at, -side * (r.half() - 0.5), RoadNet.KERB); var free := true
				for lot in plan.sites.lots: free = free and not (lot.road == r and lot.sgn == -side and absf(float(lot.s) - at) < lot.w * 0.5 + 3.0)
				if free: prop(&"neon_sign_a" if rng.randf() < 0.55 else &"neon_sign_b", Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z).scaled_local(Vector3.ONE * 0.62), q), Color.WHITE, false, plan.key if rng.randf() < 0.5 else plan.accent); glow(q, plan.key, 9.0)
			at += 24.0
	if r.kind == &"street" and rng.randf() < 0.3 and r.length > 80.0: # roadworks and clutter to smash through
		var m := r.length * rng.randf_range(0.35, 0.65); var u := (r.width * 0.5 - 1.2) * side
		if r.mode_at(m) == RoadNet.GROUND:
			for i in 5: prop(&"cone", Transform3D(Basis.IDENTITY, r.point(m + i * 2.6, u - side * i * 0.25)))


func gantry(r: RoadNet.Road, s: float) -> void:
	var f := r.forward(s); f.y = 0.0
	var b := Basis.looking_at(f); var u := r.half() - 0.3; var y := 7.2
	for sgn: float in [-1.0, 1.0]: hard.box(Transform3D(b, r.point(s, u * sgn, -0.5)), Vector3(0.7, y + 1.4, 0.7), Color(0.16, 0.16, 0.2))
	var c := r.point(s, 0.0, y)
	hard.box(Transform3D(b, c), Vector3(u * 2.0, 0.7, 0.8), Color(0.16, 0.16, 0.2), Vector2.ZERO, true)
	sign_box(Transform3D(b, c + b.x * u * 0.5 + b.z * 0.6 - Vector3.UP * 0.6), Vector3(u * 0.8, 2.4, 0.25), plan.accent, 12.0)
	sign_box(Transform3D(b, c - b.x * u * 0.5 - b.z * 0.6 - Vector3.UP * 0.6), Vector3(u * 0.8, 2.4, 0.25), plan.key, 12.0)


func _junction_lights() -> void:
	for nd in net.nodes:
		if nd.arms.size() < 3: continue
		var wide := 0
		for arm: Array in nd.arms:
			if net.roads[arm[0]].kind == &"street" and net.roads[arm[0]].width >= 14.0: wide += 1
		if wide < 3 or not plan.traffic_lights: continue
		for arm: Array in nd.arms:
			var r := net.roads[arm[0]]
			if r.kind == &"alley" or r.ghost: continue
			var s: float = r.length - r.trim_b + 0.5 if arm[1] else r.trim_a - 0.5
			var sgn := 1.0 if arm[1] else -1.0 # right-hand side for traffic coming in
			var u := sgn * (r.half() - 0.8)
			var z := r.forward(s) * sgn; z.y = 0.0; z = z.normalized() # the way traffic comes in; the arm reaches out over it
			prop(&"traffic_light", Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), r.point(s, u, RoadNet.KERB)))


## Scatter: count tries of a prop over land that passes `where(x, z) -> bool`.
func scatter(n: StringName, count: int, where: Callable, scales: Array, tints: Array, solid: bool = false, clear: float = 3.0) -> void:
	var half := -land.org
	for i in count:
		var x := rng.randf_range(-half, half); var z := rng.randf_range(-half, half); var k := rng.randf_range(scales[0], scales[1]); var yaw := rng.randf() * TAU
		var c: Color = tints[rng.randi() % tints.size()]
		var s := IslandKit.size(n) * k; var foot := 1.0 if n in [&"tree_a", &"tree_b"] else maxf(s.x, s.z)
		if land.inside(x, z) < 8.0 or land.clear_at(x, z) < clear + foot * 0.7 or not where.call(x, z): continue
		if not is_free({c = Vector2(x, z), right = Vector2.RIGHT, back = Vector2.DOWN, w = foot, d = foot}, 0.5): continue
		prop(n, on_ground(x, z, yaw, k, 0.15), c, solid)


# ------------------------------------------------------------------ output
## Top-down picture of the light at street level; square root encoded, see island_common.gdshaderinc.
func glow_image(px: int, half: float) -> Image:
	var acc := PackedFloat32Array(); acc.resize(px * px * 3)
	var m := px / (half * 2.0)
	for g: Array in glows:
		var cx: float = (g[0] + half) * m; var cy: float = (g[1] + half) * m; var rr: float = maxf(g[3] * m, 1.2); var c: Color = g[2]
		var i2 := 1.0 / (rr * rr)
		for y in range(maxi(int(cy - rr), 0), mini(int(cy + rr) + 1, px - 1) + 1):
			for x in range(maxi(int(cx - rr), 0), mini(int(cx + rr) + 1, px - 1) + 1):
				var dx := x + 0.5 - cx; var dy := y + 0.5 - cy
				var f := 1.0 - (dx * dx + dy * dy) * i2
				if f <= 0.0: continue
				f *= f * 0.8
				var i := (y * px + x) * 3
				acc[i] += c.r * f; acc[i + 1] += c.g * f; acc[i + 2] += c.b * f
	var out := PackedByteArray(); out.resize(acc.size())
	for i in acc.size():
		var v := acc[i]
		if v > 0.0: out[i] = mini(int(sqrt(v * 0.25) * 255.0), 255)
	return Image.create_from_data(px, px, false, Image.FORMAT_RGB8, out)
