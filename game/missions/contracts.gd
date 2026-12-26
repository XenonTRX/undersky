class_name Contracts
## Endless work. make() is a pure function of island, seed and story progress, so a board is only a list of numbers
## and every peer reads the same offers off it. Uses the same steps as the story.

## What a job of each tier is worth before kind, distance and haggling. See tests/bots/mission_economy.gd.
const TIER_PAY := [2600, 4200, 6400, 9200, 13000]
const KIND_PAY := {&"vault": 1.0, &"truck": 1.05, &"cores": 1.1, &"courier": 0.8, &"raid": 1.1, &"hunt": 0.9, &"relic": 1.0}
const WEIGHTS := {
	&"halcyon": [&"vault", &"courier", &"truck", &"raid", &"hunt", &"cores", &"relic"],
	&"cinder": [&"truck", &"vault", &"courier", &"hunt", &"raid", &"relic"],
	&"vantage": [&"cores", &"vault", &"raid", &"courier", &"truck", &"relic"],
	&"mirrorlake": [&"courier", &"relic", &"vault", &"cores", &"hunt", &"raid"],
	&"palisade": [&"cores", &"truck", &"vault", &"raid", &"hunt", &"courier"],
	&"tumbledown": [&"hunt", &"relic", &"raid", &"courier", &"vault", &"truck"],
}
const GIVERS := {&"vault": [&"juno", &"sable"], &"truck": [&"bram", &"juno"], &"cores": [&"sable"], &"courier": [&"pip", &"juno", &"vesper"],
	&"raid": [&"juno", &"pip"], &"hunt": [&"bram", &"vesper"], &"relic": [&"isolde"]}

const TITLES := {
	&"vault": ["Rainy Day Fund", "The Polite Burglary", "Opening Hours", "Interest Payment", "Someone Else's Pension", "Box 44", "The Quiet Floor"],
	&"truck": ["Heavy Metal", "Payday Eve", "Wide Load", "Gross Weight", "The Long Vehicle", "Rear Doors", "Slow Lane"],
	&"cores": ["House Calls", "Read Receipts", "Four Doors Down", "The Paper Round", "Spare Keys", "Minutes of the Meeting", "Loose Wires"],
	&"courier": ["Handle With Care", "This Way Up", "Same Day", "Not a Bomb", "The Wedding Cake", "Grandmother's Clock", "Still Warm"],
	&"raid": ["Late Post", "Dead Weight", "Excess Baggage", "Customs", "Lost in Transit", "Air Freight", "Somebody's Sofas"],
	&"hunt": ["Pest Control", "Bad Neighbours", "Unpaid Tolls", "The Loud Ones", "Sky Rats", "Noise Complaint", "Right of Way"],
	&"relic": ["Second Verse", "Humming", "Field Recording", "Static", "The Other Rock", "Sample Jar", "Listening Post"],
}
## {to} the island it happens on, {from} where the job was posted, {who} a name.
const BRIEFS := {
	&"vault": ["A vault on {to} with a brand-new door and a very old wall.", "{who} keeps two sets of books and one safe. We want the safe.",
		"The guard on {to} naps from nine. He also naps from ten.", "Insured for twice what's in it. Nobody will be sad for long.",
		"{who} foreclosed on a bakery. The bakery would like a word."],
	&"truck": ["Bullion truck on {to}. The driver is paid by the hour, so he won't rush.", "{who}'s takings leave {to} by road. They needn't arrive.",
		"It's armoured on three sides. {who} ran out of money.", "One truck, no escort, terrible brakes. Someone on {to} is an optimist."],
	&"cores": ["{who} spread the ledger over several terminals on {to}. Spread out too.", "Copy what's on them. Any order. Someone will notice each time.",
		"The locks on {to} share a password. It's {who}'s birthday.", "Several small thefts that add up to one big one."],
	&"courier": ["A case from {from} to {to}. If it ticks, that's normal.", "{who} is getting married on {to}. The cake is on {from}.",
		"Don't shake it, don't open it, don't be late to {to}.", "Forty eggs, one clock, one stop at {to}. Drive like you know what eggs are."],
	&"raid": ["A freighter out of {to} is flying low and heavy. Help it lose weight.", "{who} ships furniture. Furniture doesn't need two escorts.",
		"The captain declared 'assorted'. I love assorted.", "One freighter in the {to} lane, insured by the people who sent it."],
	&"hunt": ["{who} is charging tolls on the {to} lane. It isn't {who}'s lane.", "A pirate wing sank a ferry's lunch trolley. It's the principle.",
		"{who} painted teeth on a ship. That's how you know.", "Somebody keeps shooting at the postmen off {to}. Shoot back."],
	&"relic": ["Something in {cloud} hums at breakfast. Bring me the tune.", "Bits of old rock are drifting in {cloud}. I want them in jars.",
		"My last recorder went into {cloud} and came out married to a noise.", "{cloud} changed key on Tuesday. Nobody else thinks that's news!"],
}
const PEOPLE := ["Alderman Pike", "Old Mother Teasel", "Mister Quince", "The Brothers Hobb", "Lady Umber", "Captain Sprat", "Auntie Rusk", "Director Vane", "Fenwick & Fenwick", "Big Marrowby"]
const RAIDERS := ["Gutter Annie", "Polite Dennis", "Tin Margot", "Nine-Toe Finch", "The Accountant", "Loud Barnaby"]

const OPENERS := {
	&"juno": [["It's a simple one. I say that every time, and I'm right about half.", "happy"], ["In, out, home for supper. Bring a bag."], ["I've met the owner. You'll be doing the building a favour."]],
	&"bram": [["Car's ready. I'd like it back the same shape."], ["Mind the clutch. And the police. Clutch first."], ["I've packed you a spare wheel and no advice."]],
	&"sable": [["I have the floor plans. I also have the lunch menu. Avoid the fish."], ["The cameras are mine until someone looks at one."], ["Probability of success is a number. I will not say it aloud.", "worried"]],
	&"pip": [["I found this one! Me! It's a good one, I checked it twice!", "happy"], ["If anyone asks, you've never met me. But wave, though!", "happy"]],
	&"vesper": [["It wants somebody quick. I was busy, so they asked for you."], ["Take the high road. Nobody polices a view."]],
	&"isolde": [["Bring a jar! Bring several! No, bigger!", "happy"], ["If it follows you home, please do not feed it."]],
}
const ALARMS := [["dispatch", "Alarm on {to}. Nearest units, that's you. Yes, you."], ["dispatch", "Silent alarm on {to}. Well. It was silent."], ["dispatch", "Units to {to}. Bring the big cars."],
	["thorne", "I know that drill. Good evening."], ["dispatch", "Somebody's rung the bell on {to}. Find out who."]]
const AWAY := [["pip", "Blue lights behind you! Lots! It's like a parade that hates you!", "worried"], ["bram", "Bent metal I can fix. Bars I can't. Move."], ["juno", "That's the shopping done. Now the walk home."],
	["sable", "Three cars at the next junction. I would turn before it."], ["thorne", "I can wait at your ship, you know. I have a flask."]]
const DONE := {
	&"juno": [["Clean enough. The money's yours, the story's mine.", "happy"], ["Nicely done. I've already forgotten it happened."]],
	&"bram": [["You brought it back. Mostly. I'll get the hammer.", "happy"], ["Good work. There's tea. It's an hour old."]],
	&"sable": [["Received. I have filed you under reliable."], ["Complete. I enjoyed that more than I will admit.", "happy"]],
	&"pip": [["We did it! I helped! I helped from here!", "happy"], ["Delivered! They cried! Good crying, I think!", "happy"]],
	&"vesper": [["On time. I had a stopwatch on you."], ["Tidy. You lifted early on the last bend, but tidy."]],
	&"isolde": [["It's humming in B flat! Nothing hums in B flat! Oh, well done!", "happy"], ["Marvellous. Terrible. Marvellous! Thank you!", "happy"]],
}
const FAILED := [["juno", "It happens. Usually to other people. Come home."], ["bram", "Car can be mended. Come in and sit down."], ["pip", "We'll get the next one! I've already forgotten this one! What one?"]]
const LIFTED := [["juno", "That's her forty metres higher. The baker on Cooper's Steps has a view again.", "happy"], ["isolde", "Low Candle is up again! The gulls have noticed!", "happy"],
	["pip", "I flew under it! There's washing out! Somebody's hung out WASHING!", "happy"], ["thorne", "Unregistered island, still rising. My scope is still broken."]]


static func id_of(island: StringName, s: int) -> StringName: return StringName("job_%s_%d" % [island, s])


static func kind_of(island: StringName, s: int) -> StringName:
	var w: Array = WEIGHTS[island]
	var a := absi(hash([island, s])) % (w.size() * (w.size() + 1) / 2) # earlier in the list = more often
	for i in w.size():
		a -= w.size() - i
		if a < 0: return w[i]
	return w[0]


static func make(from: StringName, s: int, rank: int) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = hash([from, s, "job"])
	var kind := kind_of(from, s)
	var to := _where(from, kind, rank, g)
	var cloud: StringName = _pick(g, Db.CLOUDS.keys().filter(func(c: StringName) -> bool: return int(Db.CLOUDS[c].tier) <= 1 + rank / 3))
	var police := int(Db.ISLANDS[to].police)
	var hard := police if kind in [&"vault", &"truck", &"cores"] else mini(police, 2) if kind != &"relic" else int(Db.CLOUDS[cloud].tier)
	var tier := clampi(roundi(0.7 + hard * 0.5 + rank * 0.3 + g.randf_range(-0.45, 0.45)), 1, 5)
	var there: Vector3 = Db.CLOUDS[cloud].pos if kind == &"relic" else Db.ISLANDS[to].pos
	var km := (Db.ISLANDS[from].pos as Vector3).distance_to(there) / 1000.0
	var pay := roundi(TIER_PAY[tier - 1] * KIND_PAY[kind] * (1.0 + 0.035 * km) * (1.0 + 0.03 * police) * g.randf_range(0.94, 1.08) / 50.0) * 50
	var who: String = _pick(g, RAIDERS if kind == &"hunt" else PEOPLE)
	var giver: StringName = _pick(g, GIVERS[kind])
	var names := {"{to}": Db.ISLANDS[to].name, "{from}": Db.ISLANDS[from].name, "{who}": who, "{cloud}": Db.CLOUDS[cloud].name}
	var d := {id = id_of(from, s), title = _pick(g, TITLES[kind]), giver = giver, kind = kind, island = to, payout = pay, tier = tier, story = false,
		brief = _fill(_pick(g, BRIEFS[kind]), names), failed = [_pick(g, FAILED)],
		distance_text = "Here" if km < 0.1 else "%.1f km, %s" % [km, Db.CLOUDS[cloud].name if kind == &"relic" else Db.ISLANDS[to].name]}
	var talk := {open = _said(giver, _pick(g, OPENERS[giver])), alarm = [_line(_pick(g, ALARMS), names)], away = [_line(_pick(g, AWAY), names)]}
	d.steps = _steps(kind, from, to, cloud, tier, pay, who, talk, g)
	d.ending = [_said(giver, _pick(g, DONE[giver]))]
	if rank >= Story.count(): d.ending.append(_pick(g, LIFTED))
	return d


## Close to home at first, anywhere later. Fortresses only once you've been introduced.
static func _where(from: StringName, kind: StringName, rank: int, g: RandomNumberGenerator) -> StringName:
	var all: Array = Db.ISLANDS.keys().filter(func(i: StringName) -> bool: return i == from or int(Db.ISLANDS[i].police) <= 2 + rank / 3)
	if kind in [&"courier", &"raid"]: all.erase(from) # these have to go somewhere
	elif kind != &"hunt" and g.randf() < 0.45: return from
	return _pick(g, all)


static func _steps(kind: StringName, from: StringName, to: StringName, cloud: StringName, tier: int, pay: int, who: String, talk: Dictionary, g: RandomNumberGenerator) -> Array:
	var out := []
	var place := g.randi() % 8
	var skill := 0.22 + 0.09 * tier
	var name: String = Db.ISLANDS[to].name
	match kind:
		&"vault":
			out = [{do = "land", island = to, say = [talk.open]},
				{do = "drill", at = {island = to, place = "vault", i = place}, time_to_open = 14.0 + 4.0 * tier, alarm = minf(1.0 + 0.55 * tier, 4.0), alarm_say = talk.alarm, text = "Plant the drill at the vault"}]
			var bags := []
			for k in clampi(1 + tier / 2 + g.randi() % 2, 2, 4):
				bags.append({island = to, place = "vault", i = place, offset = Vector3([-7, 7, 0, 0][k], 0, [-5, -5, -8, -3][k])})
			out.append({do = "hold", at = bags, hold = 0.7, radius = 11.0, prompt = "Grab a bag", kind = "steal", loot = pay, text = "Grab the bags  {n}/{total}"})
		&"truck":
			out = [{do = "land", island = to, say = [talk.open]},
				{do = "truck", island = to, from = place, to = place + 1, time = 420.0 - 20.0 * tier, late = "The truck made its delivery", name = who + "'s truck", text = "Ram the truck until it spills"},
				{do = "hold", at = [{last = true, offset = Vector3(4, 0, 3)}, {last = true, offset = Vector3(-4, 0, -5)}, {last = true, offset = Vector3(1, 0, 11)}], hold = 0.5, radius = 10.0, prompt = "Load the bars", kind = "steal",
					loot = pay, heat = minf(0.8 + 0.5 * tier, 3.5), text = "Pick the bullion up  {n}/{total}", say = talk.alarm}]
		&"cores":
			var spots := []
			for k in clampi(2 + (tier + 1) / 2, 3, 5): spots.append({island = to, place = "terminal", i = place + k})
			out = [{do = "land", island = to, say = [talk.open]},
				{do = "hold", at = spots, hold = 2.6, prompt = "Copy the ledger", kind = "hack", loot = pay, alarm_on = "done", alarm = 0.35 + 0.14 * tier, alarm_say = talk.alarm, text = "Visit the terminals, any order  {n}/{total}"}]
		&"courier":
			var egg := g.randf() < 0.5
			var secs := 150.0 + (Db.ISLANDS[from].pos as Vector3).distance_to(Db.ISLANDS[to].pos) / 45.0 - 6.0 * tier
			out = [{do = "land", island = from, text = "Land at %s to pick it up" % Db.ISLANDS[from].name},
				{do = "hold", at = [{island = from, place = "stash", i = place}], hold = 0.8, prompt = "Load the case", kind = "steal", loot = pay, text = "Collect the case", say = [talk.open]},
				{do = "extract", island = from, clock = secs + 120.0, late = "Too late to matter", fragile = egg, foes = []},
				{do = "land", island = to, text = "Land at %s, gently" % name if egg else "Land at %s, quickly" % name},
				{do = "hold", at = [{island = to, place = "stash", i = place + 3}], hold = 0.8, prompt = "Hand it over", kind = "deliver", bank = true, text = "Deliver it in one piece" if egg else "Deliver it before the clock runs out"}]
			if tier >= 3: out[3].foes = [{ship = &"dart", count = tier - 1, faction = &"pirate", tag = &"job_foes", at = {ahead = 1500.0}, skill = skill}]
			return out
		&"raid":
			out = [{do = "fly", at = {lane = [from, to], t = 0.4}, radius = 500.0, text = "Get to the %s lane" % name, say = [talk.open]},
				{do = "convoy", from = {lane = [from, to], t = 0.52}, to = {lane = [from, to], t = 0.86}, spec = {name = who + " Freight", escort = 1 + tier / 2, tag = &"job_convoy", speed = 0.45, skill = skill},
					alarm = 0.6 + 0.3 * tier, text = "Shoot the freighter's engines out", late = "It made port", spotted = [["dispatch", "Freighter in the lane is calling for help. Loudly."]]},
				{do = "crates", at = {last = true, offset = Vector3(0, -30, 90)}, n = 3 + tier / 2, label = "Cargo", loot = pay, text = "Tractor in the cargo  {n}/{total}"},
				{do = "escape", island = from, far = 1e9, text = "Lose the patrol, or outrun it to a pad"},
				{do = "land", island = from, text = "Bring it home: land at %s" % Db.ISLANDS[from].name}]
			return out
		&"hunt":
			var a := g.randf() * TAU
			var at := {off = to, offset = Vector3(cos(a) * 1900.0, 60.0 - Db.ISLANDS[to].pos.y * 0.5, sin(a) * 1900.0)}
			out = [{do = "fly", at = at, radius = 700.0, text = "Find %s off %s" % [who, name], say = [talk.open]},
				{do = "kill", waves = [[{ship = &"dart", count = 1 + (tier + 1) / 2, faction = &"pirate", tag = &"job_wing", at = at, skill = skill}],
					[{ship = &"dart" if tier < 4 else &"hulk", count = 1, faction = &"pirate", name = who, tag = &"job_boss", at = {ahead = 1200.0}, skill = skill + 0.15, hull = 2.0 if tier < 4 else 0.9}, {ship = &"dart", count = 1 + tier / 2, faction = &"pirate", tag = &"job_tail", at = {ahead = 1350.0}, skill = skill}]],
					overlap = 1, text = "Clear out %s's wing  {n}/{total}" % who}]
			return out
		&"relic":
			var edge: float = Db.CLOUDS[cloud].radius
			out = [{do = "fly", at = {cloud = cloud}, radius = edge * 1.25, text = "Fly to %s" % Db.CLOUDS[cloud].name, say = [talk.open]},
				{do = "hold", at = [{cloud = cloud, offset = Vector3(edge * 0.42, 20, 0)}, {cloud = cloud, offset = Vector3(-edge * 0.25, -30, edge * 0.36)}, {cloud = cloud, offset = Vector3(-edge * 0.2, 40, -edge * 0.38)}],
					ship = true, hold = 1.6, radius = 70.0, prompt = "Bottle a fragment", kind = "steal", loot = pay, text = "Collect fragments in the murk  {n}/{total}"},
				{do = "land", island = from, text = "Bring them back to %s" % Db.ISLANDS[from].name}]
			if tier >= 3: out[2].foes = [{ship = &"dart", count = tier - 1, faction = &"pirate", tag = &"job_foes", at = {cloud = cloud, offset = Vector3(0, 0, edge * 1.8)}, skill = skill}]
			return out
	out.append({do = "extract", island = to, say = talk.away})
	out.append({do = "escape"})
	return out


static func _pick(g: RandomNumberGenerator, from: Array) -> Variant: return from[g.randi() % from.size()]
static func _said(who: StringName, line: Array) -> Array: return [String(who)] + line
static func _line(l: Array, names: Dictionary) -> Array: return [l[0], _fill(l[1], names), l[2] if l.size() > 2 else "neutral"]


static func _fill(s: String, names: Dictionary) -> String:
	for k: String in names: s = s.replace(k, names[k])
	return s
