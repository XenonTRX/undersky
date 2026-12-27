class_name Story
## The ten jobs. Data only; the step kinds are documented at the top of mission_run.gd.
## Radio lines are [who, text, mood], under 90 characters, and never explain themselves.

const IDS: Array[StringName] = [&"first_drop", &"smash_and_grab", &"hot_metal", &"cold_corners", &"air_mail",
	&"weeping_choir", &"soft_landing", &"glass_ceiling", &"dress_rehearsal", &"keystone"]


static func count() -> int: return IDS.size()
static func index_of(id: StringName) -> int: return IDS.find(id)


static func job(i: int) -> Dictionary:
	var d: Dictionary = [_first_drop, _smash_and_grab, _hot_metal, _cold_corners, _air_mail, _weeping_choir, _soft_landing,
		_glass_ceiling, _dress_rehearsal, _keystone][i].call()
	d.id = IDS[i]
	d.story = true
	if not d.has("distance_text"): d.distance_text = Db.ISLANDS[d.island].name if d.has("island") else ""
	return d


# ------------------------------------------------------------------ 1. fly, land, drive, load up
static func _first_drop() -> Dictionary:
	return {title = "First Drop", giver = &"juno", kind = &"courier", island = &"halcyon", payout = 3000, tier = 1, cargo = &"bag",
		brief = "A bag of mine is in the wrong part of Halcyon. Bring it to the right part.",
		steps = [
			{do = "launch", text = "Take off  {key:ship_throttle_up}", say = [
				["juno", "So you're the one with the Kestrel. I pictured someone taller.", "happy"],
				["juno", "Take her up. The rock does the floating, you only have to do the leaving."]],
				beats = [[22.0, [["juno", "Any time you like. I bill by the hour, but not to you.", "happy"]]]]},
			{do = "fly", at = {island = &"halcyon", pad = 0, offset = Vector3(60, 70, -900)}, radius = 170.0, wing = true,
				text = "Meet Pip off the coast  (mouse steers, {key:ship_throttle_up} throttle)",
				say = [["pip", "Hi! Hi. Orange ship, that's me. Point your mouse at me and come over!", "happy"]],
				close = [420.0, [["pip", "At me, not through me. We did that one on my first day.", "worried"]]],
				done = [["pip", "Look at you! I clipped the harbour wall on mine. Twice. It was windy."]]},
			{do = "crates", at = {island = &"halcyon", pad = 0, offset = Vector3(300, 60, -3900)}, n = 1, label = "Juno's crate",
				text = "Cruise out to the crate  {key:ship_cruise}",
				say = [["juno", "I left a crate past the lane markers. Get close and your tractor grabs it."],
					["pip", "That's three kilometres. Hit cruise or I'll have to sing to pass the time.", "happy"]],
				done = [["juno", "One key, one pair of driving gloves. The gloves are for you."]]},
			{do = "land", island = &"halcyon", text = "Land at Halcyon: slow down by a lit pad, then {key:interact}", wing = false,
				say = [["bram", "Bram. I look after the car in your hold. Set us down like there's soup in it."],
					["pip", "He means it about the soup. See you up here!", "happy"]],
				done = [["bram", "Hm. I've been landed worse. Not often, and I hit the pilot."]]},
			{do = "hold", at = [{island = &"halcyon", place = "stash", i = 1}], hold = 0.8, prompt = "Take the bag", kind = "steal", loot = 3000, cp = true,
				text = "Roll out with {key:interact} and fetch the bag",
				say = [["juno", "Follow the light. Blue door, no sign, bag behind it. The key is for manners."]],
				beats = [[16.0, [["bram", "Handbrake's the long lever. Pull it in the corners, not in the car park."]]]],
				done = [["juno", "Good. Don't open it. You're thinking about opening it."]]},
			{do = "drive", at = {island = &"halcyon", place = "garage", i = 0}, radius = 24.0, text = "Swing by Bram's garage",
				say = [["bram", "Come past the garage on your way. I want to hear that engine up close."]],
				done = [["bram", "Second gear's crying. Bring money next time and I'll see to it."],
					["bram", "Off you go. Ramp's down. Drive up it slowly, I can see you from here."]]},
			{do = "extract", island = &"halcyon"},
		],
		ending = [["juno", "One bag, one ship, nobody chasing you. Two of those won't last.", "happy"],
			["juno", "Your cut's through. Bram has a list of things to spend it on. He laminated it."],
			["pip", "You're in! She only says the thing about the list to people who are in!", "happy"]]}


# ------------------------------------------------------------------ 2. alarms, heat, losing it
static func _smash_and_grab() -> Dictionary:
	return {title = "Smash and Grab", giver = &"juno", kind = &"vault", island = &"halcyon", payout = 4500, tier = 1, cargo = &"bag", gift = ["gadgets", &"oil"],
		brief = "Halcyon Pawn & Loan. Eleven years of other people's wedding rings.",
		steps = [
			{do = "land", island = &"halcyon", say = [
				["juno", "Halcyon Pawn and Loan. Eleven years of other people's wedding rings."],
				["juno", "The owner lends at forty percent and waters the plants with a stopwatch."]]},
			{do = "drill", at = {island = &"halcyon", place = "vault", i = 0}, time_to_open = 24.0, alarm = 2.0, cp = true, text = "Plant Bram's drill at the pawn vault",
				say = [["bram", "Drill's in the boot. Point the sharp end at the door."]],
				retry = [["bram", "I've a second drill. There isn't a third."]],
				alarm_say = [["dispatch", "All units, alarm at Halcyon Pawn and Loan. This is not a drill.", "angry"],
					["bram", "It is, though. It's mine, and I want it back."]],
				half = [["sable", "Sable Quill. I am inside their alarm. It is very loud in here."],
					["sable", "Stay near the drill. It gets shy."]]},
			{do = "hold", at = [{island = &"halcyon", place = "vault", i = 0, offset = Vector3(-7, 0, -5)}, {island = &"halcyon", place = "vault", i = 0, offset = Vector3(0, 0, -8)},
				{island = &"halcyon", place = "vault", i = 0, offset = Vector3(7, 0, -5)}], hold = 0.7, prompt = "Grab a bag", kind = "steal", loot = 4500, radius = 11.0,
				text = "Grab the bags  {n}/{total}", say = [["sable", "Open. Three bags. You have time for three bags. Probably."]],
				on = {2: [["pip", "There's a lot of blue coming down the hill. It's sort of pretty.", "worried"]]}},
			{do = "extract", island = &"halcyon", say = [
				["thorne", "This is Commander Thorne. Pull over now and this stays a small story."],
				["juno", "Ansel. You sound tired.", "happy"],
				["thorne", "Juno. Of course it is. Dispatch, send everyone.", "angry"]],
				beats = [[24.0, [["pip", "They go where they last SAW you. So be seen somewhere, then don't be there!"]]],
					[55.0, [["bram", "Alleys. A cruiser is wide and you are not."]]]]},
			{do = "escape", text = "Shake off whoever followed you up", say = [["juno", "Halfway home. The half with fewer walls."]]},
		],
		ending = [["thorne", "You took three bags and left the door open. I closed it for you."],
			["juno", "He'll be like that forever now. I'd be flattered.", "happy"],
			["bram", "I put a slick dropper on the shelf for you. Don't sniff it."]]}


# ------------------------------------------------------------------ 3. ramming
static func _hot_metal() -> Dictionary:
	return {title = "Hot Metal", giver = &"bram", kind = &"truck", island = &"cinder", payout = 6500, tier = 2, cargo = &"bars",
		brief = "Cinder Row moves its bullion by truck. I know where the truck is weak.",
		steps = [
			{do = "land", island = &"cinder", say = [
				["bram", "Cinder Row. I did nine years in those foundries. They kept two of my fingers."],
				["bram", "They pay the owners in bullion, once a month, by truck. I welded that truck."]],
				beats = [[25.0, [["bram", "Rear left hinge. I was young, I was underpaid, and it shows."]]]]},
			{do = "truck", island = &"cinder", from = 0, to = 1, time = 420.0, late = "The truck reached the smelter", cp = true, name = "Foundry Bullion",
				text = "Ram the bullion truck until it spills", say = [["bram", "There. The big slow one. Hit it till it's sorry."]],
				retry = [["bram", "Next month's truck. Same hinge. They never check."]],
				beats = [[12.0, [["pip", "Is it meant to be THAT big?", "worried"], ["bram", "Get a run-up."]]]],
				done = [["bram", "There goes my hinge. Proudest day of my life.", "happy"]]},
			{do = "hold", at = [{last = true, offset = Vector3(4, 0, 3)}, {last = true, offset = Vector3(-4, 0, -4)}, {last = true, offset = Vector3(1, 0, -10)}, {last = true, offset = Vector3(-2, 0, 10)}],
				hold = 0.5, prompt = "Load the bars", kind = "steal", loot = 6500, radius = 10.0, heat = 2.0, text = "Pick the bullion off the road  {n}/{total}",
				on = {1: [["dispatch", "Bullion on Smelter Road. Repeat, it is ON the road."]], 3: [["juno", "Leave the dented one. No, take the dented one. Hurry."]]}},
			{do = "extract", island = &"cinder", say = [
				["thorne", "That truck weighs five tonnes. What did you hit it with?"],
				["bram", "Enthusiasm."]],
				beats = [[25.0, [["bram", "You're carrying weight now. Brake sooner than you'd like."]]]]},
			{do = "escape"},
		],
		ending = [["bram", "Nine years in there and I never once saw where the metal went.", "worried"],
			["bram", "Now I have. It went with us.", "happy"],
			["juno", "He's polishing one. He says it's for ballast."]]}


# ------------------------------------------------------------------ 4. a race, and no crime at all
static func _cold_corners() -> Dictionary:
	return {title = "Cold Corners", giver = &"vesper", kind = &"race", island = &"mirrorlake", payout = 5000, tier = 2,
		brief = "I sell my route maps to anyone who can beat me down the mountain. Nobody has them.",
		steps = [
			{do = "land", island = &"mirrorlake", say = [
				["juno", "Vesper Lune drew the only honest maps of the sky lanes. Patrol hours and all."],
				["juno", "I offered her money. She looked at it as if it were soup."]]},
			{do = "drive", at = {island = &"mirrorlake", race = &"vesper"}, radius = 26.0, text = "Meet Vesper at the start line",
				say = [["vesper", "You're Juno's driver. Come up to the line. Bring the car you're proud of."],
					["bram", "She's got four times your engine. She hasn't got my tyres. Lean on those."]]},
			{do = "race", island = &"mirrorlake", i = 0, pace = 26.0, course = [0.4, 0.8, 1.2], cp = true, rival = &"vesper",
				text = "Beat Vesper down the mountain", late = "Vesper got there first",
				say = [["vesper", "No police, no witnesses, no excuses. Go when it goes."]],
				retry = [["vesper", "You brake like someone's watching. Again, if you like."]],
				beats = [[25.0, [["vesper", "You're still there. Good. I get bored on the straights."]]],
					[50.0, [["pip", "I can see you both from up here! You look like two angry beads!", "happy"]]]]},
		],
		ending = [["vesper", "Hm. I left you the inside at the last bend. I won't again.", "happy"],
			["vesper", "The maps are in your glovebox. They were there before we started."],
			["juno", "She liked you. That was her being warm."]]}


# ------------------------------------------------------------------ 5. piracy, with stamps
static func _air_mail() -> Dictionary:
	return {title = "Air Mail", giver = &"juno", kind = &"raid", island = &"vantage", payout = 7500, tier = 2, cargo = &"mail", gift = ["missiles", &"disruptor"], distance_text = "Halcyon-Vantage lane",
		brief = "The Vantage mail freighter, nearly alone in the lane. We want one letter out of it.",
		steps = [
			{do = "launch", say = [
				["juno", "Vesper's maps say when the Vantage mail freighter flies alone. Nearly alone."],
				["pip", "How alone is nearly?", "worried"],
				["juno", "Two Lancers."]]},
			{do = "fly", at = {lane = [&"halcyon", &"vantage"], t = 0.34, offset = Vector3(-250, 40, 0)}, radius = 420.0, wing = true, cp = true,
				text = "Wait for the freighter in the Vantage lane",
				say = [["pip", "I'm coming too! I brought sandwiches. I've eaten the sandwiches.", "happy"]],
				retry = [["juno", "There's a second post. There's always a second post."]]},
			{do = "convoy", lane = [&"halcyon", &"vantage"], start = 0.42, stop = 0.82, spec = {name = "Royal Vantage Mail", escorts = 2, crates = 5, tag = &"mail", speed = 0.45, skill = 0.3},
				alarm = 1.0, text = "Shoot the freighter's engines out", late = "The mail got through",
				spotted = [["dispatch", "Lane patrol, the mail is under attack. The mail.", "angry"], ["pip", "I'll take the one on the left! No, the other left!"]],
				say = [["juno", "Big, slow, painted like a birthday cake. Stop it. Don't sink it."]],
				done = [["sable", "Its engines are asleep. Please do not wake them."]]},
			{do = "crates", at = {last = true, offset = Vector3(0, -30, 90)}, n = 5, need = 4, label = "Mail sack", loot = 7500, text = "Tractor in the mail  {n}/{total}",
				say = [["juno", "Four sacks. Ours is the one with the blue seal, so get all of them."]],
				on = {2: [["pip", "This one's all birthday cards. I feel a bit sick about it.", "worried"]]}},
			{do = "escape", island = &"halcyon", far = 1e9, text = "Lose the patrol, or outrun it to a pad"},
			{do = "land", island = &"halcyon", text = "Bring the mail in: land at Halcyon", wing = false},
		],
		ending = [["juno", "Three hundred letters and one Palisade duty roster. I'm keeping the roster."],
			["juno", "The rest go in a postbox. We're thieves, not animals.", "happy"],
			["pip", "Already posted! I put the stamps back on and everything!", "happy"],
			["bram", "Disruptor's off their Lancer. Knocks a ship out of cruise. Try it on someone rude."]]}


# ------------------------------------------------------------------ 6. into a cloud
static func _weeping_choir() -> Dictionary:
	return {title = "The Weeping Choir", giver = &"isolde", kind = &"relic", island = &"mirrorlake", payout = 8000, tier = 3, distance_text = "Danger cloud, off Halcyon",
		brief = "A rock in that cloud is singing. I'd like to know who to.",
		steps = [
			{do = "launch", say = [
				["isolde", "Dr. Isolde Wren! Lift rock! You have a ship and I have a theory!", "happy"],
				["juno", "She's the best there is. She's also like this all day."]]},
			{do = "fly", at = {cloud = &"weeping_choir", offset = Vector3(700, 60, 820)}, radius = 300.0, cp = true, text = "Fly to the edge of the Weeping Choir",
				say = [["isolde", "It's the violet one. If your teeth itch, you're going the right way."]],
				retry = [["isolde", "You're alive! Wonderful! Would you mind doing it again?", "worried"]]},
			{do = "relic", cloud = &"weeping_choir", loot = 8000, text = "Find the heart of the Choir and take the relic",
				say = [["isolde", "Lightning goes for whatever sits still. Do be somewhere else, constantly."],
					["pip", "The Constabulary won't go in there. I want that on the record.", "worried"]],
				beats = [[28.0, [["isolde", "Listen for it. No, not with the radio. The hull."]]]],
				done = [["isolde", "Oh. It isn't singing. It's ANSWERING."], ["sable", "Something is holding the same note. The bearing is the Palisade."]]},
			{do = "kill", waves = [[{ship = &"dart", count = 3, faction = &"pirate", tag = &"rook_ambush", at = {cloud = &"weeping_choir", offset = Vector3(900, 40, 1350)}, skill = 0.35}]],
				text = "Rook's people are waiting outside  {n}/{total}",
				say = [["rook", "Lovely work in there. Rook Calloway. That's my rock you're carrying.", "happy"],
					["isolde", "It most certainly is NOT.", "angry"]],
				done = [["rook", "Three ships. I'll put it on your bill."]]},
			{do = "land", island = &"mirrorlake", text = "Bring the relic to Isolde at Mirrorlake"},
		],
		ending = [["isolde", "Every island hangs off one rock. One! They call it the Keystone."],
			["isolde", "Move it, and you decide what floats. This little one's been calling to it."],
			["juno", "And the Constabulary keeps it in a vault. Well. Now I have a hobby.", "happy"],
			["isolde", "Keep the relic! Fire it at something and tell me what it sings!", "happy"]]}


# ------------------------------------------------------------------ 7. betrayal, on schedule
static func _soft_landing() -> Dictionary:
	return {title = "Soft Landing", giver = &"juno", kind = &"courier", island = &"tumbledown", payout = 9000, tier = 3, cargo = &"case",
		brief = "Rook Calloway has the Palisade's gate codes. Pay the crocodile and leave politely.",
		steps = [
			{do = "land", island = &"tumbledown", say = [
				["juno", "Rook has the Palisade gate codes. He'll sell them. He'd sell the gate."],
				["juno", "There's a purse in your boot. Pay him, copy the codes, leave. Smile throughout."]]},
			{do = "hold", at = [{island = &"tumbledown", place = "stash", i = 2}], hold = 1.0, prompt = "Leave the purse", kind = "deliver", cp = true,
				text = "Leave the payment at Rook's drop", say = [["rook", "Mind the bridges. Some of them are only opinions.", "happy"]],
				retry = [["juno", "Same crocodile, second purse. This one's coming out of his hide.", "angry"]],
				done = [["rook", "I won't count it in front of you. I'll count it the moment you've gone.", "happy"]]},
			{do = "hold", at = [{island = &"tumbledown", place = "terminal", i = 1}], hold = 5.0, prompt = "Copy the gate codes", kind = "hack", loot = 9000,
				text = "Copy the codes from Rook's terminal", say = [["rook", "The terminal's across the way. Take your time. Honestly. All you like."]],
				close = [90.0, [["sable", "He said to take our time. I have run that sentence. I do not like it."]]],
				done = [["sable", "The codes are genuine. So are the four cruisers on the bridge.", "worried"]]},
			{do = "extract", island = &"tumbledown", clock = 210.0, late = "Rook's people stripped the ship", heat = 3.0,
				say = [["rook", "They paid too. Same price! I'm a very even-handed man.", "happy"],
					["juno", "ROOK.", "angry"],
					["bram", "Somebody's on my ramp with a spanner. Get back here before I meet him."]],
				beats = [[30.0, [["thorne", "No law on Tumbledown, he told me. I brought some."]]]]},
			{do = "kill", clock = 0.0, heat = 0.0, waves = [[{ship = &"dart", count = 3, faction = &"pirate", tag = &"rook_1", at = {ahead = 1100.0}, skill = 0.4}],
				[{ship = &"hulk", count = 1, faction = &"pirate", name = "Even-Handed", tag = &"rook_2", at = {ahead = 1400.0}, skill = 0.45, hull = 0.8}]],
				text = "Fight past the Undertow  {n}/{total}", say = [["rook", "And now I'd like the codes back. To sell to the next person."]],
				done = [["rook", "That was my good gunboat. No hard feelings. Some hard feelings."]]},
			{do = "escape"},
		],
		ending = [["rook", "Bidding's open on where you live, by the way. It's going very well.", "happy"],
			["juno", "He sold us, he sold them, and the codes still work. I almost admire it."],
			["juno", "There used to be seven islands, you know. Ask me about it some other night."]]}


# ------------------------------------------------------------------ 8. four at once, any order
static func _glass_ceiling() -> Dictionary:
	return {title = "Glass Ceiling", giver = &"sable", kind = &"cores", island = &"vantage", payout = 11000, tier = 4, cargo = &"cores",
		brief = "The Keystone vault takes four signatures. All four work in Vantage. Four towers.",
		steps = [
			{do = "land", island = &"vantage", say = [
				["sable", "The Keystone vault needs four signatures. Their owners each have a tower."],
				["sable", "Any order. If there are several of you, be in several places."],
				["pip", "What do we do about the carpets? Up there they've got CARPETS.", "worried"]]},
			{do = "hold", at = [{island = &"vantage", place = "terminal", i = 0}, {island = &"vantage", place = "terminal", i = 1}, {island = &"vantage", place = "terminal", i = 2}, {island = &"vantage", place = "terminal", i = 3}],
				hold = 3.5, prompt = "Lift the signature", kind = "hack", loot = 11000, alarm_on = "done", alarm = 0.6, cp = true, time = 330.0, late = "Vantage changed the locks",
				text = "Lift the four signatures  {n}/{total}",
				say = [["sable", "They rotate the keys in five and a half minutes. I would not dawdle."]],
				retry = [["sable", "New keys, same towers. I have adjusted my opinion of the first attempt."]],
				on = {1: [["sable", "The treasurer. Her password was the word treasurer."], ["dispatch", "Vantage Private Security, we have a complaint from the ninetieth floor."]],
					2: [["dispatch", "Two complaints. They would like somebody sacked by lunch.", "angry"], ["thorne", "Vantage pays for its own police. Let it. I'm having mine."]],
					3: [["sable", "The chairman dots his i with a small crown. Of course he does."], ["pip", "Everyone in a nice suit is running! It's like a wedding!", "happy"]]},
				done = [["sable", "Four of four. I am now legally most of the board."]]},
			{do = "extract", island = &"vantage", say = [
				["juno", "Beautiful. Now leave before they invoice us."],
				["dispatch", "Vantage units, all of them, every one. Block the pads.", "angry"]],
				beats = [[28.0, [["bram", "Private police. Big cars, bad drivers. Make them turn."]]], [60.0, [["thorne", "Finished lunch. Juno, what do you want with four signatures?"]]]]},
			{do = "escape"},
		],
		ending = [["thorne", "Four signatures. There's only one door in the world that takes four.", "worried"],
			["juno", "Then you'd better go and stand in front of it, Ansel."],
			["sable", "I have forwarded the chairman his own parking fines. All of them.", "happy"]]}


# ------------------------------------------------------------------ 9. altitude, and a wall of Lancers
static func _dress_rehearsal() -> Dictionary:
	return {title = "Dress Rehearsal", giver = &"juno", kind = &"hunt", island = &"palisade", payout = 13000, tier = 4, distance_text = "Palisade approaches",
		brief = "There's a ring of Lancers round the Palisade. I want to watch it break once, first.",
		steps = [
			{do = "launch", say = [
				["juno", "There's a screen of Lancers round the Palisade. Tonight we only break it."],
				["pip", "I drew a plan! We're the ones with the smiley faces.", "happy"]]},
			{do = "fly", at = {off = &"palisade", offset = Vector3(-2700, 0, -1500)}, radius = 420.0, wing = true, cp = true, text = "Form up west of the Palisade",
				say = [["bram", "Lancers like to sit high and let you arrive tired. Don't climb to them."]],
				retry = [["juno", "That's what rehearsals are for. From the top."]]},
			{do = "kill", heat = 2.0, waves = [[{ship = &"lancer", count = 3, faction = &"law", tag = &"screen_a", at = {off = &"palisade", offset = Vector3(-1900, 0, -900)}, skill = 0.4}]],
				text = "Break the first picket  {n}/{total}", say = [["dispatch", "Picket one, contact west. Two ships. One of them is orange."]],
				done = [["pip", "I got one! Or you did! We got one!", "happy"]]},
			{do = "kill", cp = true, waves = [[{ship = &"lancer", count = 3, faction = &"law", tag = &"screen_b", at = {off = &"palisade", offset = Vector3(-1500, 420, -1700)}, skill = 0.45, alt = 480.0}]],
				text = "Second picket, up high: bait them down  {n}/{total}",
				say = [["bram", "Those are up where your shard sulks. Shoot, dive, make them come to you."]],
				retry = [["bram", "You went up there and ran out of puff. Let THEM do the travelling."]],
				done = [["thorne", "You're testing the fence. I'd do the same. Go home."]]},
			{do = "kill", cp = true, waves = [[{ship = &"lancer", count = 2, faction = &"law", tag = &"screen_c", at = {off = &"palisade", offset = Vector3(-1600, 0, 600)}, skill = 0.5}],
				[{ship = &"lancer", count = 2, solo = 1, faction = &"law", tag = &"screen_d", at = {ahead = 1300.0}, skill = 0.5}, {ship = &"lancer", count = 1, faction = &"law", name = "Capt. Ferrow", tag = &"screen_ace", at = {ahead = 1500.0}, skill = 0.75, hull = 2.2}]],
				overlap = 1, text = "Break the last picket  {n}/{total}",
				say = [["dispatch", "All pickets close on the west gap. Captain Ferrow has the lead."], ["vesper", "I've raced Ferrow. She never looks down."]],
				done = [["sable", "The gap stays open for eleven minutes. I have written that down."]]},
			{do = "escape", far = 3600.0, text = "Break off: run for clear sky", say = [["juno", "That's all I needed. Break off, don't be proud."]]},
		],
		ending = [["pip", "Did we win? It felt like winning, but my left wing's on fire.", "worried"],
			["bram", "I'll have it fixed by morning. Sleep, all of you."],
			["juno", "The seventh island was called Low Candle. I was nine when they let it sink."],
			["juno", "Tomorrow, then."]]}


# ------------------------------------------------------------------ 10. everything
static func _keystone() -> Dictionary:
	return {title = "Keystone", giver = &"juno", kind = &"vault", island = &"palisade", payout = 40000, tier = 5, cargo = &"keystone",
		brief = "The Palisade. The vault under it. The rock that decides who floats.",
		steps = [
			{do = "launch", say = [
				["juno", "Everyone on? Say something, so I know the radios work."],
				["bram", "Something."], ["pip", "SOMETHING!", "happy"], ["sable", "Confirmed."],
				["isolde", "It's so LOUD tonight. Can none of you hear it?", "happy"],
				["vesper", "I'm already here. You're late."]]},
			{do = "fly", at = {off = &"palisade", offset = Vector3(-2600, 0, -1300)}, radius = 420.0, wing = true, cp = true, text = "Fly for the west gap",
				say = [["juno", "West gap, in low, straight to a pad. Pip has your wing."]],
				retry = [["juno", "Again. I've waited thirty years, I can wait ten minutes."]]},
			{do = "kill", heat = 1.0, waves = [[{ship = &"lancer", count = 3, faction = &"law", tag = &"key_a", at = {off = &"palisade", offset = Vector3(-1700, 0, -800)}, skill = 0.45}],
				[{ship = &"lancer", count = 2, solo = 1, faction = &"law", tag = &"key_b", at = {ahead = 1200.0}, skill = 0.5}]], overlap = 1,
				text = "Open the gap  {n}/{total}", say = [["dispatch", "Contact west. It's them. It's the orange one again.", "worried"]],
				done = [["pip", "Gap's open! Go down, go down, I'll be loud up here!", "happy"]]},
			{do = "land", island = &"palisade", wing = false, text = "Put down on the Palisade",
				say = [["vesper", "I'm doing laps of their north road with my lights on. You have six minutes."]]},
			{do = "hold", at = [{island = &"palisade", place = "terminal", i = 0}, {island = &"palisade", place = "terminal", i = 1}, {island = &"palisade", place = "terminal", i = 2}],
				hold = 3.0, prompt = "Sign in as the board", kind = "hack", alarm_on = "done", alarm = 0.6, cp = true, text = "Open the three inner gates  {n}/{total}",
				say = [["sable", "Three gates, four signatures. Any order. They will notice each one."]],
				retry = [["sable", "I have reopened the way in. They are calling it a fault. It is me."]],
				on = {1: [["rook", "Heard you're robbing the big house. I want it known I helped.", "happy"], ["juno", "Off this channel, Rook.", "angry"]],
					2: [["dispatch", "The chairman of Vantage is at gate two. No. That's... stop that car."]]},
				done = [["sable", "All gates open. It has never been this quiet in here. I dislike it."]]},
			{do = "drill", at = {island = &"palisade", place = "vault", i = 0}, time_to_open = 38.0, alarm = 5.0, cp = true, text = "Plant the drill on the Keystone vault",
				say = [["bram", "This is the good drill. My mother's. Don't scratch it."]],
				retry = [["bram", "She had two drills. She was a careful woman."]],
				alarm_say = [["dispatch", "Vault alarm. All units. All units, that is every one of you.", "angry"], ["thorne", "I told them to dig it deeper."]],
				half = [["thorne", "You know what it does. If it leaves here, nobody chooses who floats."],
					["juno", "Somebody chose, Ansel. You were on the bridge. You had a lamp.", "angry"],
					["thorne", "...I was twenty-two.", "worried"]]},
			{do = "hold", at = [{island = &"palisade", place = "vault", i = 0, offset = Vector3(0, 0, -6)}], hold = 2.4, prompt = "Lift the Keystone", kind = "steal", loot = 40000,
				text = "Take the Keystone", say = [["isolde", "There it is. Oh, look at it. Both hands. BOTH hands.", "happy"]],
				done = [["dispatch", "Commander, the fortress just dropped a metre. The whole fortress.", "worried"], ["isolde", "That's normal! That's extremely normal! Drive!"]]},
			{do = "drive", at = {island = &"palisade", deg = 100.0, r = 0.8}, radius = 34.0, text = "Pads are sealed: run the wall road", heat = 5.0, cp = true,
				retry = [["sable", "They had it for nine minutes. I opened the evidence room. The circle again, please."]],
				say = [["sable", "They have sealed the pads. I need ninety seconds. Please drive in a large circle."], ["bram", "Finally. A plan I understand."]]},
			{do = "drive", at = {island = &"palisade", deg = 215.0, r = 0.8}, radius = 34.0, text = "Keep moving: far side of the wall",
				say = [["vesper", "They've stopped following me. I'm insulted. They're all yours."]],
				beats = [[14.0, [["pip", "I count nineteen! That's not all of them, that's just where I stopped!", "worried"]]]]},
			{do = "drive", at = {island = &"palisade", deg = 320.0, r = 0.8}, radius = 34.0, text = "Once more round: Sable's nearly in",
				say = [["thorne", "Pull over, driver. I'm asking. I don't do that."], ["sable", "Eleven seconds. Ten. This would go faster if everyone hushed."]],
				done = [["sable", "Pads are yours. Go."]]},
			{do = "extract", island = &"palisade", say = [["juno", "Ramp's down, engines hot. Come on. Come ON.", "worried"]]},
			{do = "kill", heat = 2.0, no_cruise = true, wing = true, cp = true, overlap = 2, waves = [
				[{ship = &"lancer", count = 4, solo = 2, faction = &"law", tag = &"key_c", at = {ahead = 1100.0}, skill = 0.5}],
				[{ship = &"lancer", count = 3, solo = 2, faction = &"law", tag = &"key_d", at = {ahead = 1300.0}, skill = 0.55}, {ship = &"dart", count = 3, faction = &"crew", name = "Rook's Finest", tag = &"key_rook", at = {ahead = -500.0}, skill = 0.5, own = true, ally = true}],
				[{ship = &"lancer", count = 1, faction = &"law", name = "Cmdr. Thorne", tag = &"key_thorne", at = {ahead = 1400.0}, skill = 0.85, hull = 4.0}, {ship = &"lancer", count = 2, solo = 1, faction = &"law", tag = &"key_e", at = {ahead = 1500.0}, skill = 0.6}]],
				text = "The Keystone is smothering your cruise: fight  {n}/{total}",
				say = [["isolde", "It's pulling on your shard! No cruise till it settles! So sorry! Fight!", "worried"], ["pip", "Back on your wing! I had them all chasing me, it was AWFUL!", "happy"]],
				retry = [["isolde", "It wants to go with you, I can hear it. Once more!"]],
				beats = [[38.0, [["rook", "Constabulary cheque bounced. I'm on your side till Thursday.", "happy"], ["juno", "Rook. ...Fine. Thursday."]]]],
				done = [["thorne", "Engine's gone. I can still see you, Juno. I just can't stop you."]]},
			{do = "fly", at = {cloud = &"blackglass", offset = Vector3(-120, -60, 560)}, radius = 420.0, cp = true, patrols = false, text = "Cruise into Blackglass: they won't follow  {key:ship_cruise}",
				say = [["isolde", "It's settled! It likes you! Cruise, go, GO!", "happy"], ["dispatch", "All Lancers, all Lancers, they are making for the glass."]],
				done = [["dispatch", "...Hold at the edge. All units, hold. They're gone, Commander."]]},
			{do = "escape", far = 3000.0},
			{do = "land", island = &"halcyon", text = "Take it home to Halcyon",
				say = [["pip", "Is it over? Nobody's shooting. I don't know what to do with my hands."],
					["isolde", "Set down gently. Juno has the tuning fork. She's had it for years."]]},
		],
		ending = [
			["juno", "They let Low Candle sink because it was the poor one. Four thousand doors."],
			["isolde", "Hold it steady. A little lower. There. THERE. That's the note.", "happy"],
			["juno", "Look south-east. Down, under the cloud. Give it a minute."],
			["pip", "...There's a light. There's a light down there!", "happy"],
			["juno", "That's the lamp on Cooper's Steps. That's my street."],
			["thorne", "I see it too. I'm writing that my scope was broken.", "worried"],
			["bram", "It's a long way up, though. They'll want food. Parts. Money."],
			["juno", "Then we've work to do. Every job lifts her a bit. Who's flying?", "happy"]]}
