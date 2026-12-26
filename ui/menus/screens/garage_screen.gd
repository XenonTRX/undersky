class_name GarageScreen
extends ShopScreen
## Bram's garage: cars, body, paint, performance.

const SHOTS := {
	&"cars": {yaw = 147.0, pitch = 5.5, dist = 7.4, look = Vector3(0, 0.55, 0), spin = true},
	&"front": {yaw = 158.0, pitch = 5.0, dist = 5.0, look = Vector3(0, 0.45, -1.2), spin = false},
	&"rear": {yaw = 24.0, pitch = 6.0, dist = 5.0, look = Vector3(0, 0.52, 1.2), spin = false},
	&"skirt": {yaw = 112.0, pitch = 3.0, dist = 5.6, look = Vector3(0, 0.40, 0), spin = false},
	&"hood": {yaw = 156.0, pitch = 23.0, dist = 5.9, look = Vector3(0, 0.70, -0.9), spin = false},
	&"spoiler": {yaw = 32.0, pitch = 13.0, dist = 5.2, look = Vector3(0, 0.85, 1.3), spin = false},
	&"rims": {yaw = 118.0, pitch = 4.0, dist = 3.3, look = Vector3(-0.75, 0.38, -1.25), spin = false},
	&"paint": {yaw = 140.0, pitch = 9.0, dist = 7.0, look = Vector3(0, 0.55, 0), spin = true},
	&"decal": {yaw = 122.0, pitch = 11.0, dist = 6.6, look = Vector3(0, 0.55, 0), spin = false},
	&"neon": {yaw = 128.0, pitch = 4.0, dist = 7.2, look = Vector3(0, 0.45, 0), spin = true},
	&"glass": {yaw = 130.0, pitch = 12.0, dist = 5.2, look = Vector3(0, 0.95, 0.1), spin = false},
	&"tune": {yaw = 140.0, pitch = 6.0, dist = 7.0, look = Vector3(0, 0.5, 0), spin = false},
	&"exhaust": {yaw = 20.0, pitch = 3.0, dist = 4.0, look = Vector3(0, 0.35, 1.6), spin = false},
	&"gadget": {yaw = 38.0, pitch = 8.0, dist = 6.4, look = Vector3(0, 0.5, 0.4), spin = false},
}
const SLOT_BLURB := {
	&"front": "The first thing a roadblock sees.", &"rear": "The last thing a patrol car sees.", &"skirt": "Lower looks faster. Kerbs disagree.",
	&"hood": "Lets the heat out and the noise with it.", &"spoiler": "Mostly for the argument it starts.",
}
const RIM_BLURB := ["Came with the car. So did the kerb marks.", "Forty spokes to clean. You will not clean them.", "Deep enough to lose a wheel nut in.",
	"Looks like it is moving when it is not.", "Expensive enough to park carefully.", "Lit from inside. Bram fitted the wiring and denies it."]
const FINISH_BLURB := {&"gloss": "Straight colour under deep lacquer.", &"metallic": "Flake in the paint. Comes alive under street light.",
	&"matte": "Swallows neon whole.", &"pearl": "Changes its mind as you walk past.", &"chrome": "A mirror with number plates."}
const TUNE_SHOT := {&"engine": &"hood", &"nitro": &"exhaust", &"tires": &"rims", &"weight": &"skirt", &"armor": &"front"}
var car: ShowCar


func _init() -> void:
	super()
	title = "Garage"; kicker = "Bram Oduya, tuning and regrets"
	show_room = ShowRoom.new(GarageSet.new())


func build() -> void:
	if ctx.has("island"): kicker = "%s, bay 3" % Db.ISLANDS[ctx.island].name
	for k in PriceList.car_keys(Profile.car_build()): PriceList.grant(k)
	car = ShowCar.new()
	show_room.table.add_child(car)
	super()


func sections() -> Array:
	return [[&"cars", "Cars"], [&"", "Body"], [&"front", "Front"], [&"rear", "Rear"], [&"skirt", "Skirts"], [&"hood", "Bonnet"], [&"spoiler", "Wing"],
		[&"", "Look"], [&"paint", "Paint"], [&"decal", "Decals"], [&"rims", "Rims"], [&"neon", "Neon"], [&"glass", "Glass"],
		[&"", "Go"], [&"tune", "Tuning"], [&"gadget", "Gadgets"]]


func active_build() -> Dictionary: return Profile.car_build()
func put_on_show(b: Dictionary) -> void: car.show_build(b)
func shot_for(n: StringName) -> Dictionary: return SHOTS.get(n, SHOTS[&"cars"])


func fill(id: StringName) -> void:
	show_room.room.want_dark = 1.0 if id == &"neon" else 0.0
	super(id)


func items_for(id: StringName) -> Array[ShopItem]:
	var out: Array[ShopItem] = []
	var b := active_build()
	match id:
		&"cars":
			for c: StringName in Db.player_cars(): out.append(_car_item(c))
		&"front", &"rear", &"skirt", &"hood", &"spoiler":
			for n in PriceList.KIT[id].size():
				var k: Array = PriceList.KIT[id][n]
				out.append(ShopItem.make(k[0], SLOT_BLURB[id], k[1]).cosmetic(StringName("car:%s:%s:%d" % [b.id, id, n]),
					func() -> bool: return int(active_build().kit[id]) == n, func(x: Dictionary) -> void: x.kit[id] = n, Profile.edit_car))
		&"rims":
			for n in Db.RIM_COUNT:
				out.append(ShopItem.make(PriceList.RIMS[n][0], RIM_BLURB[n], PriceList.RIMS[n][1]).cosmetic(StringName("rim:%d" % n),
					func() -> bool: return int(active_build().rim) == n, func(x: Dictionary) -> void: x.rim = n, Profile.edit_car))
			out.append(_colour("Rim colour", "The metal of the wheel, any shade you like.", &"rim_color"))
		&"paint":
			out.append(_colour("Main colour", "The body, nose to tail.", &"paint"))
			out.append(_colour("Second colour", "Lower body, trim and whatever the decal draws.", &"paint2"))
			out.append(ShopItem.make("#Finish"))
			for f: StringName in Db.PAINT_FINISHES:
				out.append(ShopItem.make(Db.PAINT_FINISHES[f], FINISH_BLURB[f] + " Once bought it works on the ship as well.", PriceList.FINISH[f]).cosmetic(StringName("finish:%s" % f),
					func() -> bool: return active_build().finish == f, func(x: Dictionary) -> void: x.finish = f, Profile.edit_car))
		&"decal":
			for d: StringName in Db.DECALS:
				out.append(ShopItem.make(Db.DECALS[d] if d != &"none" else "Plain", "Drawn in your second colour." if d != &"none" else "Nothing but paint.", PriceList.DECAL[d]).cosmetic(StringName("decal:%s" % d),
					func() -> bool: return active_build().decal == d, func(x: Dictionary) -> void: x.decal = d, Profile.edit_car))
		&"neon":
			for on: bool in [true, false]:
				out.append(ShopItem.make("Tubes on" if on else "Tubes off", "Under the sills. The police can see it too." if on else "For people who enjoy not being followed.").cosmetic(&"neon",
					func() -> bool: return bool(active_build().neon_on) == on, func(x: Dictionary) -> void: x.neon_on = on, Profile.edit_car))
				out[-1].verbs = ["Now", "Switch", "Switch"]
				out[-1].owned_word = ""
			var c := _colour("Tube colour", "Glows under the sills and in the rims that take it.", &"neon")
			var was := c.patch
			c.patch = func(x: Dictionary) -> void: was.call(x); x.neon_on = true
			out.append(c)
		&"glass":
			for t: Array in PriceList.TINT:
				out.append(ShopItem.make(t[1], "Darker glass, fewer witnesses.", t[2]).cosmetic(PriceList.tint_key(t[0]),
					func() -> bool: return is_equal_approx(float(active_build().tint), t[0]), func(x: Dictionary) -> void: x.tint = t[0], Profile.edit_car))
		&"tune":
			for u: StringName in Db.CAR_UPGRADES: out.append(_upgrade(u))
		&"gadget":
			for g: StringName in Db.GADGETS:
				var d: Dictionary = Db.GADGETS[g]
				var i := ShopItem.make(d.name, d.desc if d.desc != "" else "Leave the bracket empty.", d.price).part("gadgets", g,
					func() -> bool: return active_build().gadget == g, func(x: Dictionary) -> void: x.gadget = g, Profile.edit_car)
				if float(d.cooldown) > 0.0:
					i.blurb += " Press %s, then wait %d s before the next." % [Controls.key(&"car_gadget"), int(d.cooldown)]
				out.append(i)
	return out


func _colour(t: String, blurb: String, field: StringName) -> ShopItem:
	var i := ShopItem.make(t, blurb, PriceList.SPRAY[field])
	i.paint_field = field
	i.fit = Profile.edit_car
	return i


func _car_item(id: StringName) -> ShopItem:
	var d: Dictionary = Db.CARS[id]
	var i := ShopItem.make(d.name, d.desc, int(d.price))
	i.sub = d.cls
	i.show_stats = true
	i.verbs = ["Driving it", "Drive this one", "Buy it"]
	i.fitted = func() -> bool: return Profile.data.active_car == id
	i.owned = func() -> bool: return Profile.owns_car(id)
	i.pay = func() -> bool: return Profile.buy_car(id)
	i.fit = func(_p: Callable) -> void:
		Profile.set_active_car(id)
		for k in PriceList.car_keys(Profile.car_build()): PriceList.grant(k)
	i.swap = func() -> Dictionary: return Profile.data.cars[id] if Profile.owns_car(id) else Db.default_car_build(id)
	return i


## One row per upgrade; it always sells the next stage.
func _upgrade(u: StringName) -> ShopItem:
	var d: Dictionary = Db.CAR_UPGRADES[u]
	var at := int(active_build().upgrades.get(u, 0))
	var top: int = (d.price as Array).size()
	var next := mini(at + 1, top)
	var i := ShopItem.make(d.name, "%s %s" % [d.desc, "Nothing left to add." if at >= top else "Stage %d of %d." % [next, top]], 0 if at >= top else int(d.price[at]))
	i.show_stats = true
	i.shot = TUNE_SHOT[u]
	i.pips = Vector2i(at, top)
	i.verbs = ["Fully built", "", "Fit stage %d" % next]
	i.fitted = func() -> bool: return at >= top
	i.patch = func(x: Dictionary) -> void: x.upgrades[u] = next
	i.pay = func() -> bool: return int(active_build().upgrades.get(u, 0)) == at and Profile.spend(int(d.price[at]))
	i.fit = Profile.edit_car
	return i


func stats_for(now: Dictionary, then: Dictionary) -> Array:
	var a := Db.car_stats(now); var b := Db.car_stats(then)
	return [
		["Top speed", a.top, b.top, 105.0, "%d km/h" % roundi(b.top * 3.6)],
		["Launch", a.accel, b.accel, 25.0, "0-100 %.1f s" % (27.8 / b.accel)],
		["Grip", a.grip, b.grip, 1.65, "%.2f g" % b.grip],
		["Brakes", a.brake, b.brake, 46.0, "100-0 %d m" % roundi(386.0 / b.brake)],
		["Armour", a.armor, b.armor, 880.0, "%d" % roundi(b.armor)],
		["Nitrous", a.nitro * a.nitro_power, b.nitro * b.nitro_power, 16.5, "%.1f s, x%.2f" % [b.nitro, b.nitro_power]],
	] if not now.is_empty() else []
