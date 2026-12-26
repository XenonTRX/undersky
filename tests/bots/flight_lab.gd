extends Node
## Measures how ships actually fly, many experiments at once in empty sky, and fails if the feel drifts:
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/flight_lab.gd   (~35 s)
##   --only=speeds,turns,lift,landing,crash,hits   to run some of it

const LAB := Vector3(-9000, 60, -9000)
var bad: Array[String] = []
var running := 0
var lane := 0
var level_shots := 0


func _ready() -> void:
	var only := Dev.opt("only").split(",", false)
	for group: String in ["speeds", "turns", "lift", "landing", "crash", "hits"]:
		if only.is_empty() or group in only:
			call(group)
	while running > 0:
		await get_tree().physics_frame
	for b in bad: print("[lab] BAD  ", b)
	Dev.finish(bad.is_empty(), "flight lab, %d problems" % bad.size())


func expect(ok: bool, what: String) -> void:
	if not ok: bad.append(what)


## A fresh ship in its own lane, nose towards -Z.
func ship(id: StringName, offset := 0.0, at := Vector3.INF, basis := Basis.IDENTITY, extra := {}) -> Ship:
	lane += 1
	var pos := at if at != Vector3.INF else LAB + Vector3(lane * 140.0, offset, 0)
	var b := Db.default_ship_build(id)
	b.merge(extra, true)
	return Entities.spawn(&"ship", {build = b, faction = Tuning.FACTION_CIVIL, xform = Transform3D(basis, pos), ai = &"lab"}) as Ship


func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame


func done(s: Ship) -> void:
	if is_instance_valid(s): Entities.despawn(s.entity_id)
	running -= 1


# ------------------------------------------------------------------ speeds and stopping
func speeds() -> void:
	for id: StringName in [&"kestrel", &"ox", &"wraith", &"ferry"]:
		_speed_run(id)


func _speed_run(id: StringName) -> void:
	running += 1
	var s := ship(id)
	var out := "%-8s" % id
	s.input.throttle = 1.0
	var n := 0
	while s.speed() < 79.0 and n < 1500: await ticks(1); n += 1
	out += "0-80 %.1fs" % (n / 60.0)
	await ticks(90)
	out += "  full %.2f" % s.speed()
	expect(absf(s.speed() - 80.0) < 0.1, "%s full throttle %.2f" % [id, s.speed()])
	# stop
	s.input.throttle = 0.0
	var from := s.global_position
	var guess := s.stop_distance()
	n = 0
	while s.speed() > 0.5 and n < 1500: await ticks(1); n += 1
	var dist := from.distance_to(s.global_position)
	out += "  stop %.1fs %.0fm (predicted %.0f)" % [n / 60.0, dist, guess]
	expect(absf(dist - guess) < maxf(guess * 0.25, 12.0), "%s stop %.0f vs predicted %.0f" % [id, dist, guess])
	# boost
	s.input.throttle = 1.0; s.input.boost = true
	s.energy = s.stats.energy
	var top := 0.0
	n = 0
	while (s.boosting or n < 5) and n < 1200:
		await ticks(1); n += 1; top = maxf(top, s.speed())
	out += "  boost %.1f for %.1fs" % [top, n / 60.0]
	if id != &"ferry": expect(absf(top - 145.0) < 0.5, "%s boost %.1f" % [id, top])
	s.input.boost = false
	# cruise
	n = 0
	s.input.cruise = true
	while s.cruise != Ship.Cruise.ON and n < 600: await ticks(1); n += 1
	expect(absf(n / 60.0 - Tuning.CRUISE_CHARGE_TIME) < 0.05, "%s spool %.2f" % [id, n / 60.0])
	out += "  spool %.2fs" % (n / 60.0)
	n = 0
	while s.speed() < 299.0 and n < 900: await ticks(1); n += 1
	out += " +%.1fs" % (n / 60.0)
	await ticks(60)
	out += " cruise %.2f" % s.speed()
	expect(absf(s.speed() - 300.0) < 0.1, "%s cruise %.2f" % [id, s.speed()])
	s.input.cruise = false
	from = s.global_position
	n = 0
	while s.speed() > 82.0 and n < 900: await ticks(1); n += 1
	out += "  drop-out %.1fs %.0fm" % [n / 60.0, from.distance_to(s.global_position)]
	print("[lab] ", out)
	done(s)


# ------------------------------------------------------------------ turning
func turns() -> void:
	for id: StringName in [&"kestrel", &"ox", &"wraith", &"ferry"]:
		_turn_run(id)
	_loop_run()
	_kill_run()


func _turn_run(id: StringName) -> void:
	running += 1
	var s := ship(id)
	s.input.throttle = 1.0
	await ticks(300)
	var y0 := s.global_position.y
	var fwd0 := -s.global_basis.z
	s.input.steer.x = 1.0
	var n := 0
	while (-s.global_basis.z).angle_to(fwd0) < PI / 2 and n < 900: await ticks(1); n += 1
	var t90 := n / 60.0
	var rate := rad_to_deg(s.angular_velocity.length())
	var slide := rad_to_deg(s.velocity().angle_to(-s.global_basis.z))
	var bank := rad_to_deg(atan2(-s.global_basis.x.y, s.global_basis.y.y))
	var v := s.speed()
	var rig := rad_to_deg(-s.fx.rotation.z)
	s.input.steer.x = 0.0
	var heading := atan2(-s.global_basis.z.x, -s.global_basis.z.z)
	var over := 0.0
	var flips := 0
	var last := bank
	var worst := 0.0
	for i in 420:
		await ticks(1)
		over = maxf(over, absf(angle_difference(heading, atan2(-s.global_basis.z.x, -s.global_basis.z.z))))
		var now_bank := rad_to_deg(atan2(-s.global_basis.x.y, s.global_basis.y.y))
		if signf(now_bank) != signf(last) and absf(now_bank) > 0.3: flips += 1
		if signf(now_bank) != signf(bank): worst = maxf(worst, absf(now_bank))
		last = now_bank
	print("[lab] %-8s 90deg %.1fs  rate %.1f  slide %.0f  bank body %.0f model +%.0f  speed %.1f  run-on %.1fdeg  roll overshoot %.2fdeg  climb %.1fm" % [id, t90, rate, slide, bank, rig, v, rad_to_deg(over), worst, s.global_position.y - y0])
	expect(absf(rate - s.stats.turn) < 1.5, "%s turn rate %.1f, wants %.1f" % [id, rate, s.stats.turn])
	expect(v < 80.2, "%s sped up in a turn: %.1f" % [id, v])
	expect(worst < 1.0, "%s roll overshoots %.1f deg" % [id, worst])
	expect(absf(s.global_position.y - y0) < 6.0, "%s changed height in a flat turn: %.1f" % [id, s.global_position.y - y0])
	done(s)


## Full pitch must loop, and a ship left on its back must roll upright without rocking.
func _loop_run() -> void:
	running += 1
	var s := ship(&"kestrel")
	s.input.throttle = 1.0; s.input.steer.y = 1.0
	var over_top := false
	for i in 420:
		await ticks(1)
		over_top = over_top or s.global_basis.y.y < -0.8
	expect(over_top, "cannot loop")
	s.input.steer.y = 0.0
	done(s)
	running += 1
	s = ship(&"kestrel", 0.0, Vector3.INF, Basis(Vector3.BACK, deg_to_rad(150.0)))
	var n := 0
	var t := -1.0
	var rock := 0.0
	for i in 480:
		await ticks(1); n += 1
		var bank := rad_to_deg(atan2(-s.global_basis.x.y, s.global_basis.y.y))
		if t < 0.0 and absf(bank) < 5.0: t = n / 60.0
		if t > 0.0: rock = maxf(rock, bank)
	print("[lab] upright from 150deg in %.1fs, rocks %.2fdeg past" % [t, rock])
	expect(t > 0.0 and rock < 1.0, "auto-level rocks %.1f or never arrives" % rock)
	done(s)


## Engine kill keeps the velocity vector while the nose goes anywhere.
func _kill_run() -> void:
	running += 1
	var s := ship(&"kestrel")
	s.input.throttle = 1.0
	await ticks(180)
	var v0 := s.velocity()
	s.input.kill = true; s.input.steer.x = 1.0
	await ticks(150)
	var drift := s.velocity().distance_to(v0)
	var off := rad_to_deg((-s.global_basis.z).angle_to(v0))
	s.input.kill = false; s.input.steer.x = 0.0
	var n := 0
	while s.velocity().angle_to(-s.global_basis.z) > 0.1 and n < 600: await ticks(1); n += 1
	print("[lab] engine kill: velocity changed %.2f m/s while the nose swung %.0fdeg; relight lines up in %.1fs" % [drift, off, n / 60.0])
	expect(drift < 0.5, "engine kill lost momentum %.2f" % drift)
	done(s)


# ------------------------------------------------------------------ the lift economy
func lift() -> void:
	for off: float in [0.0, 60.0, 150.0, 300.0, 420.0, 530.0, 650.0, 800.0, 1000.0]:
		_lift_run(off, &"r1")
	_lift_run(800.0, &"r3")
	_sink_run(850.0); _sink_run(-850.0)
	_level_run()


func _lift_run(off: float, reactor: StringName) -> void:
	running += 1
	var s := ship(&"kestrel", off, Vector3.INF, Basis.IDENTITY, {reactor = reactor})
	s.energy = s.stats.energy
	await ticks(5)
	var e0 := s.energy
	var n := 0
	while s.energy > 0.0 and n < 600: await ticks(1); n += 1
	var idle := "%.1fs to empty" % (n / 60.0) if s.energy <= 0.0 else "holds (%+.1f/s)" % ((s.stats.regen - ShipFlight.lift_cost(s.lift_strain, 15.0)))
	var idle_t := n / 60.0 if s.energy <= 0.0 else INF
	done(s)
	running += 1
	# the same, in a fight: trigger down, a burn one second in four, holding altitude with the thrusters
	s = ship(&"kestrel", off, Vector3.INF, Basis.IDENTITY, {reactor = reactor})
	s.energy = s.stats.energy
	s.input.throttle = 1.0; s.input.fire = true
	s.input.aim_point = s.global_position + Vector3(0, 0, -5000)
	n = 0
	var shots := 0
	var last := 0.0
	var stalls := 0
	for i in 1200:
		s.input.boost = i % 240 < 60
		await ticks(1)
		if s.weapons.guns[0].next != last:
			last = s.weapons.guns[0].next; shots += 1
		if s.stalled: stalls += 1
	print("[lab] %s %+5.0fm strain %.2f  idle: %-18s  20s fight: %3d bursts, stalled %2d%%, ended %+.0fm" % [reactor, off, ShipFlight.strain_at(off, 60.0), idle, shots, stalls / 12, s.altitude_offset()])
	if reactor == &"r1":
		if off <= 60.0: expect(idle_t == INF and stalls == 0, "costs energy inside the free band")
		if off == 0.0: level_shots = shots
		if off == 300.0: expect(idle_t == INF, "300 m should be holdable while idle"); expect(shots < level_shots * 0.8, "300 m off costs a fighter nothing"); expect(shots > level_shots * 0.3, "300 m off is crippling")
		if off == 800.0: expect(idle_t > 4.0 and idle_t < 12.0, "800 m gives %.1fs" % idle_t); expect(stalls > 200, "800 m is not a gamble")
	done(s)


func _sink_run(off: float) -> void:
	running += 1
	var s := ship(&"kestrel", off)
	s.energy = 1.0
	s.input.throttle = 1.0
	s.input.steer.y = signf(off) * 0.25 # stubbornly flying away from home
	var n := 0
	var y := s.global_position.y
	var yaw0 := s.global_basis.z
	for i in 480:
		if i == 90: s.input.steer = Vector2(1.0, 0.0)
		if i == 150: s.input.steer = Vector2.ZERO
		await ticks(1)
	var moved := s.global_position.y - y
	var turned := rad_to_deg(yaw0.angle_to(s.global_basis.z))
	print("[lab] dry at %+.0fm: shard moved it %+.0fm in 8s, still turned %.0fdeg, energy back to %.0f" % [off, moved, turned, s.energy])
	expect(moved * signf(off) < -120.0, "shard does not win at %+.0f: %.0f" % [off, moved])
	expect(turned > 40.0, "not steerable while stalled")
	done(s)


func _level_run() -> void:
	running += 1
	var s := ship(&"kestrel", 400.0)
	s.input.level = true
	var n := 0
	while absf(s.altitude_offset()) > 3.0 and n < 1800: await ticks(1); n += 1
	var cross := 0.0
	for i in 240:
		await ticks(1); cross = maxf(cross, -s.altitude_offset())
	print("[lab] H from +400m: level in %.1fs, overshoot %.1fm" % [n / 60.0, cross])
	expect(n < 900 and cross < 3.0, "levelling is slow or overshoots")
	done(s)


# ------------------------------------------------------------------ landing
func landing() -> void:
	var pad: LandingPad = Game.world.island(&"tumbledown").pads[0]
	var c := pad.global_position
	var tests := {
		"head-on": [Vector3(0, 25, 140), Vector3(0, 0, -1), 80.0], "pad behind": [Vector3(0, 20, -120), Vector3(0, 0, -1), 80.0],
		"overhead": [Vector3(0, 120, 5), Vector3(1, 0, 0), 40.0], "low side": [Vector3(110, 6, 30), Vector3(0, 0, 1), 60.0],
		"diving": [Vector3(-40, 110, 90), Vector3(0.3, -1, -0.5), 85.0], "below the rim": [Vector3(0, -70, 165), Vector3(0, 0, -1), 0.0],
		"on top, stopped": [Vector3(3, 8, 2), Vector3(-1, 0, 0), 0.0],
	}
	var ids: Array = [&"kestrel", &"ox"]
	for id: StringName in ids:
		for t: String in tests:
			await _land_run(id, pad, t, tests[t])
	assert(c == pad.global_position)


func _land_run(id: StringName, pad: LandingPad, label: String, d: Array) -> void:
	running += 1
	var dir: Vector3 = (d[1] as Vector3).normalized()
	var s := ship(id, 0.0, pad.global_position + d[0], Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT))
	s.linear_velocity = dir * float(d[2])
	await ticks(3)
	var seen := [false]
	s.touched_down.connect(func(_p: LandingPad) -> void: seen[0] = true)
	var space := s.get_world_3d().direct_space_state
	s.land_on(pad)
	expect(s.state == Ship.State.LANDING, "land_on should start an approach")
	var n := 0
	var low := INF
	var top_a := 0.0
	var spin := 0.0
	var v := s.velocity()
	var q0 := s.global_basis.get_rotation_quaternion()
	while not seen[0] and n < 400:
		await ticks(1); n += 1
		var a := (s.velocity() - v).length() * 60.0
		if n > 2 and not seen[0]: top_a = maxf(top_a, a)
		v = s.velocity()
		var q := s.global_basis.get_rotation_quaternion()
		if n > 2: spin = maxf(spin, rad_to_deg(q0.angle_to(q)) * 60.0)
		q0 = q
		var from := s.global_position + Vector3.UP * 60.0
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 400.0, Tuning.LAYER_WORLD)
		var hit := space.intersect_ray(ray)
		if hit and s.global_position.y > pad.global_position.y - 12.0:
			low = minf(low, s.global_position.y - hit.position.y - s.rest_height())
	var err := s.global_position.distance_to(pad.global_position + Vector3.UP * s.rest_height())
	var twist := rad_to_deg(s.global_basis.z.angle_to(pad.global_basis.z))
	print("[lab] land %-7s %-16s %.1fs  clearance %.1f  peak %.0f m/s2, %.0f deg/s  error %.2fm %.1fdeg" % [id, label, n / 60.0, low, top_a, spin, err, twist])
	expect(seen[0] and n >= 120 and n <= 245, "%s %s: took %.1fs" % [id, label, n / 60.0])
	expect(low > -0.3, "%s %s: clipped the ground by %.1f" % [id, label, low])
	expect(err < 0.05 and twist < 0.5, "%s %s: parked %.2fm %.1fdeg off" % [id, label, err, twist])
	expect(pad.occupied_by == s.entity_id, "pad not claimed")
	if label == "head-on":
		var y := s.global_position.y
		s.launch()
		var peak := 0.0
		for i in 120:
			await ticks(1); peak = maxf(peak, s.global_position.y - y)
		print("[lab] launch %s: %.0fm up in 2s, pad free: %s" % [id, peak, pad.occupied_by == 0])
		expect(peak > 12.0 and pad.occupied_by == 0, "launch is limp or keeps the pad")
	done(s)
	await ticks(3)
	expect(pad.occupied_by == 0, "pad still claimed by a ship that is gone")


# ------------------------------------------------------------------ hitting things
func crash() -> void:
	# speed, degrees off the surface, should it live
	for id: StringName in [&"kestrel", &"wraith"]:
		for c: Array in [[300.0, 90.0, false], [300.0, 8.0, true], [145.0, 90.0, true], [80.0, 90.0, true], [80.0, 25.0, true], [30.0, 90.0, true]]:
			_crash_run(id, c[0], c[1], c[2])
			await ticks(20)
	_wedge_run()
	_ram_run()


func _crash_run(id: StringName, v: float, deg: float, lives: bool) -> void:
	running += 1
	var isl: Vector3 = Db.ISLANDS[&"cinder"].pos
	lane += 1
	var hit := isl + Vector3(-300.0 + (lane % 14) * 45.0, 0.0, -300.0)
	var dir := Vector3(0, -sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)))
	var up := Vector3.UP if deg < 80.0 else Vector3.FORWARD
	var s := ship(id, 0.0, hit - dir * maxf(v * 0.6, 40.0), Basis.looking_at(dir, up), {float_altitude = isl.y})
	s.linear_velocity = dir * v
	s._vel = s.linear_velocity
	s.input.throttle = v / 80.0 if v <= 80.0 else 0.0
	if v > 200.0:
		s.cruise_charge = 1.0; s.input.cruise = true
	var deepest := INF
	var total: float = s.stats.hull + s.stats.shield
	var n := 0
	var worst_dmg := 0.0
	while n < 240 and s.state != Ship.State.DEAD:
		await ticks(1); n += 1
		deepest = minf(deepest, s.global_position.y - isl.y)
		worst_dmg = maxf(worst_dmg, total - s.hull - s.shield)
	var alive := s.state != Ship.State.DEAD
	print("[lab] crash %-7s %3.0f m/s at %2.0fdeg: %s, took %4.0f of %.0f, centre never below %.1fm, leaves at %.0f m/s" % [id, v, deg, "lives" if alive else "DIES ", worst_dmg if alive else total, total, deepest, s.speed()])
	expect(alive == lives, "%s at %.0f m/s %.0fdeg: alive=%s" % [id, v, deg, alive])
	expect(deepest > -1.0, "%s tunnelled at %.0f m/s: %.1f" % [id, v, deepest])
	if alive and v > 200.0: expect(s.cruise != Ship.Cruise.ON or deg < 10.0, "still cruising after a knock")
	done(s)


## Nose into the ground at full throttle, hands off: it must end up free, not grinding.
func _wedge_run() -> void:
	running += 1
	var isl: Vector3 = Db.ISLANDS[&"cinder"].pos
	var s := ship(&"kestrel", 0.0, isl + Vector3(200, 6, 200), Basis.looking_at(Vector3(0.2, -0.6, -1).normalized()), {float_altitude = isl.y})
	s.input.throttle = 1.0
	await ticks(600)
	var h := s.global_position.y - isl.y
	print("[lab] nose-down on the deck for 10s: %.0fm up, %.0f m/s, hull %d%% shield %d%%" % [h, s.speed(), s.hull_ratio() * 100, s.shield_ratio() * 100])
	expect(s.state == Ship.State.FLYING and h > 1.0 and s.speed() > 15.0, "stuck on the ground")
	done(s)


func _ram_run() -> void:
	running += 2
	var a := ship(&"kestrel", 0.0, LAB + Vector3(-500, 0, 0))
	var b := ship(&"ox", 0.0, LAB + Vector3(-500, 0, -300), Basis(Vector3.UP, PI))
	a.input.throttle = 1.0; b.input.throttle = 1.0
	await ticks(300)
	print("[lab] kestrel and ox head-on: kestrel %d%%, ox %d%%" % [(a.hull + a.shield) / (a.stats.hull + a.stats.shield) * 100, (b.hull + b.shield) / (b.stats.hull + b.stats.shield) * 100])
	expect(a.hull + a.shield < b.hull + b.shield, "the big one should win a ram")
	done(a); done(b)


# ------------------------------------------------------------------ guns, shields, disruptors
func hits() -> void:
	running += 1
	var s := ship(&"marlin")
	s.input.throttle = 1.0; s.input.cruise = true; s.input.fire = true
	await ticks(270)
	expect(s.cruise == Ship.Cruise.ON, "not in cruise")
	var e := s.energy
	await ticks(30)
	expect(s.energy >= e, "guns fire in cruise")
	Entities.damage(s.entity_id, {amount = 15.0, source = 0, type = &"disruptor", pos = s.global_position})
	await ticks(2)
	expect(s.cruise == Ship.Cruise.OFF and s.cruise_locked(), "disruptor did not drop cruise")
	s.input.cruise = true
	await ticks(60)
	expect(s.cruise == Ship.Cruise.OFF, "lockout ignored")
	await ticks(150)
	expect(s.cruise == Ship.Cruise.CHARGING, "cruise never comes back")
	s.input.cruise = false
	# fire rate: three pulse guns for two seconds
	s.input.aim_point = s.global_position - s.global_basis.z * 2000.0
	s.input.fire = false
	await ticks(60)
	s.energy = s.stats.energy
	var used := 0.0
	s.input.fire = true
	for i in 120:
		var was := s.energy
		await ticks(1)
		used += maxf(was + s.stats.regen / 60.0 - s.energy, 0.0) if s.energy < s.stats.energy else 0.0
	var want := 3.0 * 2.0 / 0.14 * 1.1
	print("[lab] 3 pulse guns, 2 s: %.0f energy, nominal %.0f" % [used, want])
	expect(absf(used - want) < want * 0.12, "refire timers off: %.0f vs %.0f" % [used, want])
	s.input.fire = false
	# shield delay and recharge
	Entities.damage(s.entity_id, {amount = 200.0, source = 0, type = &"pulse", pos = s.global_position})
	await ticks(2)
	var low := s.shield
	await ticks(200)
	expect(is_equal_approx(s.shield, low), "shield recharged early")
	await ticks(120)
	expect(s.shield > low + 10.0, "shield never recharged")
	s.input.flare = true
	await ticks(3)
	expect(s.flares_active(), "no flares")
	s.input.missile = true
	var racks: int = s.ammo[0] + s.ammo[1]
	await ticks(100)
	print("[lab] missiles away in 1.7s: %d" % (racks - s.ammo[0] - s.ammo[1]))
	expect(racks - s.ammo[0] - s.ammo[1] == 4, "missile cadence")
	# gimbal
	var d := ShipWeapons.aim(Vector3.ZERO, Vector3(100, 0, 0), Vector3.FORWARD, cos(deg_to_rad(30.0)))
	expect(absf(rad_to_deg(d.angle_to(Vector3.FORWARD)) - 30.0) < 0.1, "gimbal")
	done(s)
