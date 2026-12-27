extends Node
## Drives real roads flat out, following RoadGraph paths with on/off steering, and lists everything that went wrong:
## wall hits, getting stuck, flying off, rolling over. Fails when a player would have been annoyed.
##   --island=halcyon --mode=car --car=stray --km=4 --seed=1 --pace=1.0 (share of the grip it dares to use)
##   --fast=4 runs the same physics quicker than real time (headless only)   --kinds=highway,street
##   --spots="x,y,z;x,y,z" drives over just those places, both ways, and says how each went (road_scan.gd finds them)
##   --all --part=0/4 drives a quarter of all roads, each from end to end
##   --watch takes a screenshot every few seconds (--every=4)

var c: Car
var isl: Island
var rng := RandomNumberGenerator.new()
var path := PackedVector3Array()
var at := 0
var t := 0.0
var dist := 0.0
var goal := 4000.0
var pace := 1.0
var stuck := 0.0
var off := 0.0
var air := 0.0
var counts := {nosed = 0, hits = 0, hard = 0, stuck = 0, lost = 0, falls = 0, rolled = 0, jumps = 0}
var notes: Array[String] = []
var shot_t := 3.0
var shots := 0
var hit_cool := 0.0
var driven := {}         ## road edges covered
var look_t := 0.0
var backing := 0.0      ## s of reversing left
var same := 0.0         ## s without reaching a new path point
var was_at := 0
var dbg := 0.0


func _ready() -> void:
	rng.seed = int(Dev.opt("seed", "1"))
	goal = float(Dev.opt("km", "4")) * 1000.0
	pace = float(Dev.opt("pace", "1.0"))
	if Dev.has("car"):
		var id := StringName(Dev.opt("car"))
		Profile.data.cars[id] = Db.default_car_build(id)
		Profile.data.active_car = id
		Profile.edit_car(func(b: Dictionary) -> void: b.decal = StringName(Dev.opt("decal", "none")); b.rim = int(Dev.opt("rim", "0")))
	if Dev.has("fast"):
		var k := int(Dev.opt("fast"))
		Engine.physics_ticks_per_second = 60 * k; Engine.time_scale = k; Engine.max_physics_steps_per_frame = 8 * k


func note(s: String) -> void:
	var r := isl.roads.nearest(c.global_position, 60.0)
	if not r.is_empty(): s += " (%s %.0f m wide, %.1f m off centre)" % [r.edge.kind, r.edge.width, r.dist]
	notes.append("%.0fs %s at %.0f,%.0f,%.0f  %.0f m/s" % [t, s, c.global_position.x, c.global_position.y, c.global_position.z, c.speed()])


func _physics_process(d: float) -> void:
	if Game.player.car == null or Game.player.mode != PlayerController.Mode.DRIVING:
		return
	if c != Game.player.car:
		c = Game.player.car
		isl = Game.world.island(StringName(Dev.opt("island", "halcyon")))
		var p := isl.roads.random_point(rng, [&"street", &"highway"])
		restart(p.pos, p.dir)
		c.hit_something.connect(_hit)
		if Dev.has("all"):
			var part := Dev.opt("part", "0/1").split("/")
			for i in isl.roads.edges.size():
				if i % int(part[1]) == int(part[0]): legs.append([isl.roads.edges[i], 1.0 if rng.randf() < 0.5 else -1.0])
			next_leg()
		elif Dev.has("spots"):
			for x in Dev.opt("spots").split(";"):
				var n := x.split_floats(",")
				for way: float in [1.0, -1.0]: legs.append([Vector3(n[0], n[1], n[2]), way])
			next_leg()
	t += d
	hit_cool -= d
	look_t -= d
	if look_t <= 0.0:
		look_t = 0.25
		var on := isl.roads.nearest(c.global_position, 12.0)
		if not on.is_empty(): driven[on.edge] = true
	dist += c.speed() * d
	if Dev.has("spots") or Dev.has("all"):
		run_leg(d)
		trace(d)
		return
	# Always know the road further ahead than it takes to stop.
	if left_to_run() < 220.0:
		extend()
	steer_along(d)
	watch(d)
	trace(d)
	if dist > goal or t > goal / 6.0:
		finish()


var legs := []            ## [spot, direction] still to drive
var leg := []
var leg_t := 0.0
var leg_worst := 0.0      ## m/s lost in the worst knock
var leg_air := 0.0
var leg_slow := 99.0
var leg_n := 0
var leg_hit := Vector3.ZERO   ## where the worst knock (or the end) was
var leg_max := 16.0

func next_leg() -> void:
	if not leg.is_empty():
		var through := at >= path.size() - 4
		var bad := not through or leg_worst > 7.0 or leg_air > 0.6
		var mid: Vector3 = leg_hit if leg_worst > 7.0 or not through else path[path.size() / 2]
		if bad or Dev.has("spots"):
			print("[spot] %.0f,%.0f,%.0f %s: %s, worst knock %.0f m/s, airborne %.1f s, slowest %.0f m/s" % [mid.x, mid.y, mid.z, "out" if leg[1] > 0 else "back", "through" if through else "DID NOT GET THROUGH", leg_worst, leg_air, leg_slow])
		if not through: counts.stuck += 1
		leg_n += 1
	if legs.is_empty():
		finish(); return
	leg = legs.pop_front()
	leg_t = 0.0; leg_worst = 0.0; leg_air = 0.0; leg_slow = 99.0
	var pts: PackedVector3Array
	if leg[0] is RoadGraph.Edge:
		pts = (leg[0] as RoadGraph.Edge).points.duplicate()
		if leg[1] < 0.0: pts.reverse()
	else:
		var near := isl.roads.nearest(leg[0], 60.0)
		var way: Vector3 = (near.dir as Vector3) * float(leg[1])
		pts = isl.roads.find_path(leg[0] - way * 90.0, leg[0] + way * 110.0)
	path = PackedVector3Array()
	for p in pts:
		if path.is_empty() or path[-1].distance_to(p) > 1.5: path.append(p)      # paths repeat the point at a junction
	if path.size() < 6: leg = []; next_leg(); return
	leg_max = 6.0; leg_hit = path[-1]
	for i in path.size() - 1: leg_max += path[i].distance_to(path[i + 1]) / 9.0
	at = 0; stuck = 0.0; off = 0.0; backing = 0.0; same = 0.0
	var go := path[2] - path[0]
	c.place(Transform3D(Basis.looking_at(Vector3(go.x, 0, go.z).normalized()), path[0] + Vector3.UP * 0.4 + go.cross(Vector3.UP).normalized() * 2.5))
	c.linear_velocity = -c.global_basis.z * 20.0


func run_leg(d: float) -> void:
	leg_t += d
	steer_along(d)
	if leg_t > 1.0: leg_slow = minf(leg_slow, c.speed())
	stuck = stuck + d if c.speed() < 2.0 and backing <= 0.0 else 0.0
	if stuck > 0.7: stuck = 0.0; backing = 1.5
	if c.grounded == 0: air += d; leg_air = maxf(leg_air, air)
	else: air = 0.0
	if at >= path.size() - 4 or leg_t > leg_max:
		if at < path.size() - 4 and leg_worst < 7.0: leg_hit = c.global_position
		next_leg()


func trace(d: float) -> void:
	if Dev.has("trace") and int(t / 0.2) != int((t - d) / 0.2):
		print("[t] %.1f at %d %s speed %.1f want %.0f steer %.1f gas %.0f brk %.0f hand %s gap %.1f drift %s slip %.0f wheels %d pos %s" % [t, at, path[at].round(), c.speed(), dbg, c.input.steer, c.input.throttle, c.input.brake, c.input.handbrake, path[at].distance_to(c.global_position), c.drifting, rad_to_deg(c.slip_angle), c.grounded, c.global_position.round()])


func restart(pos: Vector3, dir: Vector3) -> void:
	c.place(Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.z).normalized()), pos + Vector3.UP * 0.4))
	path = PackedVector3Array([pos])
	at = 0; stuck = 0.0; off = 0.0; backing = 0.0; same = 0.0
	extend()
	if path.size() > 3:
		var way := path[3] - path[0]
		c.place(Transform3D(Basis.looking_at(Vector3(way.x, 0, way.z).normalized()), pos + Vector3.UP * 0.4 + way.cross(Vector3.UP).normalized() * 2.5))


func left_to_run() -> float:
	var run := 0.0
	for i in range(at, path.size() - 1):
		run += path[i].distance_to(path[i + 1])
		if run > 400.0: break
	return run


func extend() -> void:
	var from := path[path.size() - 1] if not path.is_empty() else c.global_position
	var kinds: Array = Array(Dev.opt("kinds", "highway,street,bridge,alley,dirt").split(",")).map(func(k: String) -> StringName: return StringName(k))
	for i in 24:
		var to := isl.roads.random_point(rng, kinds)
		if from.distance_to(to.pos) < 160.0: continue
		if i < 16 and driven.has(to.edge): continue      # see all of the island, not the same high street again
		var next := isl.roads.find_path(from, to.pos)
		if next.size() < 6: continue
		# Refuse a path that begins with a U-turn: that is the bot's problem, not the car's.
		if path.size() > 2 and (next[2] - next[0]).normalized().dot((path[-1] - path[-3]).normalized()) < -0.2 and i < 23: continue
		var keep := path.slice(maxi(at - 2, 0))
		for p in next:
			if keep.is_empty() or keep[-1].distance_to(p) > 1.5: keep.append(p)
		path = keep; at = 0
		return


func steer_along(d: float) -> void:
	var here := c.global_position
	for i in range(at, mini(at + 14, path.size())):
		if path[i].distance_squared_to(here) < path[at].distance_squared_to(here): at = i
	# keep right: aim a lane to the right of the centre line
	var ahead := clampf(5.0 + c.speed() * 0.32, 7.0, 30.0)
	var i := at
	var run := 0.0
	while i < path.size() - 1 and run < ahead:
		run += path[i].distance_to(path[i + 1]); i += 1
	var dir := (path[i] - path[maxi(i - 1, 0)]).normalized()
	var road := isl.roads.nearest(path[i], 20.0)
	var wide := float(road.edge.width) if not road.is_empty() else 10.0
	var target := path[i] + dir.cross(Vector3.UP) * minf(float(Dev.opt("lane", "2.5")), wide * 0.16)
	var local := c.global_transform.affine_inverse() * target
	# Lead the wheel by how fast we are already turning, like anybody who has driven for more than a minute.
	var err := atan2(local.x, -local.z) + c.angular_velocity.y * 0.10
	# the fastest we can be here and still make every bend in braking range
	var want := 200.0
	run = 0.0
	for k in range(at + 1, path.size() - 1):
		run += path[k - 1].distance_to(path[k])
		var bend := (path[k] - path[k - 1]).angle_to(path[k + 1] - path[k])
		if bend > 0.02:
			var r := minf(path[k].distance_to(path[k - 1]), path[k + 1].distance_to(path[k])) / bend
			var corner := sqrt(maxf(r, 6.0) * float(c.stats.grip) * 14.0) * pace
			want = minf(want, sqrt(corner * corner + 2.0 * float(c.stats.brake) * 0.7 * maxf(run - 11.0, 0.0)))
		if run > 160.0: break
	if absf(err) > 0.6: want = minf(want, 14.0)
	var beside := absf((c.global_position - path[at]).dot(dir.cross(Vector3.UP)))
	if beside > wide * 0.5 - 1.0: want = minf(want, 14.0)
	dbg = want
	var sp := c.speed()
	var hand := absf(err) > 0.7 and sp > 17.0 and not c.drifting
	if backing > 0.0:
		backing -= d
		DriverInput.drive(c, 0.0, 1.0, -signf(err), false, false, false, d)
	else:
		DriverInput.drive(c, 1.0 if sp < want else 0.0, 1.0 if sp > want + 1.0 else 0.0, 0.0 if absf(err) < 0.035 else signf(err), hand, sp > 40.0 and want > 80.0, false, d)


func watch(d: float) -> void:
	stuck = stuck + d if c.speed() < 2.0 and backing <= 0.0 else 0.0
	if stuck > 0.7:
		stuck = 0.0; backing = 1.5; counts.nosed += 1; note("nosed in")
	same = same + d if at == was_at else 0.0
	was_at = at
	if same > 9.0:
		counts.stuck += 1; note("STUCK (%d wheels, up %.2f)" % [c.grounded, c.global_basis.y.y])
		restart(path[at], (path[mini(at + 1, path.size() - 1)] - path[at]).normalized() if at < path.size() - 1 else Vector3.FORWARD)
	var gap := Vector2(path[at].x - c.global_position.x, path[at].z - c.global_position.z).length()
	off = off + d if gap > 30.0 else 0.0
	if off > 3.0:
		counts.lost += 1; note("lost the road by %.0f m" % gap)
		restart(path[at], (path[mini(at + 1, path.size() - 1)] - path[at]).normalized())
	if c.global_position.y < path[at].y - 25.0:
		counts.falls += 1; note("fell")
		restart(path[at], (path[mini(at + 1, path.size() - 1)] - path[at]).normalized())
	if c.grounded == 0: air += d
	else:
		if air > 0.45: counts.jumps += 1; note("airborne %.2f s" % air)
		air = 0.0
	if c.global_basis.y.y < 0.4 and hit_cool <= 0.0:
		counts.rolled += 1; note("rolled over"); hit_cool = 2.0
	if Dev.has("watch"):
		shot_t -= d
		if shot_t <= 0.0:
			shot_t = float(Dev.opt("every", "4")); shots += 1
			Dev.shot("road_%02d" % shots)


func _hit(j: float, o: Node) -> void:
	var dv := j / c.mass
	counts.hits += 1
	if dv > leg_worst: leg_worst = dv; leg_hit = c.global_position
	if Dev.has("soft") and dv <= 7.0: note("touched %s with %.1f m/s, wheels %d" % [o.name, dv, c.grounded])
	if dv > 7.0:
		counts.hard += 1
		note("hit %s with %.0f m/s" % [String(o.get_parent().name) + "/" + String(o.name), dv])


func finish() -> void:
	set_physics_process(false)
	for n in notes.slice(0, int(Dev.opt("notes", "14"))): print("[road] ", n)
	var km := dist / 1000.0
	Dev.finish(counts.stuck == 0 and counts.falls == 0 and counts.rolled == 0 and counts.hard < km * 1.5 and (km > 1.0 or not legs.is_empty() or leg_n > 0),
		"%s %s: %.1f km in %.0f s, mean %.0f m/s, armour %.0f/%.0f, %d of %d roads, %s" % [Dev.opt("island", "halcyon"), c.build.id, km, t, dist / t, c.armor, c.stats.armor, driven.size(), isl.roads.edges.size(), counts])
