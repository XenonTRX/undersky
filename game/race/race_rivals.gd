class_name RaceRivals
## The people you race. Each has a car they would be recognised by, and a way of driving it.
## skill is judged at tier 1 and rises with the tier; the rest is temperament.

const CAST := {
	&"vesper": {name = "Vesper Lune", issue = &"mirrorlake", plate = "VESPER", car = &"ronin", tiers = [2, 3], skill = 0.78, aggression = 0.45, flair = 0.9,
		paint = "dfeaf5", paint2 = "7fd4ff", neon = "bfe6ff", finish = &"pearl", decal = &"scales", rim = 3, kit = [2, 1, 2, 1, 2]},
	&"brindle": {name = "Nico Brindle", issue = &"halcyon", plate = "OOPS 4", car = &"stray", tiers = [1, 2], skill = 0.5, aggression = 0.95, flair = 0.6,
		paint = "ff8a1f", paint2 = "1b1220", neon = "ff5a1f", finish = &"gloss", decal = &"splatter", rim = 1, kit = [1, 2, 1, 2, 3]},
	&"odile": {name = "Big Odile", issue = &"cinder", plate = "BIG O", car = &"magnate", tiers = [1, 2, 3], skill = 0.5, aggression = 0.85, flair = 0.2,
		paint = "3a1d5c", paint2 = "ffc14d", neon = "ffc14d", finish = &"metallic", decal = &"stripes", rim = 4, kit = [2, 0, 1, 2, 1]},
	&"fennick": {name = "Tam Fennick", issue = &"halcyon", plate = "1ST CAR", car = &"stray", tiers = [1], skill = 0.42, aggression = 0.3, flair = 0.3,
		paint = "f2d6a0", paint2 = "c4502e", neon = "ffd23f", finish = &"matte", decal = &"none", rim = 0, kit = [0, 1, 0, 0, 1]},
	&"harrow": {name = "Moss Harrow", issue = &"mirrorlake", plate = "MOSSY", car = &"stray", tiers = [1, 2], skill = 0.6, aggression = 0.15, flair = 0.1,
		paint = "2f6b45", paint2 = "d8e6b0", neon = "7dffb0", finish = &"gloss", decal = &"stripes", rim = 5, kit = [0, 0, 1, 1, 0]},
	&"shrike": {name = "Juniper Shrike", issue = &"tumbledown", plate = "SHRIKE", car = &"ronin", tiers = [1, 2, 3], skill = 0.6, aggression = 0.9, flair = 0.7,
		paint = "15161c", paint2 = "ff2b4a", neon = "ff2b4a", finish = &"matte", decal = &"tribal", rim = 2, kit = [1, 2, 0, 2, 3]},
	&"calder": {name = "Ines Calder", issue = &"halcyon", plate = "SIDEWAYS", car = &"ronin", tiers = [2, 3], skill = 0.7, aggression = 0.35, flair = 0.85,
		paint = "0f8f8a", paint2 = "f4f1de", neon = "29e0ff", finish = &"pearl", decal = &"flame", rim = 1, kit = [0, 1, 2, 0, 2]},
	&"pellam": {name = "Duke Pellam", issue = &"vantage", plate = "DUKE 1", car = &"seraph", tiers = [3], skill = 0.55, aggression = 0.6, flair = 0.1,
		paint = "f4f4f7", paint2 = "c9a24b", neon = "f4f7ff", finish = &"chrome", decal = &"none", rim = 5, kit = [1, 1, 1, 1, 1]},
	&"voss": {name = "Halloran Voss", issue = &"vantage", plate = "AUDITED", car = &"magnate", tiers = [2, 3], skill = 0.72, aggression = 0.4, flair = 0.3,
		paint = "23364f", paint2 = "9fb4cc", neon = "4d8dff", finish = &"metallic", decal = &"circuit", rim = 3, kit = [1, 1, 2, 0, 2]},
	&"teague": {name = "Saffron Teague", issue = &"cinder", plate = "SAFFRON", car = &"stray", tiers = [1, 2], skill = 0.55, aggression = 0.6, flair = 0.75,
		paint = "ffcf3a", paint2 = "e0245e", neon = "ff3d9a", finish = &"gloss", decal = &"flame", rim = 2, kit = [2, 0, 2, 1, 2]},
	&"ratchet": {name = "Ratchet Lowe", issue = &"tumbledown", plate = "BENT 8", car = &"magnate", tiers = [1, 2], skill = 0.45, aggression = 0.75, flair = 0.45,
		paint = "7a5b3a", paint2 = "b6ff3d", neon = "b6ff3d", finish = &"matte", decal = &"splatter", rim = 4, kit = [0, 2, 0, 2, 0]},
	&"sorrel": {name = "Kit Sorrel", issue = &"vantage", plate = "TOO FAST", car = &"seraph", tiers = [3], skill = 0.74, aggression = 0.7, flair = 0.4,
		paint = "b0122e", paint2 = "ffe9d6", neon = "ff7a1f", finish = &"pearl", decal = &"stripes", rim = 0, kit = [2, 2, 2, 2, 3]},
}
## Added to skill, share of their speed they use, and the upgrade stage everybody turns up with.
const TIER_SKILL := {1: -0.1, 2: 0.05, 3: 0.14}
const TIER_PACE := {1: 0.925, 2: 0.98, 3: 1.0}
const TIER_STAGE := {1: 0, 2: 1, 3: 2}


## `count` opponents for a race: its headliner first if it has one, then a deterministic draw from the tier.
static func field(spec: Dictionary, count: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(String(spec.id))
	var tier := int(spec.tier)
	var pool: Array = CAST.keys().filter(func(k: StringName) -> bool: return tier in CAST[k].tiers and k != spec.get("rival", &""))
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i); var t: StringName = pool[i]; pool[i] = pool[j]; pool[j] = t
	if spec.has("rival"): pool.push_front(spec.rival)
	return pool.slice(0, count).map(func(k: StringName) -> Dictionary: return entry(k, tier))


## {id, name, build, color, skill, aggression, flair} for one rival at one tier.
static func entry(id: StringName, tier: int) -> Dictionary:
	var r: Dictionary = CAST[id]
	var stage := int(TIER_STAGE[tier]) if r.car != &"seraph" else 0   # as it comes, that one is already a class above
	var b: Dictionary = Db.default_car_build(r.car)
	b.paint = Color(r.paint); b.paint2 = Color(r.paint2); b.neon = Color(r.neon)
	b.finish = r.finish; b.decal = r.decal; b.rim = r.rim; b.rim_color = Color(r.paint2).lerp(Color.WHITE, 0.4)
	b.tint = 0.85
	b.issue = r.issue; b.plate = r.plate
	for i in 5: b.kit[Db.KIT_SLOTS.keys()[i]] = r.kit[i]
	b.upgrades = {engine = stage, nitro = stage, tires = stage, weight = maxi(stage - 1, 0), armor = 1}
	return {id = id, name = r.name, build = b, color = Color(r.paint2) if Color(r.paint).get_luminance() < 0.12 else Color(r.paint),
		skill = clampf(float(r.skill) + float(TIER_SKILL[tier]), 0.0, 1.0), aggression = r.aggression, flair = r.flair}
