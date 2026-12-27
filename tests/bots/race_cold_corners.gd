extends "res://tests/bots/mission_play.gd"
## Plays Cold Corners like mission_play, but the race against Vesper is really driven, start to finish, and has to be won.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/race_cold_corners.gd --mission=cold_corners --story=3 --max=100 --limit=600 [--skill=0.9] [--car=ronin --stage=3]

var driver: RaceDriver
var races := 0
var hold := 0.0


func _ready() -> void:
	var car_id := StringName(Dev.opt("car", "ronin")); var st := int(Dev.opt("stage", "3"))
	Profile.data.cars[car_id] = Db.default_car_build(car_id); Profile.data.active_car = car_id
	Profile.data.cars[car_id].upgrades = {engine = st, nitro = st, tires = st, weight = st, armor = 0}
	super()
	# true 1/60 s steps however fast it runs, or the driving would be judged on somebody else's physics
	var fast := int(Dev.opt("fast", "4"))
	Engine.physics_ticks_per_second = 60 * fast; Engine.time_scale = fast; Engine.max_physics_steps_per_frame = 8 * fast
	Events.race_finished.connect(func(r: Dictionary) -> void:
		races += 1
		say("REAL RACE %s: P%d won=%s in %.1f s, prize %d + %d, credits %d" % [r.id, r.position, r.won, r.time, r.prize, r.bonus, Profile.credits()]))
	Events.credits_changed.connect(func(_a: Variant = null, _b: Variant = null) -> void: say("credits now %d" % Profile.credits()))


func _physics_process(dt: float) -> void:
	var p := Game.player
	if p and p.mode == PlayerController.Mode.DRIVING and Races.running() and Races.tracker:
		t += dt; last_change = t
		if driver == null:
			driver = RaceDriver.new(); driver.skill = float(Dev.opt("skill", "0.9")); driver.flair = 0.2
			driver.setup(p.car, Races.course, Races.tracker, 99)
			driver.stuck.connect(func() -> void: Races.reset_to_track())
			add_child(driver)
		driver.active = Races.state.phase == "running"
		return
	if driver:
		driver.queue_free(); driver = null
		hold = 7.0
	if hold > 0.0 and p and p.mode == PlayerController.Mode.DRIVING:   # foot off, brakes on, or it rolls off the island
		hold -= dt; t += dt; last_change = t
		DriverInput.drive(p.car, 0.0, 1.0 if p.car.speed() > 2.0 else 0.0, 0.0, false, false, false, dt)
		return
	super(dt)
