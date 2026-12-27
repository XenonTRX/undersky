extends Node
## Forty fighters scrapping round islands, rocks and clouds for minutes on end. Counts who flies into the scenery and
## measures what all that thinking costs.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/air_brawl.gd --pos=0,900,0 --time=3 --secs=120     crashes
##   ... --time=1 --secs=12 --perf                                                                      cost per tick

const WHERE := [Vector3(900, 60, 700), Vector3(-1000, 40, -300), Vector3(-5200, 60, 1500), Vector3(4300, 560, -3500), Vector3(-3000, 380, -4700),
	Vector3(-2300, 60, -800), Vector3(5500, 120, 2600), Vector3(-900, -350, 5700), Vector3(-2600, -300, 4700), Vector3(1500, 60, 900)]
var t := 0.0
var scrapes := {}
var deaths_by_rock := 0
var kills := 0
var flown := 0.0
var opened := 0
var cost: Array[int] = []
var secs := 60.0
var worst := 0


class Bookend extends Node:
	var fn: Callable
	func _physics_process(_d: float) -> void: fn.call()


func _ready() -> void:
	AirAverage.true_steps()
	secs = float(Dev.opt("secs", "60"))
	var sky := AirDirector.instance
	sky.ambient = false
	for k in 2:
		var b := Bookend.new()
		b.process_physics_priority = -51 + k * 2
		b.fn = (func() -> void: opened = Time.get_ticks_usec()) if k == 0 else (func() -> void:
			var c := Time.get_ticks_usec() - opened
			if t > 3.0: cost.append(c); worst = maxi(worst, c))
		add_child(b)
	Events.entity_damaged.connect(func(id: int, amount: float, source: int, pos: Vector3) -> void:
		var s := Entities.get_entity(id) as Ship
		if s and s.owner_peer == 0 and source == 0 and s.state == Ship.State.FLYING:
			scrapes[id] = scrapes.get(id, 0.0) + amount
			var p: FighterPilot = AirDirector.instance.pilots.get(id)
			print("[brawl] %5.1f %s #%d hit scenery for %.0f at %s mode=%s v=%d off=%d detour=%s blocked=%s" % [t, s.build.id, id, amount, pos.round(), FighterPilot.Mode.keys()[p.mode] if p else "?", s._vel.length(), s.altitude_offset(), p.clock < p.detour_until if p else false, AirDirector.instance.map.blocked(pos)]))
	Events.entity_destroyed.connect(func(id: int, killer: int) -> void:
		if killer == 0 or killer == id: deaths_by_rock += 1; print("[brawl] #%d killed by scenery" % id)
		else: kills += 1)


func _physics_process(dt: float) -> void:
	t += dt
	var sky := AirDirector.instance
	var me := Game.player.ship
	if me: me.hull = me.stats.hull; me.energy = me.stats.energy; me.shield = me.stats.shield; me.input.level = false
	if not sky.map.ready(): return
	flown += dt * sky.pilots.size()
	if Engine.get_physics_frames() % 20 == 0 and sky.pilots.size() <= 36:
		var at: Vector3 = WHERE[randi() % WHERE.size()]
		if Dev.has("perf"): at = me.global_position + Vector3(randf_range(-900, 900), 0, randf_range(-900, 900)) # worst case: all of it near the player
		var skill := randf()
		var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var a := sky.make_squad({ids = [&"dart", &"dart"], pos = at + dir * 500.0, facing = -dir, skill = skill, moving = true, relentless = true, loot = 0, order = AirSquad.Order.GUARD})
		var b := sky.make_squad({ids = [&"lancer", &"lancer"], pos = at - dir * 500.0, facing = dir, skill = skill, faction = Tuning.FACTION_LAW, moving = true, relentless = true, order = AirSquad.Order.GUARD})
		a.quarry = b.pilots[0].ship.entity_id; b.quarry = a.pilots[0].ship.entity_id
	if t > secs:
		set_physics_process(false)
		cost.sort()
		var mean := 0.0
		var calm := cost.slice(0, cost.size() * 98 / 100) # the rest is the machine being busy elsewhere
		for c in calm: mean += c
		mean /= maxf(calm.size(), 1.0) * 1000.0
		print("[brawl] %.0f ship-minutes, %d kills, %d scraped, %d died on scenery | %d ships: %.2f ms per tick mean, %.2f median, %.2f p90, %.2f p99" % [flown / 60.0, kills, scrapes.size(), deaths_by_rock, sky.pilots.size(), mean, cost[cost.size() / 2] / 1000.0, cost[cost.size() * 9 / 10] / 1000.0, cost[cost.size() * 99 / 100] / 1000.0])
		Dev.finish(cost[cost.size() * 3 / 4] < 1500 if Dev.has("perf") else deaths_by_rock <= flown / 60.0 / 20.0, "brawl")
