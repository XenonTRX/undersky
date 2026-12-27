extends Node
## Pictures for the README, staged in the running game at the highest quality, without the HUD unless --hud is given.
##   RES=1920x1080 tools/run.sh --pos=0,130,1900 --bot=res://tests/bots/postcard.gd --what=sky --out=/tmp/card
##   RES=1920x1080 tools/run.sh --mode=car --bot=res://tests/bots/postcard.gd --what=street --out=/tmp/card
## --pick=3,5 takes only those views.

var cam := Camera3D.new()
var isl: Island


func _ready() -> void:
	Settings.set_v(&"quality", 3); Settings.set_v(&"render_scale", 1.0)
	isl = Game.world.island(StringName(Dev.opt("island", "halcyon")))
	cam.far = 30000.0; cam.near = 0.1
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.world.add_child(cam)
	if not Dev.has("hud"):
		for h: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			h.process_mode = Node.PROCESS_MODE_DISABLED # it would show itself again
			h.visible = false
	await wait(1.5)
	await call(Dev.opt("what", "sky"))
	Dev.finish(true, "postcards taken")


func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func wanted(i: int) -> bool: return Dev.opt("pick") == "" or str(i) in Dev.opt("pick").split(",")


## Looks at a moving thing from a place that travels with it, for as long as it takes to settle, then takes the picture.
func shoot(n: Node3D, from: Vector3, to: Vector3, fov: float, secs: float, tag: String, level := false) -> void:
	cam.fov = fov; cam.make_current()
	var t := 0.0
	while t < secs:
		var xf := n.get_global_transform_interpolated()
		if level: xf.basis = Basis.looking_at((-xf.basis.z * Vector3(1, 0, 1)).normalized())
		cam.global_transform = Transform3D(Basis.looking_at(xf * to - xf * from), xf * from)
		await get_tree().process_frame
		t += get_process_delta_time()
	await Dev.shot(tag)


## A chase past the edge of the city, the sun behind it.
const SKY := [ # way from the island, m out, m up, heading off the island (rad), roll, camera from, camera to, fov
	[4.0, 1600.0, 150.0, 0.55, 0.45, Vector3(6.5, 2.6, 13.5), Vector3(-1.0, 1.6, -14.0), 62.0],
	[4.0, 1500.0, 120.0, 0.45, -0.4, Vector3(-7.0, 1.6, 12.5), Vector3(4.0, 2.4, -14.0), 66.0],
	[3.7, 1650.0, 170.0, 0.5, 0.55, Vector3(8.0, 3.6, 12.0), Vector3(-4.0, 0.6, -14.0), 58.0],
	[4.3, 1500.0, 140.0, 0.6, 0.35, Vector3(5.0, -1.2, 13.0), Vector3(0.0, 2.6, -14.0), 64.0],
]

func sky() -> void:
	var s := Game.player.ship
	for i in SKY.size():
		if not wanted(i): continue
		var v: Array = SKY[i]
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(v[0]) / 8.0)
		var ahead := (-out).rotated(Vector3.UP, v[3])
		var look := Basis.looking_at(ahead)
		s.global_transform = Transform3D(look * Basis(Vector3.BACK, v[4]), isl.global_position + out * float(v[1]) + Vector3.UP * float(v[2]))
		s.linear_velocity = ahead * 140.0; s._spin = Vector3.ZERO; s.energy = s.stats.energy
		s.input = ShipInput.new(); s.input.throttle = 1.0; s.input.boost = true
		s.reset_physics_interpolation()
		var foes: Array[Ship] = []
		for k in 2:
			var f: Ship = Entities.spawn(&"ship", {id = &"dart", faction = Tuning.FACTION_PIRATE, xform = Transform3D(look * Basis(Vector3.BACK, -0.7 + 1.1 * k), s.global_position + look * (Vector3(-20, 12, -95) if k == 0 else Vector3(26, 25, -160)))})
			f.linear_velocity = ahead * 140.0
			f.input.throttle = 1.0; f.input.boost = true
			foes.append(f)
		_fire(s, foes[0])
		await shoot(s, v[5], v[6], v[7], 1.0, "sky%d" % i, true)
		for f in foes:
			if is_instance_valid(f): Entities.despawn(f.entity_id)


func _fire(s: Ship, at: Ship) -> void:
	await wait(0.3)
	for i in 60:
		if not is_instance_valid(at): break
		s.energy = s.stats.energy
		s.input.fire = true; s.input.aim_point = at.global_position + Vector3(3, 5, 0) # close, but the picture needs them alive
		await get_tree().physics_frame


## The car sliding through town, seen from low behind or in front.
func street() -> void:
	var c := Game.player.car
	var roads := isl.roads.edges.filter(func(e: RoadGraph.Edge) -> bool: return e.length > 130.0 and e.kind in [&"street", &"highway"])
	var n := 0
	for i: int in [2, 4, 6, 8, 3, 7]:
		n += 1
		if not wanted(i): continue
		var e: RoadGraph.Edge = roads[i * roads.size() / 12]
		var k := e.points.size() / 3
		var dir := e.points[k].direction_to(e.points[k + 1])
		var side := 1.0 if i % 4 == 0 else -1.0
		c.place(Transform3D(Basis.looking_at(dir), e.points[k] + Vector3.UP * 0.5))
		await wait(0.25)
		c.linear_velocity = dir * 25.0
		await get_tree().physics_frame
		c.input = CarInput.new(); c.input.throttle = 1.0; c.input.steer = side; c.input.handbrake = true
		_drift(c, side)
		cam.fov = 60.0; cam.make_current()
		var from := Vector3(side * 3.0, 1.25, 6.4) if n <= 4 else Vector3(side * 3.4, 0.9, -6.4)
		var t := 0.0
		var shots := 0
		while shots < 2: # the camera follows the way it goes, not the way it points
			var xf := c.get_global_transform_interpolated()
			var way := c.linear_velocity * Vector3(1, 0, 1)
			xf.basis = Basis.looking_at(way.normalized() if way.length() > 3.0 else dir)
			cam.global_transform = Transform3D(Basis.looking_at(xf * Vector3(0, 0.9, 0) - xf * from), xf * from)
			await get_tree().process_frame
			t += get_process_delta_time()
			if t > 0.65 + 0.3 * shots:
				await Dev.shot("street%d%s" % [i, "ab"[shots]]); shots += 1


func _drift(c: Car, side: float) -> void:
	await wait(0.35)
	c.input.handbrake = false; c.input.nitro = true
	await wait(0.35)
	c.input.steer = -side * 0.4
