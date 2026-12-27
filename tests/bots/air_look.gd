extends Node
## Photographs life in the sky: a ferry at its berth, a freighter with escorts, a dogfight and the law, as the player sees them.
##   tools/run.sh --mode=ship --pos=0,300,1500 --bot=res://tests/bots/air_look.gd --out=/tmp/air --max=80
var t := 0.0
var cam: Camera3D
var human: AirAverage
var ids: Array = []


func _ready() -> void:
	AirDirector.instance.ambushes.limit = 99.0
	_go.call_deferred()


func wait(s: float) -> void: await get_tree().create_timer(s).timeout


func _look_at(s: Ship, off: Vector3) -> void:
	if cam == null:
		cam = Camera3D.new(); cam.far = 20000.0; cam.fov = 60.0
		add_child(cam)
	cam.global_position = s.global_transform * off
	cam.look_at(s.global_position)
	cam.make_current()


func _go() -> void:
	var sky := AirDirector.instance
	while sky.traffic.trips.is_empty(): await wait(0.2)
	var me := Game.player.ship
	for t2 in sky.traffic.trips: # put one of each where it can be seen
		if t2.kind == &"ferry" and t2.ship_id == 0:
			t2.s = t2.length - 40.0
			me.global_position = t2.curve.sample_baked(t2.length) + Vector3(0, 60, 0) + t2.berth.out * 420.0
			me.reset_physics_interpolation()
			break
	await wait(9.0)
	for t2 in sky.traffic.trips:
		var s := sky.ship_of(t2.ship_id)
		if s and t2.kind == &"ferry" and s.speed() < 4.0:
			_look_at(s, Vector3(120, 45, -130))
			await wait(0.4)
			Dev.shot("ferry"); print("[look] ", s.display_name, " at ", t2.to)
			break
	await wait(0.4)
	var f := sky.ship_of(sky.convoy(&"halcyon", &"cinder", {start = 0.4, escorts = 2}))
	me.global_position = f.global_position + Vector3(0, 80, 260)
	me.reset_physics_interpolation()
	await wait(2.5)
	_look_at(f, Vector3(90, 40, -120))
	await wait(0.3)
	Dev.shot("freighter")
	await wait(0.3)
	cam.queue_free(); cam = null
	if Game.player.has_method("ship_camera"): Game.player.call("ship_camera")
	sky.dismiss(f.entity_id)
	me.global_position = Vector3(1500, 200, -2600)
	me.look_at(me.global_position + Vector3(0, 0, -1))
	me.reset_physics_interpolation()
	ids = sky.spawn_group({ids = [&"dart", &"dart", &"hulk"], skill = &"regular", target = me.entity_id, pos = me.global_position + Vector3(60, 40, -900), facing = Vector3(0, 0, 1), relentless = true, stopper = true})
	human = AirAverage.new(me, sky)
	human.foes = func() -> Array: return ids.map(func(id: int) -> Ship: return Entities.get_entity(id) as Ship).filter(func(s: Ship) -> bool: return s != null)
	for k in 5:
		await wait(3.5)
		Dev.shot("fight%d" % k)
	for id: int in ids:
		if sky.pilots.has(id): sky.remove(id)
	Heat.add(3, &"test", me.global_position)
	await wait(6.0)
	ids = sky.pilots.keys().filter(func(id: int) -> bool: return sky.pilots[id].ship.faction == Tuning.FACTION_LAW)
	for k in 3:
		await wait(3.0)
		Dev.shot("law%d" % k)
	Dev.finish(true, "pictures taken")


func _physics_process(dt: float) -> void:
	if human == null: return
	var me := Game.player.ship
	me.hull = me.stats.hull; me.shield = maxf(me.shield, me.stats.shield * 0.4)
	human.tick(dt)
