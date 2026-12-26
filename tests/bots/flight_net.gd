extends Node
## Does a crewmate's ship look smooth from the other side? The host flies a routine; the client watches every
## tick for stutter and checks that the state behind the visuals arrives.
##   B=--bot=res://tests/bots/flight_net.gd; export HEADLESS=1
##   tools/run.sh --host --port=27555 --profile=fh $B --quit=60 &  tools/run.sh --join=127.0.0.1 --port=27555 --profile=fj $B --quit=60

var seen := {}                    ## things the client noticed
var step_err: Array[float] = []   ## m per tick the ship moved more or less than its velocity says
var turn_step: Array[float] = []  ## change in turn rate between ticks, deg/s
var worst := 0.0
var worst_at := ""


func _ready() -> void:
	if Net.is_host(): fly()
	else: watch()


func wait(t: float) -> void: await get_tree().create_timer(t).timeout


func fly() -> void:
	while Net.ready_peers().is_empty(): await wait(0.2)
	await wait(1.0)
	var s := Game.player.ship
	Game.player.launch()
	await wait(1.5)
	s.input.throttle = 1.0; s.input.strafe.y = 0.6
	await wait(2.0)
	s.input.strafe.y = 0.0
	s.input.steer = Vector2(0.8, 0.1)
	await wait(3.0)
	s.input.steer = Vector2.ZERO; s.input.boost = true
	await wait(2.5)
	s.input.boost = false; s.input.kill = true; s.input.steer.x = -1.0
	await wait(1.5)
	s.input.kill = false; s.input.steer.x = 0.0; s.input.flare = true
	s.input.cruise = true
	await wait(8.0)
	s.input.cruise = false
	await wait(2.0)
	var pad: LandingPad = Game.world.island(&"halcyon").pads[2]
	s.global_transform = Transform3D(Basis.IDENTITY, pad.global_position + Vector3(40, 50, 130))
	s.linear_velocity = Vector3(0, 0, -70)
	s.reset_physics_interpolation()
	await wait(1.0)
	s.land_on(pad)
	await s.touched_down
	await wait(2.5)
	Dev.finish(true, "host flew the routine")


func watch() -> void:
	var o: Ship = null
	while o == null:
		await get_tree().physics_frame
		for s: Ship in Entities.all_of(&"ship"):
			if s.owner_peer == 1: o = s
	var last := o.global_position
	var last_v := Vector3.ZERO
	var last_fwd := -o.global_basis.z
	var last_rate := 0.0
	var top := 0.0
	var t := 0.0
	while t < 45.0 and not (seen.has("landed")):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not is_instance_valid(o): break
		var p := o.global_position
		var v := o.velocity()
		var fwd := -o.global_basis.z
		var rate := rad_to_deg(fwd.angle_to(last_fwd)) * 60.0
		var jumped := p.distance_to(last) > 60.0
		if v.length() > 20.0 and not jumped and not seen.has("landing"):
			var e := (p - last - (v + last_v) * 0.5 / 60.0).length()
			step_err.append(e)
			turn_step.append(absf(rate - last_rate))
			if e > worst: worst = e; worst_at = "%.0f m/s, state %d cruise %d boost %s" % [v.length(), o.state, o.cruise, o.boosting]
		last = p; last_v = v; last_fwd = fwd; last_rate = rate
		top = maxf(top, v.length())
		if o.boosting: seen.boost = true
		if o.coasting: seen.kill = true
		if o.cruise == Ship.Cruise.CHARGING: seen.charge = true
		if o.cruise == Ship.Cruise.ON: seen.cruise = true
		if o.flares_active(): seen.flares = true
		if absf(o.fx._bank) > 0.3: seen.bank = true
		if o.state == Ship.State.LANDING:
			seen.landing = true
			if o.pad and o.pad.occupied_by == o.entity_id: seen.claim = true
		if o.state == Ship.State.LANDED and seen.has("landing"): seen.landed = true
	step_err.sort(); turn_step.sort()
	var n := step_err.size()
	if n < 300:
		Dev.finish(false, "saw only %d moving ticks" % n)
		return
	var p99 := step_err[int(n * 0.99)]
	print("[net] %d ticks, top %.0f m/s. Position against velocity: median %.3f m, 99%% %.3f m, worst %.2f m (%s). Turn-rate step 99%% %.1f deg/s" % [n, top, step_err[n / 2], p99, worst, worst_at, turn_step[int(n * 0.99)]])
	print("[net] seen: ", seen.keys())
	var missing: Array = ["boost", "kill", "charge", "cruise", "flares", "bank", "landing", "claim", "landed"].filter(func(k: String) -> bool: return not seen.has(k))
	Dev.finish(p99 < 0.3 and missing.is_empty(), "remote ship smooth to %.2f m; missing %s" % [p99, missing])
