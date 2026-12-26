class_name PriceList
## Everything cosmetic that Db does not price: names, prices and what counts as owning it. Kept cheap on purpose, so
## playing with the look of a car never competes with buying the next one.
##
## Owned cosmetics live in Profile.data.parts.cosmetic as keys. Kit parts belong to one car or ship, everything else fits
## anything: car:<id>:<slot>:<n>, ship:<id>:<slot>:<n>, rim:<n>, finish:<id>, decal:<id>, tint:<percent>.
## Colours are not owned. A respray is paid for each time.

const SPRAY := {&"paint": 150, &"paint2": 100, &"rim_color": 80, &"neon": 100}
const SHIP_SPRAY := {&"paint": 300, &"paint2": 200, &"glow": 150}

const KIT := {
	&"front": [["Factory bumper", 0], ["Deep mouth", 400], ["Splitter and blades", 900]],
	&"rear": [["Factory bumper", 0], ["Diffuser", 400], ["Big bores", 900]],
	&"skirt": [["Factory sills", 0], ["Flared sills", 300], ["Side blades", 700]],
	&"hood": [["Factory bonnet", 0], ["Louvres", 450], ["Scoop", 1000]],
	&"spoiler": [["No wing", 0], ["Roof lip", 300], ["Street wing", 650], ["Big wing", 1200]],
}
const SHIP_KIT := {
	&"nose": [["Factory nose", 0], ["Hooked nose", 1200]],
	&"wing": [["Factory wings", 0], ["Swept wings", 1500], ["Forked wings", 2600]],
	&"tail": [["Factory tail", 0], ["Tall tail", 1100]],
}
const RIMS := [["Fivestar", 0], ["Lacework", 350], ["Deepdish", 500], ["Turbine", 700], ["Splitspoke", 950], ["Halo", 1400]]
const FINISH := {&"gloss": 0, &"metallic": 300, &"matte": 500, &"pearl": 900, &"chrome": 2500}
const DECAL := {&"none": 0, &"stripes": 250, &"tribal": 400, &"circuit": 550, &"splatter": 450, &"scales": 600, &"flame": 750}
const TINT := [[0.0, "Clear", 60], [0.35, "Light smoke", 90], [0.6, "Smoke", 120], [0.85, "Limousine", 160], [1.0, "Blackout", 220]]

const SWATCHES: Array[Color] = [
	Color("f2f2f5"), Color("9aa0b0"), Color("2b2d38"), Color("0c0c12"), Color("ff3d9a"), Color("c4125a"),
	Color("7a1fd1"), Color("3b2a9e"), Color("1746d1"), Color("29e0ff"), Color("0f8f8a"), Color("6dffb0"),
	Color("b6ff3d"), Color("ffd23f"), Color("ff8a1f"), Color("e8341f"), Color("6b0f1a"), Color("7a5a3a"),
]


static func shelf() -> Array:
	if not Profile.data.parts.has("cosmetic"):
		Profile.data.parts["cosmetic"] = []
	return Profile.data.parts["cosmetic"]


static func owns(key: StringName) -> bool: return key in shelf()


## Parts a save already has fitted, or that cost nothing, are simply yours.
static func grant(key: StringName) -> void:
	if not owns(key): shelf().append(key)


static func buy(key: StringName, price: int) -> bool:
	shelf()
	return Profile.buy_part("cosmetic", key, price)


static func car_keys(b: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = [StringName("rim:%d" % int(b.rim)), StringName("finish:%s" % b.finish), StringName("decal:%s" % b.decal), tint_key(float(b.tint))]
	for slot: StringName in KIT: out.append(StringName("car:%s:%s:%d" % [b.id, slot, int(b.kit.get(slot, 0))]))
	return out


static func ship_keys(b: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = [StringName("finish:%s" % b.finish)]
	for slot: StringName in SHIP_KIT: out.append(StringName("ship:%s:%s:%d" % [b.id, slot, int(b.kit.get(slot, 0))]))
	return out


static func tint_key(t: float) -> StringName: return StringName("tint:%d" % roundi(t * 100.0))
