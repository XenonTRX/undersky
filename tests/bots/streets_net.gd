extends Node
## Two peers, both wanted at heat 4. The guest stops and must be boxed in, see the meter rise and be arrested on its own screen while
## the host keeps driving, not arrested. Both must see the same heat, police cars that move, and the same traffic.

var t := 0.0
var drive: RoadDriver
var busted_at := -1.0
var guest_arrested := -1.0        ## host only: when the guest's car went away
var top_bust := 0.0
var states := {}
var levels := 0
var moving := {}
var traffic := 0
var split := false
var cash := 0
var money_after := -1
var respawned := false
var blocks := 0
var guest_car := 0
var crime := false


func _ready() -> void:
	seed(7)
	Events.busted.connect(func() -> void: busted_at = t)
	Events.pursuit_state_changed.connect(func(s: int) -> void: states[s] = true)


func _physics_process(dt: float) -> void:
	t += dt
	if Game.player == null: return _end(false, "lost the session")
	var me := Game.player.car
	var host := Net.is_host()
	if t < 3.0: cash = Profile.data.credits; return
	levels = maxi(levels, Heat.level); top_bust = maxf(top_bust, Heat.bust)
	var civil := 0
	for c: Car in Entities.all_of(&"car"):
		if c.owner_peer != 0: 
			if c.owner_peer != Net.my_id(): guest_car = c.entity_id
			continue
		if c.faction == Tuning.FACTION_LAW and c.velocity().length() > 8.0: moving[c.entity_id] = true
		elif c.faction == Tuning.FACTION_CIVIL: civil += 1
	traffic = maxi(traffic, civil)
	blocks = maxi(blocks, Game.world.find_children("*", "Roadblock", true, false).size() if Engine.get_physics_frames() % 60 == 0 else 0)
	if busted_at >= 0.0 and me and t - busted_at > 0.5 and not Game.player.car == null: respawned = true
	if me:
		if drive == null or drive.car != me:
			drive = RoadDriver.new(me, RoadNav.of(Game.world.island(Db.island_at(me.global_position)).roads))
			drive.polite = false; drive.nerve = 0.85; drive.skill = 0.76; drive.nitro = true; drive.restless = 0.8; drive.cruise = 90.0
			drive.wander()
			if not host: drive.cruise = 25.0
		if not host and t > 14.0 and not crime: crime = true; Heat.add(0.1, &"ram", me.global_position)
		if not host and t > 22.0: drive.stop()
		drive.tick(dt)
		if drive.lost: drive.lost = false; drive._tries = 0; me.place(Game.player._safe); drive.wander()
	if host:
		if t > 8.0 and Heat.level < 4 and guest_arrested < 0.0 and Net.roster.size() > 1: Heat.add(4.3 - Heat.level - Heat.progress, &"test", me.global_position if me else Vector3.ZERO)
		var on := {}
		for h in GroundDirector.instance.pursuit.units:
			if h.alive() and h.target: on[h.target.peer] = true
		split = split or on.size() > 1
		if Dev.has("verbose") and Engine.get_physics_frames() % 240 == 0:
			for s in GroundDirector.instance.pursuit.suspects:
				print("  %5.1f peer %d v %.1f seen %.1f s ago, guess off by %.0f m, bust %.2f close %d, hunted by %s" % [t, s.peer, s.car.velocity().length(), GroundDirector.instance.time - s.seen_at, s.pos.distance_to(s.car.global_position), s.bust, s.close,
					GroundDirector.instance.pursuit.units.filter(func(h: Hunter) -> bool: return h.alive() and h.target == s).map(func(h: Hunter) -> String: return "%s:%d" % [Hunter.Job.keys()[h.job], int(h.car.global_position.distance_to(s.car.global_position))])])
		if GroundDirector.instance.pursuit.stats.busts > 0 and guest_arrested < 0.0: guest_arrested = t
		if guest_arrested >= 0.0 and t - guest_arrested > 9.0 or t > 118.0:
			_end(guest_arrested >= 0.0 and busted_at < 0.0 and split, "guest arrested at %.0f s, host free %s, police split %s, %d traffic" % [guest_arrested, busted_at < 0.0, split, traffic])
	else:
		if busted_at >= 0.0 and money_after < 0: money_after = Profile.data.credits
		if busted_at >= 0.0 and t - busted_at > 6.0 or t > 115.0:
			var ok := busted_at >= 0.0 and levels >= 4 and moving.size() >= 3 and top_bust > 0.8 and traffic > 5 and money_after < cash
			_end(ok, "guest: heat %d, states %s, %d police seen moving, %d traffic, roadblocks %d, meter to %.2f, arrested at %.0f s, credits %d -> %d, mode after %d" % [levels, states.keys(), moving.size(), traffic, blocks, top_bust, busted_at, cash, money_after, Game.player.mode])


func _end(ok: bool, why: String) -> void:
	set_physics_process(false)
	if Net.is_host():
		var patience := 12.0
		while Net.roster.size() > 1 and patience > 0.0:
			await get_tree().create_timer(0.25).timeout
			patience -= 0.25
	Dev.finish(ok, why)
