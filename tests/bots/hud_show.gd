extends Node
## Puts the HUD through every state it has and photographs each one.
##   RES=1600x900 tools/run.sh --pos=0,70,1500 --bot=res://tests/bots/hud_show.gd --out=/tmp/hud/fly
##   RES=1600x900 tools/run.sh --mode=car      --bot=res://tests/bots/hud_show.gd --out=/tmp/hud/car
##   --only=fight,cruise     just these

const FLIGHT := ["calm", "strain", "burning", "fight", "auto", "behind", "far", "crate", "warned", "charge", "cruise", "jammed", "cloud", "low", "dead"]
const STREET := ["parked", "drive", "drift", "patrol", "chase", "hiding", "boxed", "race", "finish", "heist", "done", "blown", "crew", "busted", "wrecked"]
var hud: Hud
var s: Ship
var c: Car
var home := Transform3D.IDENTITY


func _ready() -> void:
	hud = Game.world.find_children("*", "Hud", true, false)[0]
	s = Game.player.ship
	home = s.global_transform
	var only := Dev.opt("only").split(",", false)
	for scene: String in (STREET if Dev.opt("mode") == "car" else FLIGHT):
		if only.is_empty() or scene in only:
			reset()
			await call(scene)
	Dev.finish(true, "HUD shown")


func reset() -> void:
	(hud._groups[&"cards"].widgets[0] as HudCards)._card = HudCards.Card.NONE
	Missions.reset(); Races.reset(); Heat.reset(); Radio.clear()
	hud.fake_missiles = []
	for id: int in Entities.by_id.keys():
		if Entities.by_id[id] != s and Entities.by_id[id] != Game.player.car: Entities.despawn(id)
	Net.roster = {Net.my_id(): Net.roster[Net.my_id()]}
	c = Game.player.car
	if Game.player.mode == PlayerController.Mode.FLYING:
		fly_from(home.origin)
	elif c:
		c.input = CarInput.new()


func fly_from(at: Vector3, throttle: float = 0.0) -> void:
	s.input = ShipInput.new()
	s.input.throttle = throttle
	s.hull = s.stats.hull; s.shield = s.stats.shield; s.energy = s.stats.energy
	s.cruise_locked_until = 0.0
	s.global_transform = Transform3D(Basis.IDENTITY, at)
	s.linear_velocity = Vector3(0, 0, -Tuning.SHIP_SPEED * throttle)
	s._spin = Vector3.ZERO; s._t += 100.0
	s.reset_physics_interpolation()
	Game.player.camera.follow(s)


func wait(t: float) -> void: await get_tree().create_timer(t).timeout


func foe(id: StringName, at: Vector3, faction: StringName = Tuning.FACTION_PIRATE, yaw: float = PI) -> Ship:
	return Entities.spawn(&"ship", {id = id, faction = faction, xform = Transform3D(Basis(Vector3.UP, yaw), s.global_position + at)})


func job(text: String, kind: String, more: Dictionary = {}) -> void:
	Missions.active = {id = &"test", title = "The Weeping Choir", giver = &"isolde"}
	var o := {text = text, kind = kind, island = &"", pos = null, entity = 0, progress = 0.0, time_left = -1.0}
	o.merge(more, true)
	Missions.objective = o


# ------------------------------------------------------------------ flight
func calm() -> void:
	fly_from(home.origin, 0.8)
	job("Fly to Vantage and set down on any pad", "goto", {island = &"vantage", pos = Db.ISLANDS[&"vantage"].pos})
	Radio.say(&"juno", "Vantage has the best view in the archipelago and the worst sense of humour. Behave.", &"happy", 2)
	Events.notify.emit("Rookie joined the crew", &"good")
	s.input.steer = Vector2(0.25, 0.1)
	await wait(1.6)
	await Dev.shot("calm")


func strain() -> void:
	fly_from(Vector3(-600, 330, 2600), 1.0)
	foe(&"ferry", Vector3(300, -160, -900), Tuning.FACTION_CIVIL, 1.0)
	s.energy = 60.0
	await wait(1.2)
	await Dev.shot("strain")


func burning() -> void:
	fly_from(Vector3(0, 700, 2400), 1.0)
	s.energy = 42.0
	await wait(1.2)
	await Dev.shot("burning")


func fight() -> void:
	fly_from(Vector3(2600, 110, 2600), 1.0)
	var a := foe(&"dart", Vector3(60, 30, -420))
	foe(&"dart", Vector3(-190, -20, -640))
	foe(&"hulk", Vector3(260, 60, -900))
	foe(&"dart", Vector3(-300, 40, 500), Tuning.FACTION_PIRATE, 0.0)
	foe(&"ferry", Vector3(-900, 100, -1500), Tuning.FACTION_CIVIL, 1.2)
	Entities.spawn(&"pickup", {pos = s.global_position + Vector3(90, -40, -330), loot = 900})
	await wait(0.4)
	a.linear_velocity = Vector3(45, 6, 0)
	a.input.throttle = 0.6
	a.global_basis = Basis(Vector3.UP, -PI * 0.5)
	hud.radar.scan(Game.player)
	Game.player.set_target(a)
	s.shield = 60.0; s.hull = 300.0
	s.input.steer = Vector2(0.35, 0.18)
	s.input.fire = true; s.input.missile = true
	s.input.target_id = a.entity_id
	s.input.aim_point = a.global_position
	await wait(0.6)
	Entities.damage(s.entity_id, {amount = 60.0, source = Entities.by_id.keys().back(), pos = s.global_position + Vector3(-200, 0, 100), type = &"pulse"})
	Entities.damage(a.entity_id, {amount = 95.0, source = s.entity_id, pos = a.global_position, type = &"pulse"})
	await wait(0.1)
	await Dev.shot("fight")
	Entities.damage(a.entity_id, {amount = 9999.0, source = s.entity_id, pos = a.global_position, type = &"pulse"})
	await wait(0.18)
	await Dev.shot("fight_kill")


## Nobody touches a key: the fight has to find its own target.
func auto() -> void:
	fly_from(Vector3(2600, 110, 2600), 0.6)
	var a := foe(&"dart", Vector3(-60, 20, -420), Tuning.FACTION_PIRATE, 0.9)
	foe(&"hulk", Vector3(260, 60, -900))
	await wait(0.2)
	a.input.throttle = 0.8
	await wait(1.4)
	if not is_instance_valid(Game.player.target): return Dev.finish(false, "no target was locked")
	await Dev.shot("auto")


## The locked ship is out of sight: which way to turn has to be plain.
func behind() -> void:
	fly_from(Vector3(2600, 110, 2600), 0.6)
	var a := foe(&"dart", Vector3(700, 260, 500))
	foe(&"dart", Vector3(-160, -20, -640))
	await wait(0.2)
	Game.player.set_target(a)
	await wait(0.6)
	await Dev.shot("behind")
	fly_from(Vector3(2600, 110, 2600), 0.6)
	a.global_position = s.global_position + Vector3(-80, -400, -200)
	await wait(0.3)
	await Dev.shot("behind_below")


func far() -> void:
	fly_from(Vector3(2600, 110, 2600), 0.6)
	var a := foe(&"dart", Vector3(120, 60, -1300))
	await wait(0.2)
	Game.player.set_target(a)
	await wait(0.4)
	await Dev.shot("far")


func crate() -> void:
	fly_from(Vector3(2600, 110, 2600), 0.0)
	Entities.spawn(&"pickup", {pos = s.global_position + Vector3(90, 40, -330), loot = 900})
	await wait(0.5)
	hud.radar.scan(Game.player)
	var list := hud.radar.rows()
	for i in list.size():
		if list[i].side == HudRadar.Stance.LOOT: hud.radar.pick_row(Game.player, i)
	await wait(0.4)
	if not Game.player.target is Pickup: return Dev.finish(false, "the crate cannot be picked from the list")
	await Dev.shot("crate")


func warned() -> void:
	fly_from(Vector3(2600, 110, 2600), 1.0)
	foe(&"dart", Vector3(-300, 40, 900), Tuning.FACTION_PIRATE, 0.0)
	for d: float in [1300.0, 620.0, 170.0]:
		hud.fake_missiles = [
			{pos = s.global_position + Vector3(d * 0.6, 20, d * 0.75), distance = d, eta = d / 260.0, weapon = &"dart", uid = 1},
			{pos = s.global_position + Vector3(-d * 0.7, 20, d), distance = d * 1.4, eta = d * 1.4 / 260.0, weapon = &"dart", uid = 2}]
		await wait(0.5)
		await Dev.shot("warned_%d" % int(d))


func charge() -> void:
	fly_from(Vector3(2600, 90, 2600), 1.0)
	s.input.cruise = true
	await wait(2.6)
	await Dev.shot("charge")


func cruise() -> void:
	fly_from(Vector3(-2500, 90, 3600), 1.0)
	s.global_basis = Basis(Vector3.UP, 0.9)
	s.input.cruise = true; s.cruise_charge = 0.99
	await wait(3.0)
	await Dev.shot("cruise")


func jammed() -> void:
	fly_from(Vector3(2600, 90, 2600), 1.0)
	Entities.damage(s.entity_id, {amount = 15.0, source = 0, pos = s.global_position, type = &"disruptor"})
	await wait(0.8)
	await Dev.shot("jammed")


func cloud() -> void:
	fly_from(Db.CLOUDS[&"weeping_choir"].pos + Vector3(0, 0, 420), 0.4)
	foe(&"dart", Vector3(60, 10, -250))
	Radio.say(&"isolde", "It is humming at you. That is either a welcome or a warning, and I am so jealous.", &"happy", 2)
	await wait(2.2)
	await Dev.shot("cloud")


func low() -> void:
	fly_from(Vector3(2600, 110, 2600), 0.6)
	s.shield = 0.0; s.hull = 70.0; s.energy = 12.0
	foe(&"lancer", Vector3(120, 30, -500), Tuning.FACTION_LAW)
	Heat.level = 3
	await wait(1.0)
	await Dev.shot("low")


func dead() -> void:
	Entities.damage(s.entity_id, {amount = 99999.0, source = 0, pos = s.global_position, type = &"deep"})
	await wait(1.4)
	await Dev.shot("dead")


# ------------------------------------------------------------------ street
func isle() -> Island: return Game.world.island(&"halcyon")


## Somewhere on a proper road, moving.
func on_road(speed: float, seed_: int = 3) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var n := isle().roads.random_point(rng, [&"highway", &"street"])
	c.place(Transform3D(Basis.looking_at(n.dir), n.pos + Vector3.UP * 0.6))
	c.linear_velocity = n.dir * speed
	c.input = CarInput.new()
	c.input.throttle = 1.0
	Game.player.camera.follow(c)


func unit(id: StringName, at: Vector3, faction: StringName = Tuning.FACTION_LAW, role: StringName = &"police") -> Car:
	var xf := c.global_transform.translated_local(at)
	return Entities.spawn(&"car", {id = id, faction = faction, ai = role, lod = Car.LOD_FULL, xform = xf.translated(Vector3.UP * 0.4)})


func parked() -> void:
	Events.interact_prompt.emit("[Hold F] Crack the vault", 0.6)
	Events.credits_changed.emit(Profile.credits(), 2400)
	await wait(0.8)
	Game.player.set_physics_process(false)
	Events.interact_prompt.emit("[Hold F] Crack the vault", 0.62)
	await wait(0.4)
	await Dev.shot("parked")
	Events.interact_prompt.emit("[F] Roll out    [W] Launch    [J] Hangar", 0.0)
	await wait(0.4)
	await Dev.shot("prompt")
	Game.player.set_physics_process(true)


func drive() -> void:
	job("Get to the pawn vault on Quay Street", "goto", {pos = isle().place(&"vault").origin})
	on_road(38.0)
	c.nitro = 2.4
	Radio.say(&"bram", "You scratched the sill. I can hear it from here.", &"angry", 2)
	await wait(1.6)
	await Dev.shot("drive")


func drift() -> void:
	on_road(33.0, 5)
	c.build.gadget = &"emp"
	c.gadget_ready_at = Car.now() + 9.0
	c.input.nitro = true
	await wait(0.5)
	for i in 8:
		c.stunts.chain = 420.0 + i * 170.0; c.stunts.combo = 2 + i / 4
		c.stunts._grace = 1.2
		await wait(0.1)
	Events.near_miss.emit()
	await wait(0.15)
	Events.airtime.emit(1.8)
	await wait(0.2)
	await Dev.shot("drift")
	c.stunts._bank()
	await wait(0.45)
	await Dev.shot("banked")
	c.build.gadget = &"none"


func hot(level: int, state: int, more: Dictionary = {}) -> void:
	Heat.level = level; Heat.state = state as Heat.State; Heat.progress = 0.4
	for k: String in more: Heat.set(k, more[k])


func patrol() -> void:
	on_road(20.0)
	unit(&"cruiser", Vector3(3, 0, -70)); unit(&"cruiser", Vector3(-30, 0, 60))
	Heat.progress = 0.55
	await wait(0.9)
	await Dev.shot("patrol")


func chase() -> void:
	on_road(40.0)
	hot(3, Heat.State.PURSUIT)
	unit(&"cruiser", Vector3(4, 0, 22)).linear_velocity = c.linear_velocity
	unit(&"cruiser", Vector3(-4, 0, 34)); unit(&"bastion", Vector3(2, 0, -120))
	job("Get back to the ship", "escape")
	Missions.loot = 12400
	Radio.say(&"dispatch", "All units, suspect vehicle northbound on Quay. Boxing in at the lift.", &"neutral", 2)
	await wait(1.2)
	Entities.damage(c.entity_id, {amount = 40.0, source = 0, pos = c.global_position + c.global_basis.z * 10.0, type = &"ram"})
	await wait(0.1)
	await Dev.shot("chase")


func hiding() -> void:
	on_road(12.0)
	hot(2, Heat.State.COOLDOWN, {evade = 0.6})
	unit(&"cruiser", Vector3(60, 0, 90))
	await wait(0.8)
	await Dev.shot("hiding")


func boxed() -> void:
	hot(4, Heat.State.PURSUIT)
	(hud.find_children("*", "HudHeat", true, false)[0] as HudHeat).fake_bust = 0.65
	unit(&"cruiser", Vector3(4, 0, 6)); unit(&"bastion", Vector3(-3, 0, -8))
	c.armor = c.stats.armor * 0.22
	await wait(0.8)
	await Dev.shot("boxed")
	c.armor = c.stats.armor
	(hud.find_children("*", "HudHeat", true, false)[0] as HudHeat).fake_bust = -1.0


func race() -> void:
	on_road(44.0, 9)
	Races.state = {phase = "countdown", position = 4, racers = 6, lap = 1, laps = 3, checkpoint = 0, checkpoints = 14, time = 0.0}
	Events.race_countdown.emit(2)
	await wait(0.3)
	await Dev.shot("countdown")
	var ahead := c.global_position - c.global_basis.z * 160.0
	Races.state.phase = "running"; Races.state.time = 63.42; Races.state.checkpoint = 5; Races.state.lap = 2; Races.state.next_pos = ahead
	Races.state.standings = [{name = "Vesper Lune", gap = 0.0}, {name = "Rookie", gap = 1.4, me = true}, {name = "Mags", gap = 2.0}, {name = "Dov", gap = 4.7}, {name = "Sorrel Finch", gap = 9.1}, {name = "Tick", gap = 0.0, out = true}]
	unit(&"ronin", Vector3(3, 0, -30), Tuning.FACTION_CIVIL, &"racer")
	await wait(0.4)
	Races.state.position = 2
	await wait(0.5)
	await Dev.shot("race")
	Races.state.wrong_way = true
	await wait(1.2)
	await Dev.shot("wrong_way")


func finish() -> void:
	on_road(20.0, 9)
	Events.race_finished.emit({name = "Low Tide Circuit", position = 1, racers = 6, time = 184.31, best = 58.92, prize = 3200, drift_score = 8420})
	await wait(1.6)
	await Dev.shot("finish")


func heist() -> void:
	job("Hold the vault while Sable talks to it", "hack", {pos = c.global_position + Vector3(20, 0, -8), progress = 0.45, time_left = 11.0, count = 1, total = 3})
	Missions.active.title = "Smash and Grab"
	Events.notify.emit("Silent alarm tripped", &"bad")
	Events.notify.emit("Bullion  +4200 cr", &"money")
	Events.notify.emit("Sable is in the cameras", &"info")
	await wait(1.0)
	await Dev.shot("heist")


func done() -> void:
	on_road(20.0)
	Events.mission_completed.emit({title = "Smash and Grab", giver = &"juno"}, 14500)
	await wait(2.2)
	await Dev.shot("done")


func blown() -> void:
	Events.mission_failed.emit({title = "Hot Metal"}, "The truck got away")
	await wait(1.0)
	await Dev.shot("blown")
	hud._groups[&"cards"].widgets[0]._card = HudCards.Card.NONE
	Events.island_entered.emit(&"cinder")
	await wait(1.4)
	await Dev.shot("arrive")


func crew() -> void:
	on_road(25.0)
	Net.roster[901] = {callsign = "Marrow", color = Color("ff7043"), ready = true}
	Net.roster[902] = {callsign = "Quillfeather", color = Color("8f7bff"), ready = true}
	Net.roster[903] = {callsign = "Bo", color = Color("4fe3d1"), ready = true}
	Entities.spawn(&"car", {id = &"ronin", faction = Tuning.FACTION_CREW, owner_peer = 901, name = "Marrow", xform = c.global_transform.translated_local(Vector3(4, 0.4, -40))})
	Entities.spawn(&"ship", {id = &"marlin", faction = Tuning.FACTION_CREW, owner_peer = 902, name = "Quillfeather", xform = c.global_transform.translated(Vector3(60, 90, -200))}).hull = 200.0
	job("Lose the law, then meet at the ship", "escape")
	await wait(0.8)
	await Dev.shot("crew")


func busted() -> void:
	Events.busted.emit()
	Game.player.force_respawn(3.0)
	await wait(1.3)
	await Dev.shot("busted")
	await wait(2.4)


func wrecked() -> void:
	if Game.player.mode == PlayerController.Mode.LANDED:
		Game.player.roll_out()
		await wait(0.5)
	Entities.damage(Game.player.vehicle.entity_id, {amount = 99999.0, source = 0, pos = Game.player.vehicle.global_position, type = &"ram"})
	await wait(1.4)
	await Dev.shot("wrecked")
