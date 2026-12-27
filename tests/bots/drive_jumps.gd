extends Node
## Takes every launch ramp of one island flat out, arriving slow and fast, and says where the car came down.
##   HEADLESS=1 tools/run.sh --island=tumbledown --mode=car --car=ronin --fast=4 --bot=res://tests/bots/drive_jumps.gd
var c: Car
var runs := []
var run := []
var t := 0.0
var air := 0.0
var best := 0.0
var knock := 0.0
var left := Vector3.ZERO
var off := Vector3.ZERO      ## where the flight in progress began
var what := ""
var down := Vector3.ZERO
var bad := 0
var n := 0
var roof := 0.0
var rest := Vector3.INF
var away := false
var lowest := 0.0            ## longest spell on its roof or side, s


func _ready() -> void:
	if Dev.has("car"):
		var id := StringName(Dev.opt("car"))
		Profile.data.cars[id] = Db.default_car_build(id)
		Profile.data.active_car = id
	var k := int(Dev.opt("fast", "1"))
	Engine.physics_ticks_per_second = 60 * k; Engine.time_scale = k; Engine.max_physics_steps_per_frame = 8 * k


func _physics_process(d: float) -> void:
	if Game.player.car == null or Game.player.mode != PlayerController.Mode.DRIVING: return
	if c == null:
		c = Game.player.car
		c.hit_something.connect(func(j: float, o: Node) -> void:
			if j / c.mass > knock: knock = j / c.mass; what = "%s at %s after %.1f s" % [o.name, c.global_position.round(), t])
		for x: Transform3D in Game.world.island(StringName(Dev.opt("island", "halcyon"))).places(&"jump"):
			for v: float in Dev.opt("speeds", "22,45").split_floats(","): runs.append([x, v])
		next()
	t += d
	# straight on at full throttle, holding the line of the ramp; hands off once it has landed
	var aim: Vector3 = (run[0] as Transform3D).origin - (run[0] as Transform3D).basis.z * (-(c.global_position - (run[0] as Transform3D).origin).dot((run[0] as Transform3D).basis.z) + 25.0)
	var to := c.global_transform.affine_inverse() * aim
	var err := atan2(to.x, -to.z)
	var flying := c.grounded == 0
	DriverInput.drive(c, 1.0 if best < 0.4 else 0.0, 1.0 if best >= 0.4 and not flying and c.velocity().dot(-c.global_basis.z) > 2.0 else 0.0, 0.0 if absf(err) < 0.03 or best >= 0.4 else signf(err), false, best < 0.4 and run[1] > 40.0, false, d)
	if flying:
		if air == 0.0: off = c.global_position
		air += d
	else:
		if air > best: best = air; left = off; down = c.global_position
		air = 0.0
	roof = roof + d if c.global_basis.y.y < 0.2 else 0.0
	lowest = maxf(lowest, roof)
	if Dev.has("trace") and int(t / 0.3) != int((t - d) / 0.3): print("[t] %.1f pos %s v %s wheels %d up %.2f flip %.1f" % [t, c.global_position.round(), c.linear_velocity.round(), c.grounded, c.global_basis.y.y, c._flip_t])
	# however it ended up, it must be able to drive on: forwards, or else backwards
	if t > 8.0:
		if rest == Vector3.INF: rest = c.global_position
		if c.global_position.distance_to(rest) > 5.0: away = true
		var back := t > 10.5
		if t > 10.5 and t - d <= 10.5: rest = c.global_position
		DriverInput.drive(c, 0.0 if back else 1.0, 1.0 if back else 0.0, 0.0, false, false, false, d)
	if t > 13.0 or away or c.dead: next()


func next() -> void:
	if not run.is_empty():
		var ok := best > 0.4 and away and lowest < 2.5 and not c.dead
		if not ok: bad += 1
		n += 1
		print("[jump] %s ramp at %s, arriving %.0f m/s: flew %.0f m in %.1f s, dropped %.0f m, worst knock %.0f (%s), armour %.0f/%.0f, rests at %s, wheels %d, up %.2f, longest on its roof %.1f s, %s" % ["ok " if ok else "BAD", (run[0] as Transform3D).origin.round(), run[1], left.distance_to(down), best, left.y - down.y, knock, what, c.armor, c.stats.armor, c.global_position.round(), c.grounded, c.global_basis.y.y, lowest, "drives on" if away else "STUCK"])
	if runs.is_empty():
		set_physics_process(false)
		Dev.finish(bad == 0, "%d of %d jumps went wrong" % [bad, n]); return
	run = runs.pop_front()
	var x: Transform3D = run[0]
	x.origin.y += 0.4
	c.place(x)
	c.linear_velocity = -x.basis.z * float(run[1])
	c.armor = c.stats.armor; c.nitro = c.stats.nitro
	t = 0.0; air = 0.0; best = 0.0; knock = 0.0; what = ""; lowest = 0.0; roof = 0.0; rest = Vector3.INF; away = false
