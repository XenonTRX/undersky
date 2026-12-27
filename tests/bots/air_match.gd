extends Node
## Dogfights by the dozen: an average human in a starter Kestrel against each tier, far apart in an empty sky.
##   HEADLESS=1 tools/run.sh --scene=res://tests/bots/empty.tscn --bot=res://tests/bots/air_match.gd --time=4 --only=sloppy2
##   --n=12 matches per setup, --trace to follow one of them

const SETUPS := {
	&"sloppy2": {ids = [&"dart", &"dart"], skill = 0.1, want = [0.80, 1.0]},
	&"regular2": {ids = [&"dart", &"dart"], skill = 0.4, want = [0.6, 1.0]},
	&"veteran1": {ids = [&"dart"], skill = 0.7, want = [0.5, 1.0]},
	&"lancer1": {ids = [&"lancer"], skill = 0.35, law = true, want = [0.55, 1.0]},
	&"lancer2": {ids = [&"lancer", &"lancer"], skill = 0.5, law = true, want = [0.15, 0.8]},
	&"ace1": {ids = [&"lancer"], skill = 1.0, law = true, ace = true, want = [0.2, 0.7]},
	&"hulk1": {ids = [&"hulk"], skill = 0.4, want = [0.5, 1.0]},
}
var limit := 150.0

var sky: AirDirector
var fights: Array = []
var t := 0.0
var bad := 0
var why := {cone = 0.0, far = 0.0, pause = 0.0, early = 0.0, ok = 0.0}


func _ready() -> void:
	AirAverage.true_steps()
	seed(int(Dev.opt("seed", str(Time.get_ticks_usec()))))
	var root := Node3D.new()
	add_child(root)
	Entities.bind_world(root)
	sky = (load("res://game/ai/air_director.tscn") as PackedScene).instantiate()
	add_child(sky)
	sky.ambient = false
	limit = float(Dev.opt("limit", "150"))
	var only := Dev.opt("only", "sloppy2").split(",")
	var n := int(Dev.opt("n", "12"))
	var k := 0
	for name: String in only:
		var cfg: Dictionary = SETUPS[StringName(name)]
		for j in n:
			var at := Vector3(24000 + (k % 5) * 7000, 60, -14000 + (k / 5) * 7000)
			k += 1
			var me: Ship = Entities.spawn(&"ship", {build = Db.default_ship_build(&"kestrel"), faction = Tuning.FACTION_CREW, xform = Transform3D(Basis.IDENTITY, at)})
			me.linear_velocity = Vector3(0, 0, -60)
			var law: bool = cfg.get("law", false)
			var ids := sky.spawn_group({ids = cfg.ids, skill = cfg.skill, faction = Tuning.FACTION_LAW if law else Tuning.FACTION_PIRATE, target = me.entity_id, ace = cfg.get("ace", false),
				pos = at + Vector3(randf_range(-200, 200), randf_range(-60, 60), -900), facing = Vector3(0, 0, 1), relentless = false, moving = true, loot = 0})
			for p: AirPilot in sky.pilots.values():
				if p.ship.entity_id in ids: (p as FighterPilot).squad.hold_against(Tuning.FACTION_CREW, 9999.0)
			var human := AirAverage.new(me, sky)
			human.foes = func() -> Array: return ids.map(func(id: int) -> Ship: return Entities.get_entity(id) as Ship).filter(func(s: Ship) -> bool: return s != null)
			fights.append({setup = name, me = me, my_id = me.entity_id, ids = ids, human = human, end = 0.0, won = false, flips = 0, fire = {}, modes = {}, taken = 0.0, dealt = 0.0, first = {}, kills = {}})
	Events.entity_damaged.connect(_damaged)
	sky.convoy_lost.connect(func(_i: int) -> void: pass)


func _damaged(id: int, amount: float, source: int, _pos: Vector3) -> void:
	for f: Dictionary in fights:
		if f.end > 0.0: continue
		if id == f.my_id:
			f.taken += amount
			if source == 0 or source == id: f.crash = f.get("crash", 0.0) + amount
		elif id in f.ids:
			f.dealt += amount
			if not f.first.has(id): f.first[id] = t


func _physics_process(dt: float) -> void:
	t += dt
	var open := 0
	for f: Dictionary in fights:
		if f.end > 0.0: continue
		open += 1
		f.human.tick(dt)
		var left := 0
		for id: int in f.ids:
			var s := Entities.get_entity(id) as Ship
			if s == null or s.state == Ship.State.DEAD:
				if f.first.has(id) and not f.kills.has(id): f.kills[id] = t - f.first[id]
				continue
			left += 1
			var p: FighterPilot = sky.pilots.get(id)
			if p:
				var m: String = FighterPilot.Mode.keys()[p.mode]
				f.modes[m] = f.modes.get(m, 0.0) + dt
				if p.mode == FighterPilot.Mode.PURSUE and p.has_target():
					var gap := s.global_position.distance_to(p.target.global_position)
					var off := (-s.global_basis.z).dot(s.global_position.direction_to(p.target.global_position))
					why["cone" if off < p._cone else "far" if gap > p._reach else "pause" if not p._bursting else "early" if p.clock < p._first_shot else "ok"] += dt
				if p.gave_ground: left -= 1
				if Dev.has("trace") and f == fights[0] and Engine.get_physics_frames() % 30 == 0:
					print("[trace] %5.1f #%d %-8s d=%4d hull=%.2f e=%.2f v=%3d offnose=%3d stale=%.1f pr=%.1f | me hull %.2f sh %.2f" % [t, id, m, p.ship.global_position.distance_to(f.me.global_position), s.hull_ratio(), s.energy_ratio(), s.speed(),
						rad_to_deg((-s.global_basis.z).angle_to(s.global_position.direction_to(f.me.global_position))), p._stale, p._pressure, f.me.hull_ratio(), f.me.shield_ratio()])
				f.flips = maxi(f.flips, p.stats_flips)
				f.fire[id] = p.stats_fire
		if f.me.state == Ship.State.DEAD or left == 0 or t > limit:
			f.end = t
			f.won = left == 0 and f.me.state != Ship.State.DEAD
			f.draw = left > 0 and f.me.state != Ship.State.DEAD
			f.left = f.me.hull + f.me.shield
			for id: int in f.ids:
				if sky.pilots.has(id): sky.remove(id)
			f.me.input = ShipInput.new()
	if open == 0:
		set_physics_process(false)
		_report()


func _report() -> void:
	for name: String in Dev.opt("only", "sloppy2").split(","):
		var mine := fights.filter(func(f: Dictionary) -> bool: return f.setup == name)
		var wins := 0; var draws := 0; var time := 0.0; var left := 0.0; var taken := 0.0; var dealt := 0.0; var flips := 0; var fire := 0.0; var crash := 0.0
		var modes := {}
		var kills: Array = []
		for f: Dictionary in mine:
			kills.append_array(f.kills.values())
			wins += int(f.won); draws += int(f.draw); time += f.end; taken += f.taken; dealt += f.dealt; flips += f.flips
			for x: float in f.fire.values(): fire += x
			crash += f.get("crash", 0.0)
			if f.won: left += f.left / 680.0
			for m: String in f.modes: modes[m] = modes.get(m, 0.0) + f.modes[m]
		kills.sort()
		var n := float(mine.size())
		var sum := 0.0
		for m: String in modes: sum += modes[m]
		var line := ""
		for m: String in modes: line += " %s %d%%" % [m, 100.0 * modes[m] / sum]
		var rate := wins / n
		var want: Array = SETUPS[StringName(name)].want
		var ok: bool = rate >= want[0] and rate <= want[1]
		if not ok: bad += 1
		print("[match] %-9s human wins %d%% (want %d-%d%%), draws %d, %.0f s each, first hit to kill %.1f s (slowest %.1f, %d kills), health left %d%%, taken %.0f (crash %.0f), dealt %.0f, trigger %.1f s, flips %d |%s%s" % [name, 100 * rate, 100 * want[0], 100 * want[1], draws, time / n, kills[kills.size() / 2] if kills else 0.0, kills[-1] if kills else 0.0, kills.size(), 100 * left / maxf(wins, 1), taken / n, crash / n, dealt / n, fire / n, flips, line, "" if ok else "   <-- OFF"])
	print("[match] pursuit seconds: ", why)
	Dev.finish(bad == 0, "air matches")
