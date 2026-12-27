extends Node
## How quickly and cleanly does AirPilot.steer_to swing each hull round? Prints angle left over time; fails on overshoot.
var rows: Array = []
var t := 0.0
var pilots: Array = []

func _ready() -> void:
	AirAverage.true_steps()
	var root := Node3D.new(); add_child(root); Entities.bind_world(root)
	var x := 0.0
	for id: StringName in [&"dart", &"lancer", &"hulk", &"kestrel", &"ferry"]:
		for turn: float in [40.0, 150.0]:
			x += 300.0
			var s: Ship = Entities.spawn(&"ship", {build = Db.default_ship_build(id), faction = Tuning.FACTION_CIVIL, xform = Transform3D(Basis.IDENTITY, Vector3(30000 + x, 60, 0))})
			s.input.throttle = 1.0
			var dir := Vector3(sin(deg_to_rad(turn)), 0.25, -cos(deg_to_rad(turn))).normalized()
			pilots.append([AirPilot.new(s, null), dir, "%s %d" % [id, turn], 999.0, 0.0, []])

func _physics_process(dt: float) -> void:
	t += dt
	for r: Array in pilots:
		var p: AirPilot = r[0]
		p.steer_to(r[1])
		var a := rad_to_deg((-p.ship.global_basis.z).angle_to(r[1]))
		if a < 2.0 and r[4] == 0.0: r[4] = t
		if r[4] > 0.0: r[3] = maxf(r[3] if r[3] < 900 else 0.0, a)
		if Engine.get_physics_frames() % 30 == 0: r[5].append(int(a))
	if t > 9.0:
		set_physics_process(false)
		var ok := true
		for r: Array in pilots:
			print("[steer] %-12s settled %.1f s, then strays %.1f deg | %s" % [r[2], r[4], r[3], r[5]])
			if r[3] > 6.0 and r[3] < 900: ok = false
		Dev.finish(ok, "steering")
