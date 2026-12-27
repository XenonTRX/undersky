extends Node
## Traffic flow. A ghost viewer glides along the roads of --island at --speed m/s while the host's traffic lives around it.
## Reports the share of car-seconds spent stuck, off the road or upside down, and what the director costs.
## Runs well at --time=3 or 4.   tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/streets_traffic.gd --secs=120
var t := 0.0
var moving := 0; var total := 0; var stuck := 0; var off := 0; var flipped := 0; var slow := 0
var samples := 0
var cost := 0.0
var speed_sum := 0.0
var worst := {}
var drive: RoadDriver


func _physics_process(dt: float) -> void:
	t += dt
	var d := GroundDirector.instance
	var me := Game.player.car
	if d == null or me == null: return
	if drive == null:
		drive = RoadDriver.new(me, RoadNav.of(Game.world.island(d.viewers[0].island if not d.viewers.is_empty() else &"halcyon").roads))
		drive.cruise = float(Dev.opt("speed", "18")); drive.skill = 0.5
		drive.wander()
	drive.tick(dt)
	if drive.lost: drive = null; Game.player.car.place(Game.player._safe); return
	if int(t * 60.0) % 30 == 0 and t > 6.0:
		samples += 1
		cost = maxf(cost, d.cost_ms)
		for m in d.traffic.people:
			if not is_instance_valid(m.car): continue
			total += 1
			var sp := m.car.linear_velocity.length()
			speed_sum += sp
			if sp > 2.0: moving += 1
			else: slow += 1
			var w := m.drive.nav.locate(m.car.global_position, -m.car.global_basis.z, 60.0)
			if w.is_empty() or float(w.dist) > m.drive.nav.width(w.hop) * 0.5 + 3.0: off += 1
			if m.car.global_basis.y.y < 0.5: flipped += 1
			if m.bored > 10.0:
				stuck += 1
				worst[m.car.entity_id] = "%s hop %d seg %d/%d hold %.1f by %s tries %d dodge %.1f off %.1f" % [m.car.global_position.round(), m.hop, m.drive.seg, m.drive.pts.size(), m.drive.hold, m.drive.blocked_by, m.drive._tries, m.drive.dodge_to, m.drive.off_line]
	if t > float(Dev.opt("secs", "90")):
		set_physics_process(false)
		var n := maxf(total, 1.0)
		for k: int in worst.keys().slice(0, 6): print("  stuck ", k, " ", worst[k])
		var ok := total / float(maxi(samples, 1)) > d.traffic.wanted() * 0.7 and stuck / n < 0.02 and off / n < 0.02
		Dev.finish(ok, "%s: %.1f of %d cars, mean %.1f m/s, moving %.1f%%, stuck %.2f%%, off road %.2f%%, flipped %.2f%%, given up %s, director %.2f ms" % [Dev.opt("island", "halcyon"),
			total / float(maxi(samples, 1)), d.traffic.wanted(), speed_sum / n, 100.0 * moving / n, 100.0 * stuck / n, 100.0 * off / n, 100.0 * flipped / n, d.traffic.stats, cost])
