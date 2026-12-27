extends Node
## Walks a camera round the player's own car, parked and rolling, for judging wheels, stance, lights and paint.
##   --mode=car --car=stray --decal=stripes --roll (drives slowly instead of standing)
var t := 0.0
var c: Car
var cam: Camera3D
var step := 0
const VIEWS := [[Vector3(4.2, 1.1, -3.6), "front34"], [Vector3(4.6, 0.7, 0.2), "side"], [Vector3(3.0, 1.0, 4.6), "rear34"], [Vector3(1.9, 0.45, 2.6), "wheel"]]

func _ready() -> void:
	if Dev.has("car"):
		var id := StringName(Dev.opt("car"))
		Profile.data.cars[id] = Db.default_car_build(id)
		Profile.data.active_car = id
	Profile.edit_car(func(b: Dictionary) -> void: b.decal = StringName(Dev.opt("decal", "none")); b.rim = int(Dev.opt("rim", "0")); b.finish = StringName(Dev.opt("finish", "gloss")); b.neon_on = not Dev.has("dark"))

func _process(d: float) -> void:
	if Game.player.car == null or Game.player.mode != PlayerController.Mode.DRIVING: return
	if c == null:
		c = Game.player.car
		cam = Camera3D.new(); cam.fov = 42.0; cam.near = 0.1; cam.far = 8000.0
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		Game.world.add_child(cam)
		for i in 4:
			var w: MeshInstance3D = CarLook.wheels(c.model)[i]
			print("[look] wheel %d %s %s visible %s" % [i, w.global_position - c.global_position, w.mesh.get_aabb().size, w.is_visible_in_tree()])
	t += d
	if Dev.opt("hide") == "heads": c.fx._heads.light_energy = 0.0
	c.input.throttle = (0.25 if c.speed() < 7.0 else 0.0) if Dev.has("roll") else 0.0
	if t < 1.5: return
	if step < VIEWS.size():
		cam.make_current()
		var xf := c.get_global_transform_interpolated()
		var p: Vector3 = xf * (VIEWS[step][0] as Vector3)
		cam.global_transform = Transform3D(Basis.looking_at(xf * Vector3(0.0 if step != 3 else 0.8, 0.45, 0.0 if step != 3 else 1.2) - p), p)
		if fmod(t, 1.0) > 0.8:
			t += 0.2; Dev.shot(VIEWS[step][1]); step += 1
	elif t > 6.5:
		Game.player.camera.make_current()
		if step == VIEWS.size() and t > 7.0: step += 1; Dev.shot("chase")
		if t > 7.6: set_process(false); Dev.finish(true, "looked; wheel 2 at %s" % (CarLook.wheels(c.model)[2].global_position - c.global_position))
