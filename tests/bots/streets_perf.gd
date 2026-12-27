extends Node
## The full load on the host: 50 civilians and 14 police chasing a car at heat 5, then the same street with none of them. The difference,
## physics included, must stay under 3.5 ms a tick. Run it alone and at normal speed, or the numbers mean nothing.

const BUDGET := 3.5
var t := 0.0
var drive: RoadDriver
var full := []
var empty := []
var most := Vector2i.ZERO
var director := 0.0
var cleared := false


func _physics_process(dt: float) -> void:
	t += dt
	var me := Game.player.car
	var d := GroundDirector.instance
	if me == null or d == null: return
	if drive == null and t > 2.0:
		drive = RoadDriver.new(me, RoadNav.of(Game.world.island(Db.island_at(me.global_position)).roads))
		drive.polite = false; drive.skill = 0.7; drive.cruise = 32.0; drive.wander()
		d.traffic.least = Traffic.CAP; d.pursuit.least = Pursuit.MAX_UNITS
	if drive == null: return
	if t > 6.0 and t < 40.0 and Heat.level < 5: Heat.add(5.0, &"test", me.global_position)
	if not cleared:
		d.pursuit._spawn_t = minf(d.pursuit._spawn_t, 0.3)
		for s in d.pursuit.suspects: s.bust = 0.0          # nobody gets arrested during a load test
		drive.tick(dt)
		if drive.lost: drive.lost = false; drive._tries = 0; me.place(Game.player._safe); drive.wander()
	var now := Vector2i(d.traffic.people.size(), d.pursuit.count())
	if t > 25.0 and t < 40.0 and now.x >= 46 and now.y >= 12:
		full.append(_cost()); director += d.cost_ms; most = Vector2i(maxi(most.x, now.x), maxi(most.y, now.y))
	if t > 40.0 and not cleared:
		cleared = true
		Heat.clear()
		d.set_physics_process(false)
		for c: Car in Entities.all_of(&"car"):
			if c.owner_peer == 0: Entities.despawn(c.entity_id)
	if t > 43.0: empty.append(_cost())
	if t > 48.0:
		set_physics_process(false)
		if full.size() < 60: return Dev.finish(false, "never reached the full load: %d ticks, now %s" % [full.size(), now])
		full.sort(); empty.sort()
		var a: float = full[full.size() / 2]; var b: float = empty[empty.size() / 2]
		Dev.finish(a - b < BUDGET, "%d civilians and %d police: %.2f ms per tick (median of the worst tick each second), %.2f without them, so %.2f; the director itself %.2f" % [most.x, most.y, a, b, a - b, director / full.size()])


func _cost() -> float: return Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
