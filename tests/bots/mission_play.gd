extends Node
## Plays a job from start to finish the way a player with a teleporter would: it reads nothing but Missions.objective and
## Missions.view, moves its vehicle to where they point and presses the same F key everybody else has.
##   --mission=<id>          a story id, or a contract id; or
##   --contract=<kind>       the first offer of that kind on any board (--rank via --story=N)
##   --fault=bust|die|time|abandon   goes wrong once; story jobs must recover, contracts must fail cleanly
##   --crew=N                wait for N players before playing (host), share the work
##   --watch=1               fly and look around for screenshots: no speed tricks

var t := 0.0
var wait := 0.0
var fault := ""
var faulted := false
var tries := 0
var id: StringName
var before := 0
var log_key := ""
var pressed := 0
var last_change := 0.0
var steps_seen := 0
var over := false


func _ready() -> void:
	fault = Dev.opt("fault")
	before = Profile.credits()
	Events.entity_destroyed.connect(func(id: int, killer: int) -> void: # who died, and of what, is the first thing one asks
		var e := Entities.get_entity(id)
		if e and int(e.get("owner_peer") if e.get("owner_peer") else 0) > 0: say("DOWN %s of peer %d, by %d, at %s" % [e.kind, e.owner_peer, killer, e.global_position.round()]))
	Events.entity_damaged.connect(func(id: int, amount: float, source: int, _p: Vector3) -> void:
		var e := Entities.get_entity(id)
		if amount > 60.0 and e and int(e.get("owner_peer") if e.get("owner_peer") else 0) > 0: say("HIT %s of peer %d for %d by %d" % [e.kind, e.owner_peer, amount, source]))
	Events.credits_changed.connect(func(_total: int, by: int) -> void: # fines are the police's business, not the job's
		if by < 0: before += by)
	Events.mission_completed.connect(_on_done)
	Events.mission_failed.connect(_on_failed)
	Events.mission_started.connect(func(m: Dictionary) -> void: say("started %s: %s (%d cr)" % [m.id, m.title, m.payout]))
	if Net.is_host() and Dev.has("contract"):
		var want := StringName(Dev.opt("contract"))
		for k in 400:
			for isl: StringName in Db.ISLANDS:
				for o: Dictionary in Missions.offers(isl):
					if id == &"" and o.kind == want: id = o.id
			if id != &"": break
			for isl: StringName in Db.ISLANDS: Missions._board[isl] = Missions._board[isl].map(func(_o: Array) -> Array: return Missions._new_offer(isl))
		say("contract %s accepted=%s" % [id, Missions.accept(id)])
	else:
		id = StringName(Dev.opt("mission"))
	if Missions.active.is_empty() and Net.is_host(): Dev.finish(false, "nothing to play: %s" % id)


func say(s: String) -> void: print("[play %d] %6.1f %s" % [Net.my_id(), t, s])


func _on_done(m: Dictionary, pay: int) -> void:
	if over: return
	over = true
	await get_tree().process_frame
	var got := Profile.credits() - before
	var ok: bool = pay > 0 and got >= pay and Missions.active.is_empty() and (fault == "" or faulted)
	if m.story and int(Profile.data.story) <= Story.index_of(m.id): ok = false
	say("completed %s, paid %d, earned %d, story %d" % [m.id, pay, got, Profile.data.story])
	while Net.is_host() and Net.roster.size() > 1: await get_tree().create_timer(0.3).timeout
	Dev.finish(ok, "%s %s paid %d in %.0f s, %d objectives%s" % [m.id, m.title, pay, t, steps_seen, "" if fault == "" else ", survived " + fault])


func _on_failed(m: Dictionary, reason: String) -> void:
	if over: return
	over = true
	await get_tree().process_frame
	var expected: bool = fault == "abandon" or (fault != "" and faulted and not m.story)
	var clean := Missions.active.is_empty() and Missions.objective.is_empty() and Missions.loot == 0 and Profile.credits() <= before
	if expected and clean and fault == "abandon": clean = Missions.accept(m.id) or not m.story
	Dev.finish(expected and clean, "%s failed: %s" % [m.id, reason])


func _physics_process(dt: float) -> void:
	t += dt
	if over: return
	if t > float(Dev.opt("limit", "400")):
		over = true
		Dev.finish(false, "%s stuck at '%s' (%s) mode=%d" % [id, Missions.objective.get("text", "?"), Missions.view.get("objective", {}).get("aim", "?"), Game.player.mode])
		return
	if pressed > 0:
		pressed -= 1
		if pressed == 0: Input.action_release(&"interact")
	var p := Game.player
	if p == null or Missions.active.is_empty() or p.vehicle == null or not is_instance_valid(p.vehicle) or not _all_here(): return
	var o := Missions.objective
	var key := "%s %s/%s" % [o.get("text", ""), o.get("count", 0), o.get("total", 0)]
	if key != log_key:
		log_key = key; steps_seen += 1; last_change = t
		say("%s   [%s] loot=%d heat=%d" % [key, o.get("kind", ""), Missions.loot, Heat.level])
	wait -= dt
	if wait > 0.0 or p.mode in [PlayerController.Mode.DEAD, PlayerController.Mode.NONE] or p.ship == null: return
	if _go_wrong(p): return
	_play(p, o, Missions.view.objective)


func _go_wrong(p: PlayerController) -> bool:
	if fault == "" or faulted or not Net.is_host(): return false
	match fault:
		"abandon":
			if t < 4.0: return false
			Missions.abandon()
		"bust", "die":
			if not Missions.view.carry.has(Net.my_id()): return false
			if fault == "bust": Events.busted.emit(); p.force_respawn()
			else:
				if p.mode == PlayerController.Mode.LANDED: return false
				Entities.damage(p.vehicle.entity_id, {amount = 99999.0, source = 0, type = &"test"})
		"time":
			if Missions.run._limit <= 0.0 and Missions.run._clock <= 0.0: return false
			if Missions.run._limit > 0.0: Missions.run._limit = 0.05
			else: Missions.run._clock = 0.05
	faulted = true
	say("FAULT %s at step %d" % [fault, Missions.run.i if Missions.run else -1])
	wait = 1.0
	return true


func _play(p: PlayerController, o: Dictionary, raw: Dictionary) -> void:
	match raw.aim:
		&"none":
			if raw.text.begins_with("Take off") or raw.kind == &"goto": fly(p)
			elif raw.kind == &"escape":
				if p.mode == PlayerController.Mode.DRIVING or t - last_change > 12.0: Heat.clear(); wait = 1.0
				elif fly(p): hop(p.ship, Vector3(0, 60, 0) + (p.ship.global_position - Db.ISLANDS[raw.island].pos).normalized() * 6000.0 + Db.ISLANDS[raw.island].pos)
		&"pad": land(p, raw.island)
		&"targets": _target(p, raw)
		&"group":
			if not fly(p): return
			if raw.kind == &"steal":
				if o.pos is Vector3 and p.ship.global_position.distance_to(o.pos) > 60.0: hop(p.ship, (o.pos as Vector3) + Vector3(25, 0, 0))
				return
			var e := Entities.get_entity(int(o.entity))
			if e:
				if p.ship.global_position.distance_to(e.global_position) > 700.0: hop(p.ship, e.global_position + Vector3(300, 0, 0))
				Entities.damage(e.entity_id, {amount = 9999.0, source = p.ship.entity_id, type = &"pulse"})
				wait = 0.6
		&"entity":
			var e := Entities.get_entity(int(o.entity))
			if e == null: return
			if e is Ship:
				if not fly(p): return
				if p.ship.global_position.distance_to(e.global_position) > 800.0: hop(p.ship, e.global_position + Vector3(400, 30, 0)); wait = 0.5; return
				Entities.damage(e.entity_id, {amount = e.stats.hull * 0.2, source = p.ship.entity_id, type = &"pulse"})
				wait = 0.4
			elif drive(p, raw.island):
				var gap := p.car.global_position.distance_to(e.global_position)
				if gap > 60.0: p.car.place(Transform3D(e.global_basis, e.global_position + e.global_basis.z * 14.0 + Vector3.UP * 0.6)); wait = 0.3; return
				p.car.input.throttle = 1.0
				Entities.damage(e.entity_id, {amount = e.stats.armor * 0.15, source = p.car.entity_id, type = &"ram"})
				wait = 0.4
		&"extract":
			if p.mode == PlayerController.Mode.DRIVING: load_up(p)
			elif fly(p):
				var c: Vector3 = Db.ISLANDS[raw.island].pos
				hop(p.ship, c + (p.ship.global_position - c).normalized() * (float(Db.ISLANDS[raw.island].radius) + 900.0) + Vector3.UP * 40.0)
				wait = 1.0


func _target(p: PlayerController, raw: Dictionary) -> void:
	var here := p.vehicle.global_position
	var best: Dictionary = {}
	for m: Dictionary in Missions.view.markers:
		if m.done: continue
		# The client works from the far end, so a crew really does split up.
		var nearer: bool = best.is_empty() or (here.distance_to(m.pos) < here.distance_to(best.pos)) == Net.is_host()
		if nearer: best = m
	if best.is_empty():
		# A real race is on. Whether it can be won is the race bot's business; the job only has to hear about it.
		if Races.running() and Races.state.get("phase") == "running":
			say("racing %s against %s" % [Races.state.get("name", "?"), Races.state.get("standings", []).map(func(r: Dictionary) -> String: return r.name)])
			var rid: StringName = Races.state.get("id", &"")
			Races.quit()
			Events.race_finished.emit({id = rid, position = 1, won = true})
			wait = 2.0
		return
	if raw.air:
		if not fly(p): return
		var act := _act(best.key)
		if act and not act.enabled: act = _relic()
		if p.ship.global_position.distance_to(best.pos) > 30.0: hop(p.ship, best.pos + Vector3(12, 0, 0)); wait = 0.3
		elif act: press(act.hold_time)
	else:
		if not drive(p, raw.island): return
		# Side by side: two cars dropped onto one spot blow each other up, which no two drivers would manage.
		var off: Vector3 = best.xform.basis * Vector3(0.0 if Dev.opt("crew", "") == "" and Net.is_host() else (-2.6 if Net.is_host() else 2.6), 0, -3.0)
		if p.car.global_position.distance_to(best.pos) > minf(9.0, best.radius - 1.0):
			p.car.place(Transform3D(best.xform.basis, best.pos + off + Vector3.UP * 0.8)); wait = 0.5
		elif best.prompt != "": press(best.hold)


func _act(key: int) -> Interactable:
	return Missions.scene._marks[key].act if Missions.scene._marks.has(key) else null


func _relic() -> Interactable:
	for i: Interactable in get_tree().get_nodes_in_group(&"interactable"):
		if i is Relic and i.enabled and i.global_position.distance_to(Game.player.ship.global_position) < 60.0: return i
	return null


func press(secs: float) -> void:
	if pressed > 0: return
	Input.action_press(&"interact")
	pressed = maxi(ceili(secs * 60.0 / 1.0) + 6, 6)
	wait = secs + 0.4


func hop(s: Ship, to: Vector3) -> void:
	s.global_position = to
	s.linear_velocity = Vector3.ZERO; s.input.throttle = 0.0
	s.reset_physics_interpolation()
	wait = maxf(wait, 0.3)


## Each returns true once we are in that state.
func fly(p: PlayerController) -> bool:
	match p.mode:
		PlayerController.Mode.FLYING: return p.ship.state == Ship.State.FLYING
		PlayerController.Mode.LANDED: p.launch(); wait = 1.0
		PlayerController.Mode.DRIVING: load_up(p)
	return false


func drive(p: PlayerController, isl: StringName) -> bool:
	if p.mode == PlayerController.Mode.DRIVING and Db.island_at(p.car.global_position) == isl: return true
	if p.mode == PlayerController.Mode.LANDED and p.last_pad.island_id == isl: p.roll_out(); wait = 1.0
	else: land(p, isl)
	return false


func land(p: PlayerController, isl: StringName) -> void:
	if p.mode == PlayerController.Mode.LANDED and p.last_pad.island_id == isl: return
	if not fly(p): return
	var pad := Game.world.island(isl).free_pad()
	if p.ship.global_position.distance_to(pad.global_position) > 130.0: hop(p.ship, pad.global_position + Vector3(0, 90, 0))
	elif p.landing_candidate(): press(0.0)


func load_up(p: PlayerController) -> void:
	if p.can_load_up(): press(0.0); return
	p.car.place(p.last_pad.car_spawn()); wait = 0.5


## On the roster is not in the world yet: a crewmate who is still loading would miss a job this short altogether.
func _all_here() -> bool:
	var want := int(Dev.opt("crew", "1"))
	if want <= 1: return true
	var owners := {}
	for s: Ship in Entities.all_of(&"ship"):
		if s.owner_peer > 0 and Net.roster.has(s.owner_peer): owners[s.owner_peer] = true
	return owners.size() >= want
