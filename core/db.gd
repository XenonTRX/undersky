extends Node
## Static game data. IDs are StringNames and are the contract between every system, save file and model.
## Models live at res://assets/models/{ships,cars}/<id>.glb unless "model" says otherwise.

# ---------------------------------------------------------------- characters (radio cast)
const CHARACTERS := {
	&"juno": {name = "Juno Vex", species = "lynx", role = "Fixer", color = Color("ff4fa3"), pitch = 1.12},
	&"bram": {name = "Bram Oduya", species = "badger", role = "Mechanic", color = Color("ffb347"), pitch = 0.72},
	&"sable": {name = "Sable Quill", species = "raven", role = "Hacker", color = Color("8f7bff"), pitch = 1.3},
	&"pip": {name = "Pip Marrow", species = "red panda", role = "Wingmate", color = Color("ff7043"), pitch = 1.55},
	&"isolde": {name = "Dr. Isolde Wren", species = "axolotl", role = "Relic scholar", color = Color("4fe3d1"), pitch = 1.38},
	&"vesper": {name = "Vesper Lune", species = "snow leopard", role = "Rival racer", color = Color("bfe6ff"), pitch = 1.02},
	&"thorne": {name = "Cmdr. Ansel Thorne", species = "mastiff", role = "Constabulary", color = Color("4d8dff"), pitch = 0.62},
	&"rook": {name = "Rook Calloway", species = "crocodile", role = "Pirate lord", color = Color("7bd650"), pitch = 0.55},
	&"dispatch": {name = "Dispatch", species = "greyhound", role = "Constabulary", color = Color("6fa8ff"), pitch = 0.95},
}

# ---------------------------------------------------------------- islands
## pos is the island's origin: y is street level at the centre. radius is the drivable extent.
const ISLANDS := {
	&"halcyon": {name = "Halcyon Reach", tagline = "Port city. Neutral ground, mostly.", pos = Vector3(0, 0, 0), radius = 950.0,
		theme = &"port", key = Color("ff3d9a"), accent = Color("29e0ff"), police = 1, seed = 11},
	&"cinder": {name = "Cinder Row", tagline = "Foundries that never cool.", pos = Vector3(-5200, -260, 2600), radius = 850.0,
		theme = &"industrial", key = Color("ff7a1f"), accent = Color("ffd23f"), police = 2, seed = 23},
	&"vantage": {name = "Vantage", tagline = "Old money, new towers, private police.", pos = Vector3(4300, 460, -4600), radius = 1000.0,
		theme = &"corporate", key = Color("3fd8ff"), accent = Color("f4f7ff"), police = 4, seed = 37},
	&"mirrorlake": {name = "Mirrorlake", tagline = "One mountain. One road. A long way down.", pos = Vector3(-3600, 230, -5400), radius = 1000.0,
		theme = &"mountain", key = Color("7dffb0"), accent = Color("ff9ecb"), police = 1, seed = 41},
	&"palisade": {name = "The Palisade", tagline = "Constabulary fortress. Everything worth stealing.", pos = Vector3(6200, 60, 3400), radius = 800.0,
		theme = &"fortress", key = Color("4d6dff"), accent = Color("ff3b3b"), police = 5, seed = 53},
	&"tumbledown": {name = "Tumbledown", tagline = "Broken rock, bad bridges, no law.", pos = Vector3(-900, -470, 6700), radius = 900.0,
		theme = &"scrap", key = Color("b6ff3d"), accent = Color("c65bff"), police = 0, seed = 67},
}

# ---------------------------------------------------------------- danger clouds
const CLOUDS := {
	&"weeping_choir": {name = "The Weeping Choir", pos = Vector3(-2300, 60, -1700), radius = 750.0, color = Color("6a4cff"), hazard = &"lightning", relic = &"singer", tier = 1},
	&"rust_veil": {name = "Rust Veil", pos = Vector3(-3400, -380, 5200), radius = 800.0, color = Color("ff6a2b"), hazard = &"mines", relic = &"glasswind", tier = 2},
	&"pale_maw": {name = "The Pale Maw", pos = Vector3(2300, 220, 5600), radius = 900.0, color = Color("a8ffe9"), hazard = &"leviathan", relic = &"undertow", tier = 3},
	&"blackglass": {name = "Blackglass", pos = Vector3(6600, 330, -900), radius = 850.0, color = Color("ff2b6a"), hazard = &"static", relic = &"stormseed", tier = 3},
}
const RELICS := {
	&"singer": {name = "The Singer", desc = "It hums a note your targets can't stop following.", grants = &"singer"},
	&"glasswind": {name = "Glasswind Prism", desc = "Splits every shot into something hungrier.", grants = &"glasswind"},
	&"undertow": {name = "Undertow Heart", desc = "A piece of lift rock that falls sideways.", grants = &"undertow"},
	&"stormseed": {name = "Stormseed", desc = "Plant it. Leave. Quickly.", grants = &"stormseed"},
}

# ---------------------------------------------------------------- ships
## turn = deg/s peak yaw & pitch. agility = angular response (1/s). guns/missiles = hardpoint counts.
const SHIPS := {
	&"kestrel": {name = "Kestrel", cls = "Light courier", price = 0, hull = 420.0, shield = 260.0, energy = 100.0, regen = 15.0,
		turn = 78.0, agility = 4.6, accel = 55.0, guns = 2, missiles = 1, cargo = 4, length = 13.0, desc = "Small, quick and paid for."},
	&"marlin": {name = "Marlin", cls = "Gunship", price = 18000, hull = 720.0, shield = 400.0, energy = 130.0, regen = 18.0,
		turn = 62.0, agility = 3.6, accel = 45.0, guns = 3, missiles = 2, cargo = 8, length = 17.0, desc = "Three guns and no patience."},
	&"ox": {name = "Ox", cls = "Armed hauler", price = 32000, hull = 1350.0, shield = 620.0, energy = 170.0, regen = 22.0,
		turn = 42.0, agility = 2.4, accel = 32.0, guns = 4, missiles = 2, cargo = 20, length = 24.0, desc = "Takes the hit. Keeps the cargo."},
	&"wraith": {name = "Wraith", cls = "Interceptor", price = 58000, hull = 560.0, shield = 520.0, energy = 160.0, regen = 24.0,
		turn = 88.0, agility = 5.4, accel = 68.0, guns = 4, missiles = 2, cargo = 5, length = 15.0, desc = "Stolen Constabulary prototype. Don't ask."},
	# NPC only
	&"dart": {name = "Undertow Dart", cls = "Pirate fighter", npc = true, hull = 190.0, shield = 70.0, energy = 80.0, regen = 12.0,
		turn = 60.0, agility = 3.6, accel = 45.0, guns = 2, missiles = 0, cargo = 1, length = 11.0},
	&"hulk": {name = "Undertow Hulk", cls = "Pirate gunboat", npc = true, hull = 900.0, shield = 260.0, energy = 140.0, regen = 16.0,
		turn = 30.0, agility = 1.8, accel = 25.0, guns = 4, missiles = 2, cargo = 6, length = 26.0},
	&"lancer": {name = "Constabulary Lancer", cls = "Patrol interceptor", npc = true, hull = 260.0, shield = 160.0, energy = 100.0, regen = 16.0,
		turn = 66.0, agility = 4.0, accel = 52.0, guns = 2, missiles = 1, cargo = 0, length = 13.0},
	&"ferry": {name = "Skyferry", cls = "Passenger ferry", npc = true, hull = 2600.0, shield = 500.0, energy = 100.0, regen = 10.0,
		turn = 10.0, agility = 0.6, accel = 9.0, guns = 0, missiles = 0, cargo = 0, length = 70.0},
	&"freighter": {name = "Bulk Freighter", cls = "Freighter", npc = true, hull = 3200.0, shield = 700.0, energy = 100.0, regen = 10.0,
		turn = 8.0, agility = 0.5, accel = 7.0, guns = 2, missiles = 0, cargo = 40, length = 90.0},
}
## Lift shards set the altitude a ship floats at for free.
const SHARDS := {
	&"meridian": {name = "Meridian Shard", altitude = 60.0, price = 0, desc = "Floats at trade-lane height."},
	&"low": {name = "Bottomfeeder Shard", altitude = -320.0, price = 4000, desc = "Lives down with Cinder Row and Tumbledown."},
	&"high": {name = "Vantage Shard", altitude = 480.0, price = 6000, desc = "Rides above the lanes, where patrols have to climb to reach you."},
	&"wild": {name = "Restless Shard", altitude = 60.0, price = 14000, band = 220.0, desc = "Never quite settled. Four times the free band."},
}
const REACTORS := {
	&"r1": {name = "Tinker Cell", energy = 1.0, regen = 1.0, price = 0},
	&"r2": {name = "Foundry Core", energy = 1.25, regen = 1.25, price = 6500},
	&"r3": {name = "Palisade Core", energy = 1.5, regen = 1.6, price = 19000},
}
const SHIELDS := {
	&"s1": {name = "Glint Shield", mult = 1.0, recharge = 22.0, delay = 4.0, price = 0},
	&"s2": {name = "Bulwark Shield", mult = 1.45, recharge = 26.0, delay = 4.5, price = 7000},
	&"s3": {name = "Mirror Shield", mult = 1.25, recharge = 60.0, delay = 2.2, price = 17000},
}
## kind: bolt | slug | pellets | beam | homing | gravity | prism. energy per shot. refire = s. arc = deg of gimbal.
const GUNS := {
	&"pulse": {name = "Pulse Repeater", kind = &"bolt", dmg = 14.0, refire = 0.14, speed = 650.0, energy = 1.1, life = 1.6, spread = 0.25, color = Color("38e1ff"), price = 0},
	&"autocannon": {name = "Rivet Autocannon", kind = &"slug", dmg = 21.0, refire = 0.17, speed = 780.0, energy = 0.7, life = 1.4, spread = 0.7, color = Color("ffc14d"), price = 4500, shield_mult = 0.6, hull_mult = 1.4},
	&"scatter": {name = "Scatterlight", kind = &"pellets", dmg = 9.0, count = 8, refire = 0.62, speed = 560.0, energy = 5.0, life = 0.8, spread = 3.2, color = Color("ff5fd0"), price = 6000},
	&"lance": {name = "Sunlance", kind = &"beam", dmg = 95.0, refire = 1.5, speed = 0.0, range = 900.0, energy = 15.0, life = 0.25, spread = 0.0, color = Color("ffe9a8"), price = 15000, shield_mult = 1.5, hull_mult = 0.8},
	# relic weapons, only found in danger clouds
	&"singer": {name = "The Singer", kind = &"homing", dmg = 20.0, refire = 0.3, speed = 330.0, energy = 2.6, life = 4.0, spread = 7.0, turn = 150.0, color = Color("a78bff"), relic = true},
	&"glasswind": {name = "Glasswind", kind = &"prism", dmg = 26.0, refire = 0.42, speed = 620.0, energy = 4.0, life = 1.6, spread = 0.2, split = 4, color = Color("ffd0a0"), relic = true},
	&"undertow": {name = "Undertow", kind = &"gravity", dmg = 40.0, refire = 2.4, speed = 240.0, energy = 18.0, life = 3.0, spread = 0.0, radius = 90.0, color = Color("8dffe0"), relic = true},
}
const MISSILES := {
	&"dart": {name = "Dart", kind = &"homing", dmg = 160.0, refire = 1.2, speed = 260.0, turn = 95.0, life = 7.0, ammo = 12, radius = 9.0, color = Color("ff8a3d"), price = 0},
	&"disruptor": {name = "Cruise Disruptor", kind = &"disruptor", dmg = 15.0, refire = 2.0, speed = 420.0, turn = 130.0, life = 6.0, ammo = 16, radius = 25.0, color = Color("5fd0ff"), price = 3000},
	&"swarm": {name = "Swarm Rack", kind = &"swarm", dmg = 42.0, count = 6, refire = 2.6, speed = 230.0, turn = 160.0, life = 5.0, ammo = 8, radius = 6.0, color = Color("ff4f7b"), price = 9500},
	&"stormseed": {name = "Stormseed", kind = &"mine", dmg = 300.0, refire = 5.0, speed = 40.0, turn = 0.0, life = 14.0, ammo = 4, radius = 140.0, color = Color("ff2b6a"), relic = true},
}

# ---------------------------------------------------------------- cars
## top = m/s without nitrous. accel = m/s^2 off the line. grip = lateral g-ish. drift = 0 grippy .. 1 loose.
const CARS := {
	&"stray": {name = "Stray", cls = "Hot hatch", price = 0, mass = 1050.0, top = 66.0, accel = 12.5, grip = 1.12, drift = 0.35, brake = 26.0, armor = 260.0, nitro = 4.0, desc = "Dented, loyal, louder than it looks."},
	&"ronin": {name = "Ronin", cls = "Drift coupe", price = 12000, mass = 1230.0, top = 72.0, accel = 13.5, grip = 1.08, drift = 0.8, brake = 27.0, armor = 280.0, nitro = 4.5, desc = "Prefers to travel sideways."},
	&"magnate": {name = "Magnate", cls = "Muscle", price = 21000, mass = 1700.0, top = 77.0, accel = 15.5, grip = 0.98, drift = 0.6, brake = 23.0, armor = 460.0, nitro = 5.0, desc = "Roadblocks are a suggestion."},
	&"seraph": {name = "Seraph", cls = "Hypercar", price = 62000, mass = 1350.0, top = 90.0, accel = 19.0, grip = 1.35, drift = 0.3, brake = 34.0, armor = 240.0, nitro = 6.0, desc = "Vantage money, Tumbledown plates."},
	# NPC only
	&"cruiser": {name = "Constabulary Cruiser", cls = "Police", npc = true, mass = 1450.0, top = 74.0, accel = 14.5, grip = 1.2, drift = 0.3, brake = 28.0, armor = 260.0, nitro = 3.0},
	&"bastion": {name = "Bastion", cls = "Police heavy", npc = true, mass = 2900.0, top = 66.0, accel = 11.0, grip = 1.05, drift = 0.2, brake = 22.0, armor = 700.0, nitro = 3.0},
	&"sedan": {name = "Sedan", cls = "Traffic", npc = true, mass = 1300.0, top = 38.0, accel = 6.0, grip = 1.0, drift = 0.2, brake = 18.0, armor = 120.0, nitro = 0.0},
	&"van": {name = "Van", cls = "Traffic", npc = true, mass = 1900.0, top = 32.0, accel = 4.5, grip = 0.9, drift = 0.2, brake = 15.0, armor = 180.0, nitro = 0.0},
	&"taxi": {name = "Taxi", cls = "Traffic", npc = true, mass = 1350.0, top = 42.0, accel = 7.0, grip = 1.0, drift = 0.3, brake = 18.0, armor = 120.0, nitro = 0.0},
	&"armored": {name = "Armored Truck", cls = "Bullion truck", npc = true, mass = 5200.0, top = 40.0, accel = 5.0, grip = 1.0, drift = 0.1, brake = 14.0, armor = 1100.0, nitro = 0.0},
}
## Upgrade stages 0..3; price is per stage [1,2,3].
const CAR_UPGRADES := {
	&"engine": {name = "Engine", price = [2500, 6000, 14000], desc = "Acceleration and top speed."},
	&"nitro": {name = "Nitrous", price = [1800, 4500, 10000], desc = "Bigger bottle, harder kick."},
	&"tires": {name = "Tyres", price = [1500, 4000, 9000], desc = "Grip and braking."},
	&"weight": {name = "Weight reduction", price = [2000, 5000, 11000], desc = "Quicker everything, lighter hits."},
	&"armor": {name = "Armour", price = [1500, 4000, 9500], desc = "Survive the ramming."},
}
const GADGETS := {
	&"none": {name = "Empty slot", price = 0, cooldown = 0.0, desc = ""},
	&"emp": {name = "EMP Burst", price = 5000, cooldown = 22.0, desc = "Kills engines around you for a few seconds."},
	&"oil": {name = "Slick Dropper", price = 2500, cooldown = 14.0, desc = "Whoever is behind you isn't for long."},
	&"ram": {name = "Shock Ram", price = 7000, cooldown = 18.0, desc = "Launches whatever is in front of you."},
	&"jammer": {name = "Radio Jammer", price = 9000, cooldown = 45.0, desc = "Heat cools fast and radar goes dark."},
}
## Cosmetic options shared by all cars. Body kits are per-model variants (front/rear/skirt/hood/spoiler).
const PAINT_FINISHES := {&"gloss": "Gloss", &"metallic": "Metallic", &"matte": "Matte", &"pearl": "Pearl", &"chrome": "Chrome"}
const DECALS := {&"none": "None", &"stripes": "Twin stripes", &"tribal": "Razorwave", &"circuit": "Circuit", &"splatter": "Splatter", &"scales": "Scales", &"flame": "Cold flame"}
const RIM_COUNT := 6
const KIT_SLOTS := {&"front": 3, &"rear": 3, &"skirt": 3, &"hood": 3, &"spoiler": 4}
const SHIP_KIT_SLOTS := {&"nose": 2, &"wing": 3, &"tail": 2}


# ---------------------------------------------------------------- defaults
func default_ship_build(id: StringName) -> Dictionary:
	var s: Dictionary = SHIPS[id]
	var guns: Array = []
	for i in int(s.guns):
		guns.append(&"pulse")
	var missiles: Array = []
	for i in int(s.missiles):
		missiles.append(&"dart")
	return {id = id, paint = Color("c8ccd8"), paint2 = Color("ff3d9a"), glow = Color("38e1ff"), finish = &"metallic",
		kit = {nose = 0, wing = 0, tail = 0}, guns = guns, missiles = missiles, shard = &"meridian", reactor = &"r1", shield = &"s1"}


func default_car_build(id: StringName) -> Dictionary:
	return {id = id, paint = Color("7a1fd1"), paint2 = Color("12e2ff"), finish = &"gloss", decal = &"none", neon = Color("12e2ff"), neon_on = true,
		rim = 0, rim_color = Color("d8dce6"), tint = 0.6, kit = {front = 0, rear = 0, skirt = 0, hood = 0, spoiler = 0},
		upgrades = {engine = 0, nitro = 0, tires = 0, weight = 0, armor = 0}, gadget = &"none"}


# ---------------------------------------------------------------- effective stats
func ship_stats(build: Dictionary) -> Dictionary:
	var out: Dictionary = (SHIPS[StringName(build.id)] as Dictionary).duplicate(true)
	var reactor: Dictionary = REACTORS[StringName(build.get("reactor", &"r1"))]
	var shield: Dictionary = SHIELDS[StringName(build.get("shield", &"s1"))]
	var shard: Dictionary = SHARDS[StringName(build.get("shard", &"meridian"))]
	out.energy *= float(reactor.energy)
	out.regen *= float(reactor.regen)
	out.shield *= float(shield.mult)
	out.shield_recharge = float(shield.recharge)
	out.shield_delay = float(shield.delay)
	out.float_altitude = float(build.get("float_altitude", shard.altitude))
	out.float_band = float(shard.get("band", Tuning.FLOAT_BAND))
	return out


func car_stats(build: Dictionary) -> Dictionary:
	var out: Dictionary = (CARS[StringName(build.id)] as Dictionary).duplicate(true)
	var up: Dictionary = build.get("upgrades", {})
	var e := int(up.get("engine", 0)); var n := int(up.get("nitro", 0)); var t := int(up.get("tires", 0))
	var w := int(up.get("weight", 0)); var a := int(up.get("armor", 0))
	out.accel *= 1.0 + 0.09 * e + 0.04 * w
	out.top *= 1.0 + 0.045 * e
	out.nitro *= 1.0 + 0.3 * n
	out.nitro_power = 1.0 + 0.14 * n
	out.grip *= 1.0 + 0.06 * t + 0.015 * w
	out.brake *= 1.0 + 0.07 * t + 0.03 * w
	out.mass *= 1.0 - 0.05 * w
	out.armor *= 1.0 + 0.3 * a
	return out


func gun(id: StringName) -> Dictionary: return GUNS.get(id, GUNS[&"pulse"])
func missile(id: StringName) -> Dictionary: return MISSILES.get(id, MISSILES[&"dart"])
func character(id: StringName) -> Dictionary: return CHARACTERS.get(id, {name = String(id).capitalize(), role = "", species = "", color = Color.WHITE, pitch = 1.0})
func player_ships() -> Array: return SHIPS.keys().filter(func(k: StringName) -> bool: return not SHIPS[k].get("npc", false))
func player_cars() -> Array: return CARS.keys().filter(func(k: StringName) -> bool: return not CARS[k].get("npc", false))


## Island whose drivable area (plus margin) contains pos, or &"".
func island_at(pos: Vector3, margin: float = 250.0) -> StringName:
	for id: StringName in ISLANDS:
		var d: Dictionary = ISLANDS[id]
		var p: Vector3 = d.pos
		if Vector2(pos.x - p.x, pos.z - p.z).length() < float(d.radius) + margin and absf(pos.y - p.y) < 500.0:
			return id
	return &""
