extends Node
## Drives real roads flat out, following RoadGraph paths with on/off steering, and lists everything that went wrong:
## wall hits, getting stuck, flying off, rolling over. Fails when a player would have been annoyed.
##   --island=halcyon --mode=car --car=stray --km=4 --seed=1 --pace=1.0 (share of the grip it dares to use)
##   --fast=4 runs the same physics quicker than real time (headless only)   --kinds=highway,street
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
var counts := {hits = 0, hard = 0, stuck = 0, lost = 0, falls = 0, rolled = 0, jumps = 0}
var notes: Array[String] = []
var shot_t := 3.0
var shots := 0
var hit_cool := 0.0
var skips := 0
var wall_time := 0.0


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
	t += d
	hit_cool -= d
	dist += c.speed() * d
	if at >= path.size() - 2:
		extend()
	steer_along(d)
	watch(d)
	if dist > goal or t > goal / 6.0:
		finish()


func restart(pos: Vector3, dir: Vector3) -> void:
	c.place(Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.z).normalized()), pos + Vector3.UP * 0.4))
	path = PackedVector3Array([pos])
	at = 0; stuck = 0.0; off = 0.0
	extend()


func extend() -> void:
	var from := path[path.size() - 1] if not path.is_empty() else c.global_position
	var kinds: Array = Array(Dev.opt("kinds", "highway,street,bridge").split(",")).map(func(k: String) -> StringName: return StringName(k))
	for i in 12:
		var to := isl.roads.random_point(rng, kinds)
		if from.distance_to(to.pos) < 220.0: continue
		var next := isl.roads.find_path(from, to.pos)
		if next.size() < 6: continue
		# Refuse a path that begins with a U-turn: that is the bot's problem, not the car's.
		if path.size() > 2 and (next[2] - next[0]).normalized().dot((path[-1] - path[-3]).normalized()) < -0.2 and i < 11: continue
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
	var target := path[i] + dir.cross(Vector3.UP) * float(Dev.opt("lane", "2.5"))
	var local := c.global_transform.affine_inverse() * target
	var err := atan2(local.x, -local.z)
	# the fastest we can be here and still make every bend in braking range
	var want := 200.0
	run = 0.0
	for k in range(at + 1, path.size() - 1):
		run += path[k - 1].distance_to(path[k])
		var bend := (path[k] - path[k - 1]).angle_to(path[k + 1] - path[k])
		if bend > 0.02:
			var r := minf(path[k].distance_to(path[k - 1]), path[k + 1].distance_to(path[k])) / bend
			var corner := sqrt(maxf(r, 7.0) * float(c.stats.grip) * 17.0) * pace
			want = minf(want, sqrt(corner * corner + 2.0 * float(c.stats.brake) * 0.75 * maxf(run - 6.0, 0.0)))
		if run > 160.0: break
	if absf(err) > 0.6: want = minf(want, 14.0)
	var sp := c.speed()
	var hand := absf(err) > 0.5 and sp > 14.0 and not c.drifting
	var back := stuck > 1.2
	if back:
		DriverInput.drive(c, 0.0, 1.0, -signf(err), false, false, false, d)
	else:
		DriverInput.drive(c, 1.0 if sp < want else 0.0, 1.0 if sp > want + 2.5 else 0.0, 0.0 if absf(err) < 0.035 else signf(err), hand, sp > 40.0 and want > 80.0, false, d)


func watch(d: float) -> void:
	stuck = stuck + d if c.speed() < 2.0 else (stuck - d if stuck > 1.2 and stuck < 3.0 else maxf(stuck - d * 3.0, 0.0))
	if stuck > 4.0:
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
	if dv > 7.0:
		counts.hard += 1
		note("hit %s with %.0f m/s" % [String(o.get_parent().name) + "/" + String(o.name), dv])


func finish() -> void:
	set_physics_process(false)
	for n in notes.slice(0, int(Dev.opt("notes", "14"))): print("[road] ", n)
	var km := dist / 1000.0
	Dev.finish(counts.stuck == 0 and counts.falls == 0 and counts.rolled == 0 and counts.hard < km * 1.5 and km > 1.0,
		"%s %s: %.1f km in %.0f s, mean %.0f m/s, armour %.0f/%.0f, %s" % [Dev.opt("island", "halcyon"), c.build.id, km, t, dist / t, c.armor, c.stats.armor, counts])
