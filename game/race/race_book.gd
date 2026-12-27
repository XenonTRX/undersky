class_name RaceBook
## Every street event in the game: what it is called, what it is about and what kind of road suits it. RaceRoutes finds
## the road. Ids are <island>_<slug> and are what save files, missions and Races.start() use.
##
## kind: circuit | sprint | drift | time | outrun     len: metres of road (one lap)     winding: heading change, rad per km
## corners: junction turns per km it can live with    hot: metres of nerve, heat added per lap for doing it under police noses
## like: what this event wants more of. Road kinds and place names, plus drop (downhill), high, low, inner, outer (island rim), twist
##       and jumps (roads that are missing a piece; only used by events that ask).   share: may reuse roads of the events above it

const PRIZE := {1: 1500, 2: 3600, 3: 8000}      ## first place. Second gets 40 %, third 15 %
const BUY_IN := {1: 150, 2: 500, 3: 1500}

const EVENTS := {
	&"halcyon": [
		{slug = "harbour_loop", name = "Harbour Loop", kind = &"circuit", tier = 1, laps = 2, len = [1500, 2400], winding = 4.5, like = {low = 2.5, pad = 0.8, truck_depot = 0.5}, blurb = "Under the expressway, along the quay, mind the cranes."},
		{slug = "neon_stitch", name = "Neon Stitch", kind = &"sprint", tier = 1, len = [2000, 3000], winding = 5.0, corners = 5.0, like = {inner = 4.0, vault = 0.6, jobs = 0.4}, blurb = "Straight through downtown. Nothing about it is straight."},
		{slug = "lantern_hill", name = "Lantern Hill", kind = &"drift", tier = 1, len = [900, 1700], winding = 9.0, like = {high = 3.0, twist = 1.0}, blurb = "Old town. Wet cobbles, narrow opinions."},
		{slug = "last_ferry", name = "Last Ferry", kind = &"time", tier = 1, len = [2600, 3800], winding = 3.5, like = {highway = 1.5, outer = 1.0}, blurb = "The ferry won't wait. It never has."},
		{slug = "long_dusk", name = "The Long Dusk", kind = &"circuit", tier = 2, laps = 2, len = [2800, 4000], winding = 3.5, like = {highway = 1.2, outer = 1.0}, blurb = "Expressway in, city out, twice."},
	],
	&"cinder": [
		{slug = "slag_run", name = "Slag Run", kind = &"circuit", tier = 1, laps = 2, len = [1600, 2600], winding = 4.0, like = {street = 0.6, alley = 0.6, truck_depot = 0.5}, blurb = "Between the furnaces. Bring a car you don't love."},
		{slug = "night_shift", name = "Night Shift", kind = &"sprint", tier = 2, len = [2400, 3600], winding = 3.5, like = {highway = 0.8, garage = 0.4}, blurb = "Clock in at one gate, clock out at the other."},
		{slug = "quench", name = "Quench", kind = &"drift", tier = 2, len = [1200, 2200], winding = 6.0, like = {twist = 2.0, pad = 0.4}, blurb = "Hot tyres, wet road. Listen to it hiss."},
		{slug = "tap_to_tap", name = "Tap to Tap", kind = &"time", tier = 2, len = [2600, 4000], winding = 3.0, like = {highway = 1.5, outer = 0.8}, blurb = "Eleven minutes between pours. You need two."},
		{slug = "crucible", name = "The Crucible", kind = &"circuit", tier = 2, laps = 2, len = [2600, 3600], winding = 3.5, like = {highway = 1.0, police = 0.3}, blurb = "Whatever comes out the far side is a racing driver."},
	],
	&"vantage": [
		{slug = "dividend", name = "Dividend", kind = &"circuit", tier = 2, laps = 2, len = [1800, 2800], winding = 5.0, like = {street = 1.0, twist = 0.6}, blurb = "Round the terraces, past people who own terraces."},
		{slug = "hostile_takeover", name = "Hostile Takeover", kind = &"sprint", tier = 3, len = [2600, 4000], winding = 5.0, like = {drop = 1.5, vault = 0.3}, blurb = "Top of the tower to the bottom of the market."},
		{slug = "velvet_rope", name = "Velvet Rope", kind = &"drift", tier = 3, len = [1300, 2400], winding = 7.0, like = {twist = 2.0, alley = 0.3}, blurb = "Dress code: sideways."},
		{slug = "glass_orbit", name = "Glass Orbit", kind = &"time", tier = 2, len = [3000, 5200], winding = 2.6, like = {highway = 2.0, outer = 1.5}, blurb = "The ring road at the speed it was designed to forbid."},
		{slug = "old_money", name = "Old Money Mile", kind = &"circuit", tier = 3, laps = 2, len = [3000, 4600], winding = 4.0, like = {highway = 0.8, bridge = 1.0, outer = 0.5}, blurb = "Nobody here has ever been overtaken before."},
	],
	&"mirrorlake": [
		{slug = "the_thread", name = "The Thread", kind = &"sprint", tier = 2, rival = &"vesper", len = [2000, 4200], winding = 8.0, tries = 30, like = {drop = 3.0, twist = 2.0}, blurb = "Summit to lake. Vesper's mountain, Vesper's rules."},
		{slug = "low_cloud", name = "Low Cloud", kind = &"drift", tier = 2, len = [1300, 2800], winding = 9.0, tries = 40, share = true, like = {high = 2.0, twist = 3.0}, blurb = "Every hairpin has a memorial. Try not to add one."},
		{slug = "lakeside", name = "Lakeside Stroll", kind = &"circuit", tier = 1, laps = 2, len = [1200, 2600], winding = 5.0, like = {jobs = 0.4, street = 1.0}, blurb = "Lanterns, bathhouses, four cars in one lane."},
		{slug = "first_light", name = "First Light", kind = &"time", tier = 2, len = [2000, 4400], winding = 7.0, tries = 40, share = true, like = {drop = -3.0, twist = 1.0}, blurb = "Uphill. The dusk never ends, but people still race it."},
		{slug = "rimway", name = "Rimway Ghost", kind = &"circuit", tier = 3, rival = &"vesper", laps = 1, len = [4200, 6200], winding = 2.2, like = {highway = 2.0, outer = 2.0}, blurb = "Look over the rail once. That's the whole pitch."},
	],
	&"palisade": [
		{slug = "perimeter_dash", name = "Perimeter Dash", kind = &"circuit", tier = 3, laps = 1, hot = 0.9, len = [3400, 5000], winding = 2.6, like = {highway = 2.0, outer = 2.0}, blurb = "One lap of the wall. The wall is watching."},
		{slug = "inside_the_wire", name = "Inside the Wire", kind = &"circuit", tier = 2, laps = 2, hot = 0.5, len = [1500, 2800], winding = 4.5, like = {street = 1.0, police = 0.8}, blurb = "Past the front door of every officer you've annoyed."},
		{slug = "changing_guard", name = "Changing of the Guard", kind = &"time", tier = 3, hot = 0.4, len = [2400, 4200], winding = 3.5, like = {police = 0.6, highway = 0.5}, blurb = "Two minutes when nobody's at the window."},
		{slug = "parade_ground", name = "Parade Ground", kind = &"drift", tier = 3, hot = 0.4, len = [1300, 2600], winding = 6.0, like = {twist = 2.0, street = 0.6}, blurb = "Immaculate tarmac. For now."},
		{slug = "curfew", name = "Curfew", kind = &"sprint", tier = 2, hot = 0.4, len = [2000, 3400], winding = 4.0, like = {drop = 0.8, terminal = 0.3}, blurb = "Out of the keep and gone before the count."},
	],
	&"tumbledown": [
		{slug = "scrap_derby", name = "Scrap Derby", kind = &"circuit", tier = 1, laps = 2, len = [1000, 2600], winding = 4.5, tries = 24, like = {street = 0.8, dirt = 1.0}, blurb = "Contact is legal. Everything is legal."},
		{slug = "broken_span", name = "Broken Span", kind = &"sprint", tier = 2, len = [1800, 3600], winding = 4.0, tries = 40, like = {jumps = 3.0, dirt = 0.8}, blurb = "The bridge is out. So is the other one. Go faster."},
		{slug = "dust_devil", name = "Dust Devil", kind = &"drift", tier = 1, len = [900, 2200], winding = 6.0, like = {dirt = 3.0, twist = 1.5}, blurb = "Loose dirt, loose rules, loose bolts."},
		{slug = "loose_change", name = "Loose Change", kind = &"time", tier = 1, len = [2000, 4000], winding = 3.5, like = {bridge = 1.0, dirt = 0.5}, blurb = "Beat the clock before the clock falls off."},
		{slug = "the_rattler", name = "The Rattler", kind = &"circuit", tier = 2, laps = 1, len = [3400, 5600], winding = 2.6, like = {bridge = 2.0, outer = 1.0}, blurb = "Nine rocks, eight bridges, most of them attached."},
	],
}


## Specs for one island, completed with ids and money, in the order RaceRoutes should serve them.
static func specs(island: StringName) -> Array:
	var out := []
	for e: Dictionary in EVENTS.get(island, []):
		var s := e.duplicate(true)
		s.id = StringName("%s_%s" % [island, e.slug])
		s.island = island
		s.loop = e.kind == &"circuit"
		s.laps = int(e.get("laps", 1))
		s.prize = int(PRIZE[e.tier] * (1.0 if e.kind in [&"circuit", &"sprint"] else 0.7))
		s.buy_in = int(BUY_IN[e.tier]) if e.kind in [&"circuit", &"sprint"] else 0
		out.append(s)
	return out


static func find(id: StringName) -> Dictionary:
	var island := StringName(String(id).get_slice("_", 0))
	for s: Dictionary in specs(island):
		if s.id == id: return s
	return {}
