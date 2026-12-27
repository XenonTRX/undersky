extends Node
## A scripted getaway driver. Reports heat --heat=N at the car and tries to lose the police with --skill=0.72 of the car's grip
## (0.72 is somebody who can drive; 0.9 is somebody good), turning off whenever it can. Prints how it went.
##   --until=clear|busted   what counts as success     --stop   just stands there    --secs=150   --seed=N  --shoot=N screenshots every N s
var t := 0.0
var chase := 0.0
var drive: RoadDriver
var cleared := -1.0
var busts := 0; var searches := 0
var near_sum := 0.0; var near_n := 0; var close_s := 0.0; var hits := 0; var hit_max := 0.0
var top := 0.0; var speed_sum := 0.0; var unit_max := 0; var level_max := 0; var bust_max := 0.0
var flips := 0.0; var police_off := 0; var police_n := 0; var police_slow := 0
var started := false
var shot_t := 0.0
var moves := {}
var cost := 0.0
var log_t := 0.0
var lines := 0


var think_t := 0.0
var hiding := false
var hidden_now := false
var hides := 0
var gadgets := 0


func _ready() -> void:
	seed(int(Dev.opt("seed", "1")))
	if Dev.has("car"): # e.g. --car=ronin --stage=2
		var b := Db.default_car_build(StringName(Dev.opt("car")))
		if Dev.has("gadget"): b.gadget = StringName(Dev.opt("gadget"))
		for k: String in b.upgrades: b.upgrades[k] = int(Dev.opt("stage", "0"))
		Profile.data.cars[StringName(Dev.opt("car"))] = b
		Profile.data.active_car = StringName(Dev.opt("car"))
		Events.loadout_changed.emit()
	Events.radio_started.connect(func(l: Dictionary) -> void:
		lines += 1
		if Dev.has("verbose") or Dev.has("radio"): print("  %5.1f %s: %s" % [chase, l.who, l.text]))
	Events.busted.connect(func() -> void: busts += 1)
	Events.pursuit_state_changed.connect(func(s: int) -> void:
		if s == Heat.State.COOLDOWN: searches += 1
		if s == Heat.State.CLEAR and started and cleared < 0.0: cleared = chase
		if Dev.has("verbose"): print("  %5.1f state %d level %d" % [chase, s, Heat.level]))


func _physics_process(dt: float) -> void:
	t += dt
	var me := Game.player.car
	var d := GroundDirector.instance
	if me == null:
		if started and busts > 0: _done()
		return
	if t < 4.0 and drive == null: # let the streets fill up
		return
	if drive == null:
		drive = RoadDriver.new(me, RoadNav.of(Game.world.island(Db.island_at(me.global_position)).roads))
		drive._rng.seed = int(Dev.opt("seed", "1"))
		drive.polite = false; drive.nerve = 0.85; drive.skill = float(Dev.opt("skill", "0.72")); drive.cruise = 90.0; drive.nitro = true; drive.restless = 0.8
		drive.wander()
		me.hit_something.connect(func(j: float, o: Node) -> void:
			if o is Car and j > 6000.0: hits += 1; hit_max = maxf(hit_max, j))
	if not started and t > 8.0:
		started = true
		Heat.add(float(Dev.opt("heat", "2")), &"test", me.global_position)
	if Dev.has("stop") and started: drive.stop()
	elif Dev.has("clever") and started: _think(dt, me, d)
	drive.tick(dt)
	if drive.lost:
		drive.lost = false; drive._tries = 0; me.place(Game.player._safe); drive.wander()
	if not started: return
	chase += dt
	speed_sum += me.speed() * dt; top = maxf(top, me.speed())
	level_max = maxi(level_max, Heat.level); bust_max = maxf(bust_max, Heat.bust); cost = maxf(cost, d.cost_ms)
	if me.global_basis.y.y < 0.4: flips += dt
	var near := INF
	for h in d.pursuit.units:
		if not h.alive() or h.job == Hunter.Job.PATROL: continue
		var q := h.car.global_position.distance_to(me.global_position)
		near = minf(near, q)
		if int(chase * 60.0) % 15 == 0:
			police_n += 1
			moves[Hunter.Move.keys()[h.move] if h.job == Hunter.Job.HUNT else Hunter.Job.keys()[h.job]] = int(moves.get(Hunter.Move.keys()[h.move] if h.job == Hunter.Job.HUNT else Hunter.Job.keys()[h.job], 0)) + 1
			if h.job == Hunter.Job.HUNT and h.car.linear_velocity.length() < 2.0 and me.speed() > 10.0: police_slow += 1
			var w := h.drive.nav.locate(h.car.global_position, Vector3.FORWARD, 60.0)
			if w.is_empty() or float(w.dist) > h.drive.nav.width(w.hop) * 0.5 + 5.0:
				police_off += 1
				if Dev.has("verbose") and int(chase * 60.0) % 60 == 0: print("        off road %s at %s job %s/%s role %d v %.1f road dist %.1f dy %.1f tries %d lost %s fwd %s" % [h.car.display_name, h.car.global_position.round(), Hunter.Job.keys()[h.job], Hunter.Move.keys()[h.move], h.role, h.car.linear_velocity.length(), w.get("dist", 99.0), h.car.global_position.y - (w.pos.y if w.has("pos") else me.global_position.y), h.drive._tries, h.drive.lost, h.car.input.throttle])
	unit_max = maxi(unit_max, d.pursuit.count())
	if near < INF: near_sum += near * dt; near_n += 1
	if near < 25.0: close_s += dt
	log_t += dt
	if Dev.has("verbose") and log_t > float(Dev.opt("every", "3")):
		log_t = 0.0
		print("        me: %s seg %d/%d cap %.0f hold %.0f off %.1f tries %d rev %s dis %s thr %.1f brk %.1f steer %.1f goal %s fin %s" % [me.global_position.round(), drive.seg, drive.pts.size(), drive.caps[drive.seg] if drive.seg < drive.caps.size() else -1.0, drive.hold, drive.off_line, drive._tries, drive.backing_out(), me.disabled(), me.input.throttle, me.input.brake, me.input.steer, (drive.pts[drive.pts.size() - 1] as Vector3).round(), drive.finished])
		print("  %5.1f v %4.1f near %5.1f lv %d+%.2f st %d ev %.2f bust %.2f units %s" % [chase, me.speed(), near, Heat.level, Heat.progress, Heat.state, Heat.evade, Heat.bust, d.pursuit.units.map(func(h: Hunter) -> String: return "%s:%s:%d@%d" % [Hunter.Role.keys()[h.role].left(2), (Hunter.Move.keys()[h.move] if h.job == Hunter.Job.HUNT else Hunter.Job.keys()[h.job]), int(h.dist), int(h.car.linear_velocity.length())])])
		for h in d.pursuit.units:
			if h.alive() and h.job == Hunter.Job.HUNT and h.car.linear_velocity.length() < 2.0 and h.dist > 20.0:
				var r := h.drive
				print("        stalled %s at %s age %.0f mode %d seg %d/%d cap %.0f hold %.1f limit %.0f by %s off %.1f tries %d stuck %.1f rev %s in %.1f/%.1f gnd %d up %.1f dis %s" % [h.car.display_name, h.car.global_position.round(), d.time - h.born, r.mode, r.seg, r.pts.size(), r.caps[r.seg] if r.seg < r.caps.size() else -1.0, r.hold, r.limit, r.blocked_by.display_name if is_instance_valid(r.blocked_by) else "-", r.off_line, r._tries, r.stuck_for, r.backing_out(), h.car.input.throttle, h.car.input.brake, h.car.grounded, h.car.global_basis.y.y, h.car.disabled()])
	if Dev.has("shoot"):
		shot_t += dt
		if shot_t > float(Dev.opt("shoot")): shot_t = 0.0; Dev.shot("%05.1f" % chase)
	if cleared >= 0.0 or chase > float(Dev.opt("secs", "150")): _done()


## What a player who knows the island does: runs for the emptier side of it, turns off when the law is close behind, and once
## out of sight heads for the nearest hideout and sits there with the lights off.
func _think(dt: float, me: Car, d: GroundDirector) -> void:
	think_t -= dt
	if Dev.has("gadget") and Car.now() > me.gadget_ready_at and d.pursuit.units.any(func(h: Hunter) -> bool: return h.alive() and h.sees and h.dist < 110.0): me.input.gadget = true; gadgets += 1
	var isl := Game.world.island(Db.island_at(me.global_position))
	if Heat.state == Heat.State.COOLDOWN:
		var best := INF; var spot := Vector3.ZERO
		for x: Transform3D in isl.places(&"hideout"):
			var q := x.origin.distance_to(me.global_position)
			for h in d.pursuit.units: # not one the police are standing in front of
				if h.alive() and h.car.global_position.distance_to(x.origin) < minf(q, 90.0): q += 300.0
			if q < best: best = q; spot = x.origin
		if best < 13.0:
			drive.stop()
			if me.speed() < 2.0 and not hidden_now: hidden_now = true; hides += 1; Heat.to_host(&"hide")
			return
		hidden_now = false
		if best < 420.0:
			if not hiding or drive.finished or think_t <= 0.0: drive.go(spot, 3.0); think_t = 4.0
			hiding = true
			return
	elif hiding: think_t = 0.0
	hiding = false; hidden_now = false
	if think_t > 0.0 and not drive.finished and drive.mode == RoadDriver.Mode.GO: return
	think_t = 9.0
	var score := -INF; var goal := Vector3.ZERO
	var g := isl.roads
	for i in 24:
		var n := g.nodes[drive._rng.randi() % g.nodes.size()]
		var far := n.distance_to(me.global_position)
		if far < 220.0 or far > 900.0: continue
		var v := (n - me.global_position).normalized().dot(me.linear_velocity.normalized() if me.speed() > 6.0 else -me.global_basis.z) * 200.0
		for h in d.pursuit.units:
			if h.alive(): v -= 9000.0 / maxf(h.car.global_position.distance_to(n), 40.0) + (60.0 if (h.car.global_position - me.global_position).normalized().dot((n - me.global_position).normalized()) > 0.8 and h.dist < 200.0 else 0.0)
		if v > score: score = v; goal = n
	if score > -INF: drive.go(goal, 25.0)


func _done() -> void:
	set_physics_process(false)
	var want := Dev.opt("until", "clear")
	var ok := cleared >= 0.0 and busts == 0 if want == "clear" else busts > 0
	var n := maxf(police_n, 1.0)
	Dev.finish(ok, "heat %s seed %s: %s after %.0f s, max heat %d, lost sight %dx, mean speed %.0f top %.0f, nearest unit avg %.0f m, within 25 m %.0f s, hits %d (max %.0fk), bust max %.2f, units max %d, wrecked %d, pits %d, blocks %d, spiked %d, hides %d, gadget %d, radio %d, off road %.1f%%, stalled %.1f%%, armor %.0f%%, director %.2f ms, moves %s" % [
		Dev.opt("heat", "2"), Dev.opt("seed", "1"), "BUSTED" if busts > 0 else "clear" if cleared >= 0.0 else "still going", chase, level_max, searches, speed_sum / maxf(chase, 0.1), top,
		near_sum / maxf(near_n / 60.0, 0.01), close_s, hits, hit_max / 1000.0, bust_max, unit_max, GroundDirector.instance.pursuit.stats.wrecked, GroundDirector.instance.pursuit.stats.pits, GroundDirector.instance.pursuit.stats.blocks, GroundDirector.instance.pursuit.stats.spiked, hides, gadgets, lines,
		100.0 * police_off / n, 100.0 * police_slow / n, 100.0 * (Game.player.car.armor_ratio() if Game.player.car else 0.0), cost, moves])
