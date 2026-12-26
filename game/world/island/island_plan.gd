class_name IslandPlan
extends RefCounted
## What makes one island itself: its coast, its hills, its roads, its districts and landmarks.
## Subclasses in plans/ override the hooks; IslandBuilder calls them in the order they are listed here.
## Everything is island-local, y = 0 at Db.ISLANDS[id].pos. Only rng may be used for chance.

var def: Dictionary
var key: Color
var accent: Color
var r: float
var rng := RandomNumberGenerator.new()
var land := IslandLand.new()
var net := RoadNet.new()
var sites: IslandSites
var noise := FastNoiseLite.new()
var traffic_lights := true
var look := {}               ## shader parameters that differ from the defaults
var extra := {}              ## name -> MeshBuf of special surfaces (water, slag), not solid
var extra_mat := {}          ## name -> material key
var jumps: Array[Dictionary] = [] ## {t: Transform3D at the run-up, lip: Vector3, dir: Vector3, gap: float}


func setup(d: Dictionary) -> void:
	def = d; key = d.key; accent = d.accent; r = d.radius
	rng.seed = d.seed
	noise.seed = d.seed; noise.frequency = 0.004; noise.fractal_octaves = 3
	sites = IslandSites.new(net, land)


# ---- hooks
func shape() -> void: land.mass(Vector2.ZERO, r, 0.0, 420.0, def.seed)
func height(_x: float, _z: float) -> float: return 0.0
func roads() -> void: pass
func places() -> void: pass
## Colour of open ground. slope is 0 flat .. 1 vertical, d metres to the nearest road or lot.
func ground(_x: float, _z: float, _h: float, _slope: float, _d: float) -> Color: return Color(0.1, 0.1, 0.13)
## What gets built around a spot; see IslandCity.STYLE for the fields. {} = leave it open.
func district(_x: float, _z: float) -> Dictionary: return {}
## Direction (radians) buildings away from any road turn their backs to.
func yaw(_x: float, _z: float) -> float: return PI * 0.5
func vault_name() -> String: return "PAWN & LOAN"
func landmarks(_city: IslandCity, _m: RoadMesher) -> void: pass


## Colours and proportions of concrete, metal and rails before the road mesh is made.
func style_roads(_m: RoadMesher) -> void: pass
## Rocks drifting around the coast.
func strays(b: IslandBuilder) -> void: ring_of_rocks(b, 12, 18.0, 62.0)


func ring_of_rocks(b: IslandBuilder, count: int, r0: float, r1: float) -> void:
	var g := RandomNumberGenerator.new(); g.seed = int(def.seed) * 31
	for i in count:
		var a := TAU * (i + g.randf_range(-0.35, 0.35)) / count
		var rr := lerpf(r0, r1, pow(g.randf(), 2.0))
		var d := land.masses[0].radius(a) + rr + g.randf_range(50.0, 230.0)
		var clear := true
		for lot in sites.lots: # keep the approach to the pads open
			if lot.kind == &"pad" and absf(angle_difference((lot.c as Vector2).angle(), a)) < 0.2: clear = false
		if clear: b.islet(Vector2.from_angle(a) * d, g.randf_range(-170.0, 45.0), rr, rr * g.randf_range(2.2, 4.5), int(def.seed) + 500 + i)


# ---- helpers for heights
static func dome(x: float, z: float, cx: float, cz: float, rad: float, h: float) -> float:
	var d2 := ((x - cx) * (x - cx) + (z - cz) * (z - cz)) / (rad * rad)
	return h * (1.0 - d2) * (1.0 - d2) if d2 < 1.0 else 0.0


## Flat steps with soft risers: size = height of one step, flat = share of it that stays level.
static func terrace(h: float, size: float, flat: float) -> float:
	var f := h / size; var i := floorf(f)
	return (i + smoothstep(flat, 1.0, f - i)) * size


static func polar(rad: float, deg: float) -> Vector2: return Vector2.from_angle(deg_to_rad(deg)) * rad


## Requests several places of one kind.
func want(kind: StringName, spots: Array, opts: Dictionary = {}) -> void:
	for s: Vector2 in spots: sites.place(kind, s, opts)


## A dead-end approach that ends in a launch lip `up` metres above its start. from = node, to = lip position.
func jump_road(from: int, bend: Array, lip: Vector2, up: float, width: float, gap: float, kind: StringName = &"dirt", opts: Dictionary = {}) -> void:
	var base := net.nodes[from]
	var h: float = (base.h if not is_nan(base.h) else height(base.p.x, base.p.y)) + up
	var end := net.node(lip.x, lip.y, h)
	var items: Array = [from]; items.append_array(bend); items.append(end)
	var o := {ghost = true, curl = 2.4, rail = &"none", lift = 3.0}
	o.merge(opts, true)
	var made := net.path(items, kind, width, o)
	jumps.append({road = made[-1], gap = gap})
