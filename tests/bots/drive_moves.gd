extends Node
## Drives set pieces the way a keyboard does (steering is only ever -1, 0 or 1) and says whether they felt right.
##   --move=lap|slalom|circle|wall|jump|ram|gadgets|show   --car=stray|ronin|magnate|seraph   plus --decal --finish --rim
## Takes its own screenshots at the interesting moments when run with a window.
## A crash or a hit fails nothing by itself; each move states what it checks.

var move := "circle"
var c: Car
var t := 0.0
var steer := 0.0
var gas := 1.0
var brake := 0.0
var hand := false
var nitro := false
var gadget := false
var stage := 0
var mark := {}
var log_t := 0.0
var home := Vector3(-300, 0.05, 300)
var path: PackedVector3Array
var at := 0
var others: Array[Car] = []
var peak := {}


func _ready() -> void:
	move = Dev.opt("move", "circle")
	if Dev.has("car"):
		var id := StringName(Dev.opt("car"))
		Profile.data.cars[id] = Db.default_car_build(id)
		Profile.data.active_car = id
	Profile.edit_car(func(b: Dictionary) -> void:
		b.decal = StringName(Dev.opt("decal", String(b.decal)))
		b.finish = StringName(Dev.opt("finish", String(b.finish)))
		b.rim = int(Dev.opt("rim", str(b.rim)))
		if Dev.has("paint"): b.paint = Color(Dev.opt("paint"))
		if Dev.has("gadget"): b.gadget = StringName(Dev.opt("gadget")))


func _physics_process(d: float) -> void:
	if Game.player.car == null or Game.player.mode != PlayerController.Mode.DRIVING:
		return
	if c != Game.player.car:
		c = Game.player.car
		c.place(Transform3D(Basis.IDENTITY, home))
		Game.player.camera.follow(c)
		t = 0.0
		Events.drift_scored.connect(func(p: int, total: int) -> void: print("[move] drift banked %d (total %d) nitro %.1f" % [p, total, c.nitro]))
		Events.near_miss.connect(func() -> void: print("[move] near miss"); mark.near = true)
		Events.airtime.connect(func(s: float) -> void: print("[move] airtime %.2f" % s); mark.air = s)
		c.hit_something.connect(func(j: float, o: Node) -> void: print("[move] %.1f hit %s, %.0f N*s, armour %.0f" % [t, o.name, j, c.armor]))
		call("begin_" + move)
	t += d
	call("run_" + move)
	DriverInput.drive(c, gas, brake, steer, hand, nitro, gadget, d)
	peak.slip = maxf(peak.get("slip", 0.0), rad_to_deg(absf(c.slip_angle)))
	peak.speed = maxf(peak.get("speed", 0.0), c.speed())
	log_t -= d
	if log_t <= 0.0 and Dev.has("trace"):
		log_t = 0.25
		print("[t] %5.2f  %5.1f m/s gear %d rpm %.2f  slip %4.0f  drift %s  wheels %d  up %.2f  nitro %.1f" % [t, c.speed(), c.gear, c.rpm, rad_to_deg(c.slip_angle), c.drifting, c.grounded, c.global_basis.y.y, c.nitro])


func snap(key: String, when: bool) -> void:
	if when and not mark.has("shot_" + key):
		mark["shot_" + key] = true
		Dev.shot(key)


func done(ok: bool, msg: String) -> void:
	set_physics_process(false)
	Dev.finish(ok, "%s: %s" % [move, msg])


func block(pos: Vector3, size: Vector3, rot := Vector3.ZERO, color := Color(0.3, 0.28, 0.36)) -> void:
	var b := StaticBody3D.new(); b.collision_layer = Tuning.LAYER_WORLD
	var s := BoxShape3D.new(); s.size = size
	var cs := CollisionShape3D.new(); cs.shape = s; b.add_child(cs)
	var m := BoxMesh.new(); m.size = size
	var mat := StandardMaterial3D.new(); mat.albedo_color = color; mat.roughness = 0.4; m.material = mat
	var mi := MeshInstance3D.new(); mi.mesh = m; b.add_child(mi)
	Game.world.add_child(b)
	b.position = pos; b.rotation = rot


func toward(p: Vector3) -> float:
	var local := c.global_transform.affine_inverse() * p
	var a := atan2(local.x, -local.z)
	return 0.0 if absf(a) < 0.05 else signf(a)


# ------------------------------------------------------------------ straight line for looks
func begin_show() -> void: pass
func run_show() -> void:
	if Dev.opt("hide") == "pool": c.model.get_node(^"Neon/pool").visible = false
	if Dev.opt("hide") == "omni": c.model.get_node(^"Neon/light").visible = false
	if Dev.opt("hide") == "flame" and c.fx._flame_light: c.fx._flame_light.light_color = Color.BLACK
	nitro = t > 4.0 and t < 7.0
	brake = 1.0 if t > 7.4 else 0.0; gas = 0.0 if t > 7.4 else 1.0
	snap("launch", t > 0.35); snap("cruise", t > 3.6); snap("nitro", t > 5.2); snap("brake", t > 7.7)
	if t > 8.6: done(true, "peak %.0f m/s" % peak.speed)


# ------------------------------------------------------------------ line-up of every decal and finish, no physics cars involved
func begin_gallery() -> void:
	Game.player.camera.subject = null
	c.visible = false
	var n := 0
	for row in 2:
		for i in 6:
			var b := Db.default_car_build([&"stray", &"ronin", &"magnate", &"seraph"][(i + row) % 4])
			b.decal = Db.DECALS.keys()[1 + i % 6]
			b.finish = Db.PAINT_FINISHES.keys()[(i + row * 2) % 5]
			b.paint = [Color("7a1fd1"), Color("ff5a1f"), Color("10151f"), Color("e8e6f0"), Color("0b7a5c"), Color("c4123a")][(i + row) % 6]
			b.paint2 = [Color("12e2ff"), Color("fff06a"), Color("ff3d9a"), Color("1c1c28"), Color("c9ff3d"), Color("f4f4ff")][(i + row) % 6]
			b.neon = b.paint2; b.rim = i
			var root := ModelLib.instance("res://assets/models/cars/%s.glb" % b.id)
			Game.world.add_child(root)
			CarLook.apply(root, b)
			root.transform = Transform3D(Basis(Vector3.UP, -0.9), home + Vector3((i - 2.5) * 3.6, 0, -8.0 - row * 7.0))
			n += 1
func run_gallery() -> void:
	gas = 0.0
	var cam: Camera3D = Game.player.camera
	cam.fov = 50.0
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(0, -0.28, -1)), home + Vector3(0, 5.2, 4.5))
	if t > 0.8: cam.global_transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.22, -1)), home + Vector3(-5.4, 2.4, -2.4))
	if t > 1.6: cam.global_transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.22, -1)), home + Vector3(5.4, 2.4, -2.4))
	snap("gallery", t > 0.5); snap("gallery_l", t > 1.3); snap("gallery_r", t > 2.1)
	if t > 2.5: done(true, "looked")


# ------------------------------------------------------------------ hold a circle
func begin_circle() -> void: c.linear_velocity = Vector3(0, 0, -22)
func run_circle() -> void:
	steer = -1.0
	hand = t < 0.25
	snap("circle_a", t > 1.6); snap("circle_b", t > 3.4)
	if t > 1.0 and t < 6.0:
		mark.low = minf(mark.get("low", 99.0), rad_to_deg(absf(c.slip_angle)))
	if t > 6.0:
		steer = 0.0
		snap("circle_exit", t > 6.35)
	if t > 9.0: done(mark.low > 20.0 and peak.slip < 65.0 and c.stunts.total > 0, "held %.0f..%.0f deg, banked %d" % [mark.low, peak.slip, c.stunts.total])


# ------------------------------------------------------------------ slalom through posts, tapping keys
func begin_slalom() -> void:
	for i in 9:
		block(home + Vector3(0, 1.0, -60.0 - i * 42.0), Vector3(0.5, 2, 0.5), Vector3.ZERO, Color("ff3d9a"))
func run_slalom() -> void:
	var i := int((home.z - 60.0 + 21.0 - c.global_position.z) / 42.0) + (0 if c.global_position.z < home.z - 39.0 else 0)
	gas = 1.0 if c.speed() < 27.0 else 0.0
	var side := 4.2 if i % 2 == 0 else -4.2
	steer = toward(Vector3(home.x + side, 0, home.z - 60.0 - i * 42.0 - 5.0))
	snap("slalom", t > 5.0)
	if c.global_position.z < home.z - 420.0: done(peak.slip < 50.0 and c.armor >= c.stats.armor - 1.0, "%.1f s, peak slip %.0f, armour %.0f" % [t, peak.slip, c.armor])
	elif t > 25.0: done(false, "never finished")


# ------------------------------------------------------------------ run along a wall
func begin_wall() -> void:
	block(home + Vector3(14, 3, -200), Vector3(2, 6, 500))
	c.linear_velocity = Vector3(0, 0, -34)
func run_wall() -> void:
	steer = 1.0 if t < 0.75 else 0.0
	mark.min = minf(mark.get("min", 99.0), c.speed())
	snap("wall", c.global_position.x > home.x + 11.6)
	if t > 4.0: done(mark.min > 20.0, "slowest %.0f m/s, armour %.0f" % [mark.min, c.armor])


# ------------------------------------------------------------------ jump and kerbs
func begin_jump() -> void:
	block(home + Vector3(0, 0.6, -150), Vector3(10, 1.0, 26), Vector3(deg_to_rad(11.0), 0, 0))
	for i in 6: block(home + Vector3(0, 0.0, -50.0 - i * 9.0), Vector3(14, 0.3, 2.0))
func run_jump() -> void:
	nitro = t > 1.0
	snap("kerb", c.global_position.z < home.z - 62.0); snap("air", c.global_position.z < home.z - 185.0)
	if mark.has("air"): snap("land", true); mark.landed = mark.get("landed", t); nitro = false
	if t - float(mark.get("landed", t)) > 1.5 or t > 12.0:
		done(mark.has("air") and c.global_basis.y.y > 0.95 and c.grounded == 4, "air %.2f s, up %.2f, speed %.0f, armour %.0f" % [mark.get("air", 0.0), c.global_basis.y.y, c.speed(), c.armor])


# ------------------------------------------------------------------ punt a police car
func begin_ram() -> void:
	for i in 2:
		others.append(Entities.spawn(&"car", {id = [&"cruiser", &"bastion"][i], faction = Tuning.FACTION_LAW, ai = &"police",
			xform = Transform3D(Basis(Vector3.UP, 0.6), home + Vector3(i * -5.0, 0.05, -90.0 - i * 90.0))}))
		others[i].siren = true
	Heat.add(2.0, &"test", home)
func run_ram() -> void:
	steer = toward(others[0].global_position + Vector3(0.5, 0, 0)) if t < 3.0 and c.global_position.z > others[0].global_position.z + 4.0 else 0.0
	peak.punt = maxf(peak.get("punt", 0.0), others[0].speed())
	if peak.punt > 3.0 and not mark.has("hit"): mark.hit = t; mark.keep = c.speed()
	snap("ram", mark.has("hit") and t > mark.hit + 0.12)
	if mark.has("hit") and t > mark.hit + 1.2:
		done(peak.punt > 9.0 and c.speed() > 8.0, "cruiser left at %.0f m/s, I kept %.0f then %.0f, its armour %.0f, mine %.0f" % [peak.punt, mark.keep, c.speed(), others[0].armor, c.armor])
	elif t > 10.0: done(false, "missed")


# ------------------------------------------------------------------ gadgets: --gadget=emp|oil|ram|jammer
func begin_gadgets() -> void:
	begin_ram()
	c.linear_velocity = Vector3(0, 0, -20)
	if Dev.opt("gadget") == "oil":
		others[0].place(Transform3D(Basis.IDENTITY, home + Vector3(0, 0.05, 34)))
		others[0].linear_velocity = Vector3(0, 0, -26)
	else:
		others[0].place(Transform3D(Basis.IDENTITY, home + Vector3(0.6, 0.05, -34)))
		others[1].place(Transform3D(Basis.IDENTITY, home + Vector3(-4.0, 0.05, -40)))
func run_gadgets() -> void:
	var g := Dev.opt("gadget")
	gas = 0.35
	for o in others: o.input.throttle = 0.5; peak[o.name] = maxf(peak.get(o.name, 0.0), o.speed()); peak.spin = maxf(peak.get("spin", 0.0), absf(o.angular_velocity.y))
	gadget = t > (0.3 if g == "oil" else 0.9)
	snap(g + "_a", t > (0.9 if g == "oil" else 1.03)); snap(g + "_b", t > (2.1 if g == "oil" else 1.4))
	if t > 3.6:
		var ok: bool = {emp = others[0].disabled_until > Car.now(), ram = peak[others[0].name] > 10.0, oil = peak.spin > 1.5, jammer = c.jammer_until > Car.now()}[g]
		done(ok and c.gadget_ready_at > Car.now(), "%s: target speed %.0f, spin %.1f, disabled %s" % [g, peak[others[0].name], peak.spin, others[0].disabled()])


# ------------------------------------------------------------------ a lap of city blocks
func begin_lap() -> void:
	var g := Game.world.island(&"halcyon").roads
	var o := Vector3(-200, 0, 200)
	var corners := [o, o + Vector3(0, 0, -400), o + Vector3(400, 0, -400), o + Vector3(400, 0, 0), o]
	for i in corners.size() - 1:
		for p in g.find_path(corners[i], corners[i + 1]):
			if path.is_empty() or path[-1].distance_to(p) > 1.0: path.append(p)
	c.place(Transform3D(Basis.IDENTITY, o + Vector3.UP * 0.05))
func run_lap() -> void:
	var flat := func(p: Vector3) -> float: return Vector2(p.x - c.global_position.x, p.z - c.global_position.z).length()
	for i in range(at, mini(at + 12, path.size())):
		if flat.call(path[i]) < flat.call(path[at]): at = i
	var off: float = flat.call(path[at])
	var aim := mini(at + 1 + int(c.speed() * 0.045), path.size() - 1)
	var turn := 0.0
	for i in range(at, mini(at + 9, path.size() - 2)):
		turn = maxf(turn, (path[i + 1] - path[i]).angle_to(path[i + 2] - path[i + 1]))
	var local := c.global_transform.affine_inverse() * path[aim]
	var err := atan2(local.x, -local.z)
	steer = 0.0 if absf(err) < 0.05 else signf(err)
	var want := 20.0 if turn > 0.5 or absf(err) > 0.5 else 58.0
	gas = 1.0 if c.speed() < want or c.drifting else 0.0
	brake = 1.0 if c.speed() > want + 4.0 and not c.drifting else 0.0
	hand = absf(err) > 0.45 and c.speed() > 13.0 and absf(c.slip_angle) < 0.2
	peak.off = maxf(peak.get("off", 0.0), off)
	snap("lap", c.drifting and rad_to_deg(absf(c.slip_angle)) > 22.0)
	if at >= path.size() - 3: done(peak.off < 14.0, "lap %.1f s, widest %.1f m off line, peak %.0f m/s, drift points %d" % [t, peak.off, peak.speed, c.stunts.total])
	elif t > 70.0: done(false, "gave up at point %d/%d" % [at, path.size()])
