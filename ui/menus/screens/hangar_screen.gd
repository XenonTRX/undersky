class_name HangarScreen
extends ShopScreen
## Your ship on its pad, everything that bolts to it, the car behind the ramp, and the job board on the wall.

const SLOT_BLURB := {&"nose": "What the other ship sees last.", &"wing": "Looks like handling. Is mostly looks.", &"tail": "Keeps the paint behind you pointing the right way."}
const GUN_BLURB := {
	&"pulse": "Straight energy bolts, equally rude to shields and hulls. Never the wrong answer.",
	&"autocannon": "Steel rivets. Shields shrug them off, bare hull does not. Easy on the energy cell.",
	&"scatter": "Eight sparks a pull. Vicious inside 200 m, confetti beyond it.",
	&"lance": "A beam, so it lands the instant you fire. Strips shields, then waits a long second and a half.",
	&"singer": "Slow orbs that follow whatever you are aiming near. Lead nothing, just keep singing.",
	&"glasswind": "Each shot splits when it hits and the splinters look for company.",
	&"undertow": "Leaves a hole in the air that drags everything nearby into itself.",
}
const MISSILE_BLURB := {
	&"dart": "One target, one big hit. Turn hard late and it will miss you, so expect them to.",
	&"disruptor": "Barely scratches. Knocks a ship out of cruise, which is how you stop anyone leaving.",
	&"swarm": "Six small ones that arrive from six directions. Flares only ever fool some of them.",
	&"stormseed": "A mine, not a missile. Drop it, leave, and let them follow you past it.",
}
const REACTOR_BLURB := {&"r1": "Came with the ship. Hums a little.", &"r2": "Cast on Cinder Row. Guns, burner and altitude all drink from it.", &"r3": "Constabulary issue. The serial number has been thoughtfully removed."}
const SHIELD_BLURB := {&"s1": "Light and quick enough.", &"s2": "Half as much again to chew through, a little slower to come back.", &"s3": "Thin, but back up almost before they have turned round."}
const WHERE := {2: ["left", "right"], 3: ["nose", "left", "right"], 4: ["outer left", "inner left", "inner right", "outer right"], 1: ["belly"]}
var ship: ShowShip
var car: ShowCar
var chart: AltitudeChart
var length := 13.0


func _init() -> void:
	super()
	title = "Hangar"; kicker = "Your ship"
	show_room = ShowRoom.new(HangarSet.new())
	show_room.anchor = Vector2(0.40, 0.10)
	rail_top = 136.0


func build() -> void:
	if ctx.has("island"): kicker = "%s, pad side" % Db.ISLANDS[ctx.island].name
	for k in PriceList.ship_keys(Profile.ship_build()): PriceList.grant(k)
	ship = ShowShip.new()
	show_room.table.add_child(ship)
	car = ShowCar.new()
	show_room.table.add_child(car)
	chart = AltitudeChart.new()
	chart.visible = false; chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(chart, Rect2(806, 118, 0, 530))
	chart.anchor_right = 1.0; chart.offset_right = -PAD
	super()


func sections() -> Array:
	return [[&"ships", "Ships"], [&"", "Hull"], [&"nose", "Nose"], [&"wing", "Wings"], [&"tail", "Tail"], [&"paint", "Paint"],
		[&"", "Arms"], [&"guns", "Guns"], [&"missiles", "Missiles"], [&"", "Core"], [&"shard", "Lift shard"], [&"reactor", "Reactor"], [&"shield", "Shield"],
		[&"", "Crew"], [&"jobs", "Job board"], [&"cars", "Cars"]]


func active_build() -> Dictionary: return Profile.ship_build()


func put_on_show(b: Dictionary) -> void:
	ship.show_build(b)
	length = float(Db.SHIPS[StringName(b.id)].length)
	(show_room.room as HangarSet).fit_to(length)
	car.position = Vector3(length * 0.34, 0, ship.box.end.z + 2.6)
	car.rotation.y = -0.6
	if section != &"cars" or shown_build.get("_car", {}).is_empty(): car.show_build(Profile.car_build())
	chart.show_build(b)


func fill(id: StringName) -> void:
	chart.visible = id == &"shard"
	super(id)


## Distances scale with the ship, so an Ox fills the same frame as a Kestrel.
func shot_for(n: StringName) -> Dictionary:
	var l := length
	var mid := Vector3(0, ship.feet * 0.9 if ship else 1.5, 0)
	match n:
		&"nose": return {yaw = 150.0, pitch = 6.0, dist = l * 1.15, look = mid + Vector3(0, 0, -l * 0.30), spin = false}
		&"wing": return {yaw = 128.0, pitch = 20.0, dist = l * 1.55, look = mid, spin = false}
		&"tail": return {yaw = 34.0, pitch = 13.0, dist = l * 1.20, look = mid + Vector3(0, l * 0.04, l * 0.28), spin = false}
		&"shard": return {yaw = 28.0, pitch = 16.0, dist = l * 1.1, look = ship.marker("shard") if ship else mid, spin = false}
		&"reactor", &"shield": return {yaw = 38.0, pitch = 9.0, dist = l * 1.45, look = mid, spin = false}
		&"guns", &"missiles": return {yaw = 156.0, pitch = 4.0, dist = l * 1.35, look = mid + Vector3(0, 0, -l * 0.15), spin = false}
		&"cars", &"jobs": return {yaw = 26.0, pitch = 7.0, dist = l * 0.7 + 5.0, look = car.position + Vector3(-1.2, 0.8, -0.8) if car else mid, spin = false}
	if String(n).begins_with("gun_") or String(n).begins_with("missile_"):
		var at := ship.marker(String(n).get_slice("_", 0) + "_", int(String(n).get_slice("_", 1)))
		return {yaw = 180.0 - signf(at.x) * 24.0, pitch = 3.0, dist = l * 0.42 + 2.2, look = at, spin = false}
	return {yaw = 146.0, pitch = 7.0, dist = l * 1.95, look = mid, spin = true}


func items_for(id: StringName) -> Array[ShopItem]:
	var out: Array[ShopItem] = []
	var b := active_build()
	match id:
		&"ships":
			for s: StringName in Db.player_ships(): out.append(_ship_item(s))
		&"nose", &"wing", &"tail":
			for n in PriceList.SHIP_KIT[id].size():
				var k: Array = PriceList.SHIP_KIT[id][n]
				out.append(ShopItem.make(k[0], SLOT_BLURB[id], k[1]).cosmetic(StringName("ship:%s:%s:%d" % [b.id, id, n]),
					func() -> bool: return int(active_build().kit[id]) == n, func(x: Dictionary) -> void: x.kit[id] = n, Profile.edit_ship))
		&"paint":
			out.append(_colour("Hull colour", "Visible for several kilometres. Choose accordingly.", &"paint"))
			out.append(_colour("Second colour", "Nose, fins and your marker on everyone's radar.", &"paint2"))
			out.append(_colour("Engine glow", "Exhaust, trim lights and the trail you leave.", &"glow"))
			out.append(ShopItem.make("#Finish"))
			for f: StringName in Db.PAINT_FINISHES:
				out.append(ShopItem.make(Db.PAINT_FINISHES[f], GarageScreen.FINISH_BLURB[f] + " Once bought it works on the car as well.", PriceList.FINISH[f]).cosmetic(StringName("finish:%s" % f),
					func() -> bool: return active_build().finish == f, func(x: Dictionary) -> void: x.finish = f, Profile.edit_ship))
		&"guns": out = _mounts("guns", "gun_", _gun_list)
		&"missiles": out = _mounts("missiles", "missile_", _missile_list)
		&"shard":
			for s: StringName in Db.SHARDS:
				var d: Dictionary = Db.SHARDS[s]
				var i := ShopItem.make(d.name, "%s Hovering is free within %d m of %+d m." % [d.desc, int(d.get("band", Tuning.FLOAT_BAND)), int(d.altitude)], d.price)
				i.sub = "%+d m, band %d m" % [int(d.altitude), int(d.get("band", Tuning.FLOAT_BAND))]
				out.append(i.part("shards", s, func() -> bool: return active_build().shard == s, func(x: Dictionary) -> void: x.shard = s, Profile.edit_ship))
		&"reactor":
			for r: StringName in Db.REACTORS:
				var i := ShopItem.make(Db.REACTORS[r].name, REACTOR_BLURB.get(r, ""), Db.REACTORS[r].price)
				i.show_stats = true
				out.append(i.part("reactors", r, func() -> bool: return active_build().reactor == r, func(x: Dictionary) -> void: x.reactor = r, Profile.edit_ship))
		&"shield":
			for s: StringName in Db.SHIELDS:
				var i := ShopItem.make(Db.SHIELDS[s].name, SHIELD_BLURB.get(s, ""), Db.SHIELDS[s].price)
				i.show_stats = true
				out.append(i.part("shields", s, func() -> bool: return active_build().shield == s, func(x: Dictionary) -> void: x.shield = s, Profile.edit_ship))
		&"jobs":
			var i := ShopItem.make("Open the job board", "Contracts on %s, and whatever Juno has in mind." % Db.ISLANDS[_island()].name)
			i.opens = func() -> Array[ShopItem]: return []
			i.verbs = [""]
			i.set_meta(&"go", func() -> void: stack.push(JobsScreen.new(), {island = _island()}))
			out.append(i)
		&"cars":
			for c: StringName in Db.player_cars():
				if Profile.owns_car(c): out.append(_car_item(c))
			var i := ShopItem.make("Into the garage", "Buy, paint and tune cars. Bram is in a mood, so the usual.")
			i.opens = func() -> Array[ShopItem]: return []
			i.verbs = [""]
			i.set_meta(&"go", func() -> void: stack.push(GarageScreen.new(), ctx))
			out.append(i)
	return out


func _island() -> StringName: return ctx.get("island", Profile.data.last_island)


## Some rows are doors to other screens.
func act() -> void:
	if current and current.has_meta(&"go"):
		Sfx.play(&"ui_accept", -4.0)
		(current.get_meta(&"go") as Callable).call()
		return
	super()


## Coming back from the garage the car behind the ramp may be another one.
func shown() -> void:
	if car and not rail.is_empty():
		open(section, true)


func _colour(t: String, blurb: String, field: StringName) -> ShopItem:
	var i := ShopItem.make(t, blurb, PriceList.SHIP_SPRAY[field])
	i.paint_field = field
	i.fit = Profile.edit_ship
	return i


func _ship_item(id: StringName) -> ShopItem:
	var d: Dictionary = Db.SHIPS[id]
	var i := ShopItem.make(d.name, "%s %d guns, %d missile rack%s, %d tonnes of hold." % [d.desc, d.guns, d.missiles, "" if int(d.missiles) == 1 else "s", d.cargo], int(d.price))
	i.sub = d.cls
	i.show_stats = true
	i.verbs = ["Flying it", "Fly this one", "Buy it"]
	i.fitted = func() -> bool: return Profile.data.active_ship == id
	i.owned = func() -> bool: return Profile.owns_ship(id)
	i.pay = func() -> bool: return Profile.buy_ship(id)
	i.fit = func(_p: Callable) -> void:
		Profile.set_active_ship(id)
		for k in PriceList.ship_keys(Profile.ship_build()): PriceList.grant(k)
	i.swap = func() -> Dictionary: return Profile.data.ships[id] if Profile.owns_ship(id) else Db.default_ship_build(id)
	return i


func _car_item(id: StringName) -> ShopItem:
	var i := ShopItem.make(Db.CARS[id].name, "%s Rolls out of the hold when you land." % Db.CARS[id].desc)
	i.sub = Db.CARS[id].cls
	i.verbs = ["In the hold", "Load this one", ""]
	i.fitted = func() -> bool: return Profile.data.active_car == id
	i.owned = func() -> bool: return true
	i.fit = func(_p: Callable) -> void: Profile.set_active_car(id)
	i.swap = func() -> Dictionary:
		var b := active_build().duplicate(true)
		b._car = Profile.data.cars[id]
		return b
	return i


func _present(b: Dictionary) -> void:
	super(b)
	if b.has("_car"): car.show_build(b._car)


# ------------------------------------------------------------------ weapons
func _mounts(field: String, marker: String, list: Callable) -> Array[ShopItem]:
	var out: Array[ShopItem] = []
	var have: Array = active_build().get(field, [])
	var table: Dictionary = Db.GUNS if field == "guns" else Db.MISSILES
	var names: Array = WHERE.get(have.size(), [])
	var noun := "gun" if field == "guns" else "rack"
	if have.size() > 1:
		var same := have.all(func(x: StringName) -> bool: return x == have[0])
		var i := ShopItem.make("Every %s" % noun, "Buy a weapon once and it fits every mount you have. Fill them all in one go.")
		i.verbs = [table[have[0]].name if same else "Mixed"]
		i.shot = StringName(field)
		i.opens = func() -> Array[ShopItem]: return list.call(-1)
		out.append(i)
	for n in have.size():
		var where: String = names[n] if n < names.size() else str(n + 1)
		var i := ShopItem.make("%s %d, %s" % [noun.capitalize(), n + 1, where], "%s. %s" % [table[have[n]].name, (GUN_BLURB if field == "guns" else MISSILE_BLURB).get(have[n], "")])
		i.verbs = [table[have[n]].name]
		i.shot = StringName("%s%d" % [marker, n])
		i.opens = func() -> Array[ShopItem]: return list.call(n)
		out.append(i)
	return out


## n = mount, or -1 for all of them.
static func _set_mount(b: Dictionary, field: String, n: int, id: StringName) -> void:
	var a: Array = b[field].duplicate()
	for k in a.size():
		if n < 0 or k == n: a[k] = id
	b[field] = a


func _has_mount(field: String, n: int, id: StringName) -> bool:
	var a: Array = active_build()[field]
	return a.all(func(x: StringName) -> bool: return x == id) if n < 0 else a[n] == id


func _gun_list(n: int) -> Array[ShopItem]: return _weapon_list(Db.GUNS, "guns", GUN_BLURB, n)
func _missile_list(n: int) -> Array[ShopItem]: return _weapon_list(Db.MISSILES, "missiles", MISSILE_BLURB, n)


func _weapon_list(table: Dictionary, field: String, blurbs: Dictionary, n: int) -> Array[ShopItem]:
	var out: Array[ShopItem] = []
	for id: StringName in table:
		var d: Dictionary = table[id]
		var i := ShopItem.make(d.name, blurbs.get(id, ""), int(d.get("price", 0)))
		i.show_stats = true
		i.set_meta(&"weapon", id); i.set_meta(&"field", field); i.set_meta(&"mount", n)
		if d.get("relic", false) and not Profile.has_part(field, id):
			i.why = "Relic. %s has it" % _cloud_with(id)
		i.shot = StringName("%s_%d" % ["gun" if field == "guns" else "missile", n]) if n >= 0 else StringName(field)
		out.append(i.part(field, id, _has_mount.bind(field, n, id), _set_mount.bind(field, n, id), Profile.edit_ship))
	return out


static func _cloud_with(relic: StringName) -> String:
	for c: Dictionary in Db.CLOUDS.values():
		if c.relic == relic: return c.name
	return "A danger cloud"


# ------------------------------------------------------------------ numbers
func stats_for(now: Dictionary, then: Dictionary) -> Array:
	if current and current.has_meta(&"weapon"): return _weapon_stats()
	var a := Db.ship_stats(now); var b := Db.ship_stats(then)
	match section:
		&"reactor":
			var ha := ShipFlight.hover_range(a.float_band, a.regen, Db.SHIPS[StringName(now.id)].regen); var hb := ShipFlight.hover_range(b.float_band, b.regen, Db.SHIPS[StringName(then.id)].regen)
			return [
				["Cell", a.energy, b.energy, 260.0, "%d" % roundi(b.energy)],
				["Recharge", a.regen, b.regen, 40.0, "%.0f /s" % b.regen],
				["Trigger", trigger_time(now), trigger_time(then), 60.0, _seconds(trigger_time(then))],
				["Burner", burner_time(now), burner_time(then), 40.0, _seconds(burner_time(then))],
				["Altitude", minf(ha, 900.0), minf(hb, 900.0), 900.0, "±%d m" % roundi(hb) if hb < 900.0 else "anywhere"],
			]
		&"shield":
			return [
				["Strength", a.shield, b.shield, 900.0, "%d" % roundi(b.shield)],
				["Recharge", a.shield_recharge, b.shield_recharge, 65.0, "%d /s" % roundi(b.shield_recharge)],
				["Delay", a.shield_delay, b.shield_delay, 6.0, "%.1f s" % b.shield_delay, true],
				["Refill", a.shield / a.shield_recharge + a.shield_delay, b.shield / b.shield_recharge + b.shield_delay, 40.0, "%d s" % roundi(b.shield / b.shield_recharge + b.shield_delay), true],
			]
	return [
		["Hull", a.hull, b.hull, 1400.0, "%d" % roundi(b.hull)],
		["Shield", a.shield, b.shield, 900.0, "%d" % roundi(b.shield)],
		["Energy", a.energy, b.energy, 260.0, "%d" % roundi(b.energy)],
		["Turning", a.turn, b.turn, 95.0, "%d°/s" % roundi(b.turn)],
		["Agility", a.agility, b.agility, 6.0, "%.1f" % b.agility],
		["Hold", a.cargo, b.cargo, 20.0, "%d t" % int(b.cargo)],
	]


static func _seconds(t: float) -> String: return "%d s" % roundi(t) if t < 60.0 else "forever"


## Seconds of holding the trigger before a full cell runs dry.
static func trigger_time(b: Dictionary) -> float:
	var s := Db.ship_stats(b)
	var use := 0.0
	for g: StringName in b.guns: use += float(Db.gun(g).energy) / float(Db.gun(g).refire)
	return minf(float(s.energy) / maxf(use - float(s.regen), 0.001), 60.0)


static func burner_time(b: Dictionary) -> float:
	var s := Db.ship_stats(b)
	return minf(float(s.energy) / maxf(ShipFlight.BOOST_COST * float(Db.SHIPS[StringName(b.id)].regen) - float(s.regen), 0.001), 60.0)


func _weapon_stats() -> Array:
	var id: StringName = current.get_meta(&"weapon"); var field: String = current.get_meta(&"field"); var n: int = current.get_meta(&"mount")
	var was: StringName = active_build()[field][maxi(n, 0)]
	if field == "guns":
		var a := gun_numbers(was); var b := gun_numbers(id)
		return [
			["On shields", a.shield, b.shield, 160.0, "%d /s" % roundi(b.shield)],
			["On hull", a.hull, b.hull, 180.0, "%d /s" % roundi(b.hull)],
			["Reach", a.reach, b.reach, 1400.0, "%d m" % roundi(b.reach)],
			["Shot speed", a.speed, b.speed, 1000.0, "%d m/s" % roundi(b.speed) if b.speed < 1000.0 else "instant"],
			["Energy", a.energy, b.energy, 12.0, "%.1f /s" % b.energy, true],
		]
	var x: Dictionary = Db.missile(was); var y: Dictionary = Db.missile(id)
	return [
		["Damage", float(x.dmg) * int(x.get("count", 1)), float(y.dmg) * int(y.get("count", 1)), 320.0, "%d" % roundi(float(y.dmg) * int(y.get("count", 1)))],
		["Blast", x.radius, y.radius, 140.0, "%d m" % int(y.radius)],
		["Turning", x.turn, y.turn, 170.0, "%d°/s" % int(y.turn) if y.turn > 0.0 else "none"],
		["Speed", x.speed, y.speed, 440.0, "%d m/s" % int(y.speed)],
		["Rack", x.ammo, y.ammo, 16.0, "%d" % int(y.ammo)],
		["Reload", x.refire, y.refire, 6.0, "%.1f s" % y.refire, true],
	]


static func gun_numbers(id: StringName) -> Dictionary:
	var g := Db.gun(id)
	var dps := float(g.dmg) * int(g.get("count", 1)) / float(g.refire)
	return {shield = dps * float(g.get("shield_mult", 1.0)), hull = dps * float(g.get("hull_mult", 1.0)), energy = float(g.energy) / float(g.refire),
		reach = float(g.range) if g.has("range") else float(g.speed) * float(g.life), speed = float(g.speed) if float(g.speed) > 0.0 else 1000.0}
