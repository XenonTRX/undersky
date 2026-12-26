extends Node
## What the HUD costs per frame, in script time, in its busiest honest states. Fails over a millisecond.
##   tools/run.sh --pos=2600,110,2600 --bot=res://tests/bots/hud_perf.gd
##   tools/run.sh --mode=car          --bot=res://tests/bots/hud_perf.gd

var hud: Hud


func _ready() -> void:
	hud = Game.world.find_children("*", "Hud", true, false)[0]
	Missions.active = {id = &"t", title = "Cost of living"}
	Missions.objective = {text = "Get there", kind = "goto", island = &"vantage", pos = Vector3(400, 0, -300), entity = 0, progress = 0.3, time_left = 90.0}
	if Dev.opt("mode") == "car":
		while Game.player.car == null: await get_tree().process_frame
		_street()
	else:
		_sky()
	await get_tree().create_timer(1.5).timeout
	var worst := 0
	Hud.paint_usec = 0; Hud.tick_usec = 0; Hud.paints = 0
	var widgets := hud.find_children("*", "HudWidget", true, false)
	for w: HudWidget in widgets: w.paint_usec = 0
	var frames := 240
	var was := 0
	var all: Array[int] = []
	for i in frames:
		await RenderingServer.frame_post_draw
		var now := Hud.paint_usec + Hud.tick_usec
		all.append(now - was)
		worst = maxi(worst, now - was)
		was = now
	all.sort()
	var tick_ms := Hud.tick_usec / 1000.0 / frames
	var paint_ms := Hud.paint_usec / 1000.0 / frames
	print("[hud] %s: tick %.3f ms + paint %.3f ms = %.3f ms per frame, 95%% under %.3f, worst %.3f, %.1f repaints per frame" % [Dev.opt("mode", "ship"), tick_ms, paint_ms, tick_ms + paint_ms, all[int(frames * 0.95)] / 1000.0, worst / 1000.0, Hud.paints / float(frames)])
	widgets.sort_custom(func(a: HudWidget, b: HudWidget) -> bool: return a.paint_usec > b.paint_usec)
	for w: HudWidget in widgets.slice(0, 6):
		print("[hud]   %s %.3f ms" % [(w.get_script() as Script).get_global_name(), w.paint_usec / 1000.0 / frames])
	Dev.finish(tick_ms + paint_ms < 1.0, "HUD cost")


func _sky() -> void:
	var s := Game.player.ship
	s.input.throttle = 0.8
	s.input.steer = Vector2(0.3, 0.05)
	for i in 14:
		Entities.spawn(&"ship", {id = &"dart" if i % 3 else &"hulk", faction = Tuning.FACTION_PIRATE if i % 2 else Tuning.FACTION_CIVIL,
			xform = Transform3D(Basis(Vector3.UP, i), s.global_position + Vector3(sin(i * 1.7) * 700.0, i * 12.0, -300.0 - i * 90.0))})
	hud.radar.scan(Game.player)
	Game.player.set_target(hud.radar.contacts[0].node)
	hud.fake_missiles = [{pos = s.global_position + Vector3(200, 0, 300), distance = 360.0, eta = 2.0, weapon = &"dart", uid = 1}]


func _street() -> void:
	var c := Game.player.car
	Heat.level = 4; Heat.state = Heat.State.PURSUIT
	c.input.throttle = 0.7
	c.input.steer = 0.25
	for i in 8:
		Entities.spawn(&"car", {id = &"cruiser", faction = Tuning.FACTION_LAW, ai = &"police", lod = Car.LOD_FULL, xform = c.global_transform.translated_local(Vector3(i * 6 - 20, 0.5, 30 + i * 8))})
