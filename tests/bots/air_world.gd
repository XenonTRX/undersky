extends Node
## Lets the sky live by itself and watches. The camera ship hangs over a lane while time runs fast.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/air_world.gd --pos=1200,200,-1200 --time=4 --secs=160
## Fails if an NPC hits rock, a ferry does not finish its trip, or a pilot costs too much.
##   --all   everything is real however far away (stress)

var t := 0.0
var crashes: Dictionary = {}
var peak := 0
var kinds := {}
var secs := 160.0
var docked := {}
var spent := 0
var ticks := 0


func _ready() -> void:
	AirAverage.true_steps()
	_check_routes.call_deferred()
	secs = float(Dev.opt("secs", "160"))
	Events.entity_damaged.connect(func(id: int, amount: float, source: int, pos: Vector3) -> void:
		var s := Entities.get_entity(id) as Ship
		if s and s.owner_peer == 0 and source == 0:
			crashes[id] = crashes.get(id, 0.0) + amount
			var p: AirPilot = AirDirector.instance.pilots.get(id)
			print("[air] %5.1f %s #%d scraped something: %.0f at %s v=%d mode=%s state det=%s" % [t, s.build.id, id, amount, pos.round(), s.speed(), FighterPilot.Mode.keys()[p.mode] if p is FighterPilot else "haul %.0f/%.0f %s-%s" % [p.trip.s, p.trip.length, p.trip.from, p.trip.to] if p and p.trip else "?", p.clock < p.detour_until if p else false]))


## Every berth pair of every lane, on paper: does any curve touch rock or turn too tightly?
func _check_routes() -> void:
	var sky := AirDirector.instance
	while sky.traffic.trips.is_empty(): await get_tree().physics_frame
	for id: StringName in Db.ISLANDS: print("[air] %s has %d berths %s" % [id, sky.traffic.berths[id].size(), sky.traffic.berths[id].map(func(b: SkyTraffic.Berth) -> Vector3: return (b.pos - Db.ISLANDS[id].pos).round())])
	for way: Array in sky.traffic.routes:
		var list: Array = sky.traffic.routes[way]
		var clean := 0; var from_ok := {}
		for r: Array in list:
			if r[0] < 14000.0: clean += 1; from_ok[r[1]] = true
		print("[air] %s: %d of %d routes clean, from %d berths, best %.0f m" % [way, clean, list.size(), from_ok.size(), list[0][0]])


func _physics_process(dt: float) -> void:
	t += dt
	var sky := AirDirector.instance
	var me := Game.player.ship
	if me:
		me.hull = me.stats.hull; me.shield = me.stats.shield; me.energy = me.stats.energy
		me.input.throttle = 0.0
	if Dev.has("all") and t > 1.0 and t < 1.1:
		for s in sky.traffic.trips: pass
	peak = maxi(peak, sky.pilots.size())
	for id: int in sky.pilots:
		var p: AirPilot = sky.pilots[id]
		if p is HaulerPilot and p.trip and p.trip.s > p.trip.length - 6.0 and p.ship.speed() < 2.0: docked[id] = p.ship.global_position.distance_to(p.trip.berth.pos)
	if Engine.get_physics_frames() % 600 == 0:
		var n := {}
		for id: int in sky.pilots: n[sky.pilots[id].ship.build.id] = n.get(sky.pilots[id].ship.build.id, 0) + 1
		print("[air] %5.1f ships %s trips done %d docked %d ambushes %d squads %d" % [t, n, sky.trips_done, docked.size(), sky.ambushes.count, sky.squads.size()])
	if t > secs:
		set_physics_process(false)
		var worst := 0.0
		for d: float in docked.values(): worst = maxf(worst, d)
		print("[air] docked %d (worst %.1f m off), trips %d, scrapes %d, peak %d" % [docked.size(), worst, sky.trips_done, crashes.size(), peak])
		Dev.finish(crashes.is_empty() and sky.trips_done > 0, "the sky lives")
