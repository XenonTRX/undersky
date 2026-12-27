extends Node
## Two peers in one sky: both must see the same NPCs, in the same places, and the same ones dying.
##   P=$RANDOM; HEADLESS=1 tools/run.sh --host --port=$P --profile=ah --bot=res://tests/bots/air_peers.gd --out=/tmp/peers &
##   HEADLESS=1 tools/run.sh --join=127.0.0.1 --port=$P --profile=ac --bot=res://tests/bots/air_peers.gd --out=/tmp/peers
## Each side notes what it sees against the wall clock; the host compares at the end.
const SECS := 30.0
var t := 0.0
var next := 0.0
var notes: Array = []
var dead := {}
var spawned := false


func _ready() -> void:
	Events.entity_destroyed.connect(func(id: int, _k: int) -> void: dead[str(id)] = true)


func _physics_process(dt: float) -> void:
	if Game.player == null or Game.player.ship == null: return
	var me := Game.player.ship
	if me.state == Ship.State.LANDED: Game.player.launch()
	if Net.roster.size() < 2 and t == 0.0: return
	t += dt
	me.input.throttle = 0.35
	if Net.is_host():
		me.hull = me.stats.hull; me.shield = me.stats.shield
		if not spawned and t > 4.0:
			spawned = true
			AirDirector.instance.spawn_group({ids = [&"dart", &"dart", &"hulk"], skill = &"regular", target = me.entity_id, pos = me.global_position + Vector3(0, 250, 1300), relentless = true, tag = &"two"})
			AirDirector.instance.convoy(&"halcyon", &"cinder", {start = 0.2, escorts = 2, tag = &"mail"})
		if t > 20.0 and dead.is_empty():
			for id: int in AirDirector.instance.pilots:
				if AirDirector.instance.pilots[id].ship.faction == Tuning.FACTION_PIRATE:
					Entities.damage(id, {amount = 9000.0, source = me.entity_id, pos = me.global_position, type = &"pulse"})
					break
	var now := Time.get_unix_time_from_system()
	if now > next:
		next = now + 0.1
		var here := {}
		for s: Ship in Entities.all_of(&"ship"):
			if s.owner_peer == 0 and s.state == Ship.State.FLYING: here[str(s.entity_id)] = [s.global_position.x, s.global_position.y, s.global_position.z, s.display_name, String(s.faction), s.speed()]
		notes.append([now, here])
	if t > SECS:
		set_physics_process(false)
		var f := FileAccess.open(Dev.opt("out") + ("_host" if Net.is_host() else "_client"), FileAccess.WRITE)
		f.store_string(JSON.stringify([notes, dead.keys()]))
		f.close()
		if not Net.is_host():
			await get_tree().create_timer(1.0).timeout
			Dev.finish(notes.size() > 100, "client took %d notes" % notes.size())
			return
		await get_tree().create_timer(6.0).timeout
		_compare()


func _compare() -> void:
	var path := Dev.opt("out") + "_client"
	if not FileAccess.file_exists(path):
		Dev.finish(false, "no notes from the client")
		return
	var other: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	var mine: Array = JSON.parse_string(JSON.stringify([notes, dead.keys()]))
	var off: Array = []
	var ids := {}
	var missing := 0
	var wrong := 0
	var total := 0
	var k := 0
	for n: Array in other[0]:
		while k < mine[0].size() - 1 and mine[0][k + 1][0] <= n[0]: k += 1
		if absf(mine[0][k][0] - n[0]) > 0.12 or n[0] - other[0][0][0] < 3.0: continue
		for id: String in mine[0][k][1]:
			var a: Array = mine[0][k][1][id]
			total += 1
			if not n[1].has(id):
				missing += 1
				continue
			var b: Array = n[1][id]
			ids[id] = a[3]
			if a[3] != b[3] or a[4] != b[4]: wrong += 1
			off.append(Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2])))
	off.sort()
	var ok: bool = off.size() > 300 and missing < total * 0.03 and wrong == 0 and off[int(off.size() * 0.95)] < 45.0 and mine[1].size() > 0 and mine[1] == other[1]
	Dev.finish(ok, "%d NPCs in %d pairs of notes: apart %.1f m median, %.1f m p95, %.1f m worst; missing %d, mislabelled %d; dead on host %s, on client %s" % [ids.size(), total, off[off.size() / 2] if off else -1.0, off[int(off.size() * 0.95)] if off else -1.0, off[-1] if off else -1.0, missing, wrong, mine[1], other[1]])
