extends Node
## One piece of the streets at a time, on any island:
## --do=truck    a bullion truck with an escort makes its delivery          --do=ram   the crew rams it until it spills
## --do=hide     lose them, hold still in a hideout, be forgotten sooner    --do=block a roadblock with spikes is set and driven through
## --do=emp      a heat 4 unit announces and fires its EMP                  --do=gang  road pirates come, chase, and give up
## --do=lancers  the same with the real Lancers deciding when they have lost us
## --do=air      wanted, load up and take off: the level goes with us

var what := Dev.opt("do", "truck")
var t := 0.0
var drive: RoadDriver
var ground: GroundDirector
var isl: Island
var id := 0
var step := 0
var mark := 0.0
var notes := []
var got := {}


func _ready() -> void:
	seed(int(Dev.opt("seed", "1")))
	Events.radio_started.connect(func(l: Dictionary) -> void: print("  %5.1f %s: %s" % [t, l.who, l.text]))
	Events.notify.connect(func(s: String, _k: StringName) -> void: print("  %5.1f [%s]" % [t, s]))
	Events.busted.connect(func() -> void: got.busted = t)


func say(s: String) -> void: print("  %5.1f %s" % [t, s])


func _physics_process(dt: float) -> void:
	t += dt
	var me := Game.player.car
	ground = GroundDirector.instance
	if t < 3.0 or ground == null: return
	if t > float(Dev.opt("secs", "110")): return _end(false, "ran out of time at step %d" % step)
	if me == null and not what in ["air", "lancers"]: return
	if isl == null: isl = Game.world.island(Db.island_at(me.global_position))
	call(StringName("_" + what), dt, me)
	if drive and what != "ram" and is_instance_valid(drive.car): drive.tick(dt)


func _end(ok: bool, why: String) -> void:
	set_physics_process(false)
	Dev.finish(ok, "%s %s: %s %s" % [what, isl.id if isl else &"", why, " ".join(notes)])


func _driver(me: Car) -> RoadDriver:
	var d := RoadDriver.new(me, RoadNav.of(isl.roads))
	d.polite = false; d.nerve = 0.85; d.skill = 0.72; d.nitro = true; d.restless = 0.8; d.cruise = 90.0
	return d


func _truck(_dt: float, _me: Car) -> void:
	if step == 0:
		var depots := isl.places(&"truck_depot")
		if depots.size() < 2: return _end(false, "has %d truck depots" % depots.size())
		ground.truck_arrived.connect(func(i: int) -> void: got.arrived = i)
		id = ground.spawn_truck(isl.id, depots[0].origin, depots[1].origin, {escort = 2, name = "Test truck", speed = 24.0})
		step = 1; mark = t
		got.far = depots[0].origin.distance_to(depots[1].origin)
		if id == 0: return _end(false, "no road between the depots")
	if got.get("arrived", 0) == id: _end(true, "delivered after %.0f s, %.0f m apart" % [t - mark, got.far])
	elif not is_instance_valid(Entities.get_entity(id)): _end(false, "the truck vanished")


func _ram(_dt: float, me: Car) -> void:
	if step == 0:
		var depots := isl.places(&"truck_depot")
		ground.truck_cracked.connect(func(i: int, p: Vector3) -> void: got.cracked = i; got.at = p)
		id = ground.spawn_truck(isl.id, depots[0].origin, depots[1].origin, {escort = 1, loot = 900})
		if id == 0: return _end(false, "no road between the depots")
		var c := Entities.get_entity(id) as Car
		me.place(c.global_transform.translated_local(Vector3(0, 0.3, 26.0)))
		drive = _driver(me); drive.nerve = 1.0
		me.hit_something.connect(func(j: float, o: Node) -> void: if o == Entities.get_entity(id) and j > 3000.0: got.hits = int(got.get("hits", 0)) + 1)
		step = 1; mark = t
		return
	if got.has("cracked"):
		if step == 1: step = 2; got.when = t - mark
		if t - mark < float(got.when) + 0.9: return
		var box := Entities.get_entity(id)
		var door := box.find_child("cargo_door_l", true, false) as Node3D if box else null
		notes.append("doors %s" % ("open" if door and door.rotation.y < -1.0 else "shut" if door else "missing"))
		if box and Dev.has("shoot") and not got.has("shot"): # from behind, at eye height
			got.shot = true; notes.clear()
			var cam := Camera3D.new(); add_child(cam)
			cam.look_at_from_position(box.global_position + box.global_basis.z * 8.0 + box.global_basis.x * 5.0 + Vector3.UP * 4.5, box.global_position + Vector3.UP * 1.2); cam.current = true
			mark = t - float(got.when) + 0.4
			Dev.shot("truck")
			return
		var crates := get_tree().get_nodes_in_group(&"entities").filter(func(n: Node) -> bool: return n is Pickup).size()
		return _end(got.cracked == id and (Heat.level > 0 or int(Db.ISLANDS[isl.id].police) == 0), "cracked after %.0f s and %d hits, heat %d, pickups %d" % [got.when, got.get("hits", 0), Heat.level, crates])
	var truck := Entities.get_entity(id) as Car
	if truck == null: return
	drive.ignore = truck
	# Run up, hit, drop back, again.
	var d := me.global_position.distance_to(truck.global_position)
	if d < 5.6: got.back = t + 1.1
	if d > 60.0: me.place(truck.global_transform.translated_local(Vector3(0, 0.3, 26.0))); got.put = int(got.get("put", 0)) + 1
	if Engine.get_physics_frames() % 120 == 0: say("gap %.1f, truck %.1f m/s armour %.2f, me %.1f m/s armour %.2f hits %d, heat %d, bust %.1f" % [d, truck.speed(), truck.armor_ratio(), me.speed(), me.armor_ratio(), got.get("hits", 0), Heat.level, Heat.bust])
	drive.steer_at(truck.global_position, 5.0 if t < float(got.get("back", 0.0)) else truck.linear_velocity.length() + 24.0, _dt)


func _hide(_dt: float, me: Car) -> void:
	match step:
		0:
			var spots := isl.places(&"hideout")
			if spots.is_empty(): return _end(false, "has no hideout")
			got.spot = spots[int(Dev.opt("i", "0")) % spots.size()].origin
			Heat.add(2.0, &"test", me.global_position)
			var x: Transform3D = spots[int(Dev.opt("i", "0")) % spots.size()]
			me.place(Transform3D(x.basis, x.origin + Vector3.UP * 0.8))
			drive = _driver(me); drive.stop()
			step = 1; mark = t
		1:
			if Heat.state == Heat.State.COOLDOWN and me.speed() < 1.0 and t - mark > 2.0:
				step = 2; mark = t
				Input.action_press(&"interact")
		2:
			if Heat.cooling >= 4.0 and not got.has("dark"): got.dark = t; say("dark, prompt was '%s'" % (Game.player.near.prompt if Game.player.near else "none")); Input.action_release(&"interact")
			if Heat.state == Heat.State.CLEAR:
				_end(got.has("dark") and not got.has("busted"), "forgotten %.1f s after hiding (%.0f s without)" % [t - float(got.get("dark", mark)), Heat.COOL_TIME[2]])


func _block(_dt: float, me: Car) -> void:
	match step:
		0:
			drive = _driver(me); drive.wander(); drive.cruise = 34.0
			Heat.add(4.5, &"test", me.global_position)
			ground.pursuit._block_t = 0.0
			step = 1
		1:
			ground.pursuit.stats.blocks = maxi(ground.pursuit.stats.blocks, 0)
			if not ground.pursuit.blocks.is_empty():
				var b: Dictionary = ground.pursuit.blocks[0]
				var at: Transform3D = b.t
				say("block %.0f m ahead with %d cars" % [me.global_position.distance_to(at.origin), b.units.size()])
				got.b = b; got.t = at
				step = 2; mark = t
			elif t > 60.0: _end(false, "nobody set a roadblock in a minute")
		2:
			for n in get_tree().get_nodes_in_group(&"roadblocks") if get_tree().has_group(&"roadblocks") else []: got.node = n
			var r: Roadblock = null
			for n in Game.world.find_children("*", "Roadblock", true, false): r = n
			if r == null: return _end(false, "the block has no barriers")
			if r.strip == Vector2.ZERO: # this one came without spikes: ask for one that has them
				r.strip = Vector2(-2.0, 2.0)
				notes.append("(strip added by the test)")
			say("strip %s at z %.1f, barriers %d" % [r.strip, r.strip_z, r.get_child_count()])
			if Dev.has("shoot"): # a look at it from where the player would first see it
				if not got.has("cam"):
					var cam := Camera3D.new(); add_child(cam); cam.far = 6000.0
					cam.look_at_from_position(r.global_transform * Vector3(4.0, 3.2, -24.0), r.global_transform * Vector3(0, 0.8, 0)); cam.current = true
					got.cam = cam; mark = t
				if t - mark < 0.8: return
				if not got.has("shot"): got.shot = true; Dev.shot("block_" + String(isl.id)); mark = t - 0.2
				if t - mark < 0.5: return
			me.place(r.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3((r.strip.x + r.strip.y) * 0.5, 0.6, r.strip_z - 4.6)))
			me.linear_velocity = r.global_basis.z * 24.0
			drive.stop(); step = 3; mark = t
		3:
			drive.mode = RoadDriver.Mode.IDLE
			me.input.throttle = 0.5
			if me.spiked(): _end(true, "spiked, %d reported to the host" % ground.pursuit.stats.spiked)
			elif t - mark > 5.0: _end(false, "drove over the strip and kept the tyres")


func _emp(_dt: float, me: Car) -> void:
	if step == 0:
		drive = _driver(me); drive.wander(); drive.cruise = 24.0
		Heat.add(4.2, &"test", me.global_position); ground.pursuit._emp_t = 0.0
		step = 1; mark = t
	if ground.pursuit._emp_unit and not got.has("called"): got.called = t; say("EMP announced by %s at %.0f m" % [ground.pursuit._emp_unit.car.display_name, ground.pursuit._emp_unit.dist])
	if me.disabled(): _end(got.has("called"), "knocked out %.1f s after the warning, %.0f s into the chase" % [t - float(got.get("called", t)), t - mark])
	elif got.has("called") and ground.pursuit._emp_unit == null and not me.disabled() and t - float(got.called) > 3.2:
		notes.append("(one missed)"); got.erase("called"); ground.pursuit._emp_t = 0.0


func _gang(_dt: float, me: Car) -> void:
	if step == 0:
		drive = _driver(me); drive.wander(); drive.skill = 0.72
		ground.pursuit._gang_t = 0.0; step = 1; mark = t
	var pack := ground.pursuit.count(true)
	got.most = maxi(got.get("most", 0), pack)
	if step == 1 and pack > 0: step = 2; mark = t; got.armor = me.armor_ratio(); say("%d runners" % pack)
	for h in ground.pursuit.units:
		if h.gang and h.alive(): got.near = minf(got.get("near", INF), h.car.global_position.distance_to(me.global_position))
	if step == 2 and pack == 0:
		_end(Heat.level == 0 and not got.has("busted"), "%d runners for %.0f s, came within %.0f m, armour lost %.0f%%" % [got.most, t - mark, got.near, 100.0 * (float(got.armor) - me.armor_ratio())])


## The real thing: nobody reports sightings but the Lancers themselves. They must keep the pursuit alive for as long as they have us, and
## let go once we are far away.
func _lancers(_dt: float, me: Car) -> void:
	var law := AirDirector.instance.law if AirDirector.instance else null
	var s := Game.player.ship
	match step:
		0:
			Heat.add(2.4, &"test", me.global_position); step = 1; mark = t
		1:
			if t - mark < 1.0: return
			Game.player.load_up(); step = 2; mark = t
		2:
			if t - mark < 0.5: return
			Game.player.launch(); step = 3; mark = t
		3:
			if s: s.hull = maxf(s.hull, 100.0); s.input.throttle = 0.3
			if law.contact: got.with = float(got.get("with", 0.0)) + _dt
			if Heat.level == 0: return _end(false, "Heat ran out after %.0f s in the air, %.0f s of them with Lancers in contact" % [t - mark, got.get("with", 0.0)])
			if t - mark > 50.0:
				if float(got.get("with", 0.0)) < 20.0: return _end(false, "the Lancers had contact for only %.0f s" % got.get("with", 0.0))
				s.global_position += Vector3(0, 400, 0) + s.global_position.direction_to(Vector3(9000, 300, 9000)) * 6000.0
				step = 4; mark = t
		4:
			if s: s.hull = maxf(s.hull, 100.0)
			if Heat.level == 0: _end(true, "Lancers held the pursuit for %.0f s in contact, let go %.0f s after we were gone" % [got.with, t - mark])


func _air(_dt: float, me: Car) -> void:
	match step:
		0:
			Heat.add(2.4, &"test", me.global_position); step = 1; mark = t
		1:
			if t - mark < 1.0: return
			Game.player.load_up(); step = 2; mark = t
		2:
			if t - mark < 0.5: return
			Game.player.launch(); step = 3; mark = t
		3:
			if t - mark < 4.0: return
			got.level = Heat.level
			if Heat.level != 2 or Heat.air_targets().size() != 1: return _end(false, "after take-off: level %d, %d air targets, airborne %s" % [Heat.level, Heat.air_targets().size(), Heat.airborne])
			say("in the air: level %d state %d airborne %s" % [Heat.level, Heat.state, Heat.airborne]); got.airborne = Heat.airborne
			step = 4; mark = t
		4: # Lancers see us for ten seconds, then lose us
			if t - mark < 14.0:
				Heat.sight(Game.player.ship.global_position)
				if Heat.state != Heat.State.PURSUIT: _end(false, "a sighting from the air did not keep the pursuit going")
			else: step = 5; mark = t
		5:
			if Heat.state == Heat.State.CLEAR: _end(got.airborne, "level kept in the air, forgotten %.0f s after the last sighting" % (t - mark))
