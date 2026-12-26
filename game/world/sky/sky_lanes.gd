class_name SkyLanes
extends Node3D
## The trade routes: straight lines between islands, marked by pairs of lantern beacons whose light runs
## down the lane. Purely visual, but AI traffic, missions and the map can use the static queries.
## No lane goes through a danger cloud (tests/unit/test_sky.gd checks).

const LANES: Array = [
	[&"halcyon", &"cinder"], [&"halcyon", &"vantage"], [&"halcyon", &"mirrorlake"], [&"halcyon", &"palisade"],
	[&"halcyon", &"tumbledown"], [&"mirrorlake", &"vantage"], [&"mirrorlake", &"cinder"], [&"vantage", &"palisade"],
]
const SPACING := 620.0      ## metres between beacon pairs
const HALF_WIDTH := 75.0    ## beacons stand this far either side of the centre line
const END_GAP := 420.0      ## lanes stop this far outside an island's rim
const LIFT := 110.0         ## ...and this far above its streets


## The two ends of lane i in world space.
static func ends(i: int) -> Array[Vector3]:
	var a: Dictionary = Db.ISLANDS[LANES[i][0]]; var b: Dictionary = Db.ISLANDS[LANES[i][1]]
	var pa: Vector3 = a.pos + Vector3.UP * LIFT; var pb: Vector3 = b.pos + Vector3.UP * LIFT
	var flat := Vector3(pb.x - pa.x, 0, pb.z - pa.z)
	var d := flat.length()
	return [pa.lerp(pb, (float(a.radius) + END_GAP) / d), pb.lerp(pa, (float(b.radius) + END_GAP) / d)]


## {lane, pos (closest point on it), dir (towards the lane's second island), dist}
static func nearest(pos: Vector3) -> Dictionary:
	var best := {lane = -1, pos = Vector3.ZERO, dir = Vector3.FORWARD, dist = INF}
	for i in LANES.size():
		var e := ends(i)
		var p := Geometry3D.get_closest_point_to_segment(pos, e[0], e[1])
		var d := p.distance_to(pos)
		if d < best.dist:
			best = {lane = i, pos = p, dir = e[0].direction_to(e[1]), dist = d}
	return best


func _ready() -> void:
	var spots: Array[Transform3D] = []
	var side: Array[int] = []
	var phase: Array[float] = []
	for i in LANES.size():
		var e := ends(i)
		var n := maxi(int(e[0].distance_to(e[1]) / SPACING), 1)
		var fwd := e[0].direction_to(e[1])
		var right := fwd.cross(Vector3.UP).normalized()
		for k in n + 1:
			var c := e[0].lerp(e[1], float(k) / n)
			for s: int in [-1, 1]:
				spots.append(Transform3D(Basis.looking_at(Vector3(fwd.x, 0, fwd.z)).scaled(Vector3.ONE * 1.25), c + right * HALF_WIDTH * s))
				side.append(s)
				phase.append(k * 0.09 + i * 0.37)
	var body := MultiMesh.new()
	body.transform_format = MultiMesh.TRANSFORM_3D
	body.use_custom_data = true
	body.mesh = SkyMeshes.find("beacon", "beacon")
	body.instance_count = spots.size()
	var lamp := MultiMesh.new()
	lamp.transform_format = MultiMesh.TRANSFORM_3D
	lamp.use_colors = true
	lamp.use_custom_data = true
	lamp.mesh = SkyMeshes.quad()
	lamp.instance_count = spots.size()
	for i in spots.size():
		body.set_instance_transform(i, spots[i])
		body.set_instance_custom_data(i, Color(phase[i], 1.0, 0.0 if side[i] < 0 else 1.0))
		lamp.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i].origin))
		lamp.set_instance_color(i, Color(0.25, 0.95, 1.0) if side[i] < 0 else Color(1.0, 0.36, 0.72))
		lamp.set_instance_custom_data(i, Color(phase[i], 0.42, 1.0))
	var m1 := SkyMeshes.rock_material()
	m1.set_shader_parameter(&"rock_col", Color(0.42, 0.30, 0.24))
	m1.set_shader_parameter(&"dark_col", Color(0.20, 0.13, 0.14))
	m1.set_shader_parameter(&"glow_a", Color(0.20, 0.90, 1.0))
	m1.set_shader_parameter(&"glow_b", Color(1.0, 0.30, 0.66))
	m1.set_shader_parameter(&"vein_power", 0.0)
	m1.set_shader_parameter(&"glow_power", 3.0)
	add_child(SkyMeshes.multi("Beacons", body, m1))
	add_child(SkyMeshes.multi("Lamps", lamp, SkyMeshes.flare(Color.WHITE, 13.0, 2.4)))
