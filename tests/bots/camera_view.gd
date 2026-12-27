extends Node
## How much road the car hides from its own driver. Parks the car on a straight, flat bit of road and works out, straight
## ahead, how far in front of the nose the road comes into sight over the roof; with a window it takes a picture too.
##   tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/camera_view.gd --car=stray --profile=cam --out=/tmp/cam

const MOST := 14.0       ## m of road in front of the bumper a driver can do without

func _ready() -> void:
	var id := StringName(Dev.opt("car", "stray"))
	Profile.data.cars[id] = Db.default_car_build(id)
	Profile.data.active_car = id
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	await get_tree().create_timer(1.5).timeout
	var c := Game.player.car
	var spot := _flat(c.global_position)
	var cam := Game.player.camera
	var bad := []
	for v: int in [CarCameraRig.View.CHASE, CarCameraRig.View.FAR]:
		CarCameraRig.view = v as CarCameraRig.View
		c.place(spot)
		CarCameraRig.snap(cam, c)
		await get_tree().create_timer(2.5).timeout
		await Dev.shot("%s_%s" % [c.build.id, ["near", "far"][v]])
		var eye := c.global_transform.affine_inverse() * cam.global_position
		var box := CarLook.bounds(c.model)
		var flattest := INF            # drop per metre of the lowest sight line that clears the car
		for mi in ModelLib.meshes(c.model):
			if not mi.is_visible_in_tree() or mi.name == "pool" or String(mi.name).begins_with("spin_"): continue
			var to := c.global_transform.affine_inverse() * mi.global_transform
			for p in mi.mesh.get_faces():
				p = to * p
				if absf(p.x) < 0.5 and p.z < eye.z - 0.5: flattest = minf(flattest, (eye.y - p.y) / (eye.z - p.z))
		var seen := (eye.y / flattest - eye.z) + box.position.z if flattest > 0.0 else INF
		print("[cam] %-8s %s roof %.2f m, eye %.2f m up %.1f m back, tilted %.1f deg: road in sight from %.0f m ahead of the nose" % [c.build.id, ["near", "far "][v],
			box.end.y, eye.y, eye.z, rad_to_deg(asin(-cam.global_basis.z.y)), seen])
		if seen > MOST: bad.append(["near", "far"][v])
	CarCameraRig.view = CarCameraRig.View.BONNET
	c.place(spot)
	await get_tree().create_timer(2.5).timeout
	await Dev.shot("%s_hood" % c.build.id)
	CarCameraRig.view = CarCameraRig.View.CHASE
	Dev.finish(bad.is_empty(), "the road ahead is in sight" if bad.is_empty() else "hidden from the %s view" % " and ".join(bad))


## A straight and level stretch near p.
func _flat(p: Vector3) -> Transform3D:
	var g := Game.world.island(&"halcyon").roads
	var best := Transform3D.IDENTITY
	var score := INF
	for e in g.edges:
		for i in range(4, e.points.size() - 8):
			var a: Vector3 = e.points[i]; var b: Vector3 = e.points[i + 6]
			var bend: float = 1.0 - a.direction_to(e.points[i + 3]).dot(a.direction_to(b))
			var s: float = bend * 4000.0 + absf(a.y - b.y) * 40.0 + a.distance_to(p) * 0.01
			if s < score and a.distance_to(b) > 40.0: score = s; best = Transform3D(Basis.looking_at(a.direction_to(b)), a + Vector3.UP * 0.6)
	return best
