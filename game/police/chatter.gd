class_name Chatter
extends RefCounted
## The police band, as overheard by the crew. Host only: decides whether anything is worth saying, words it from what is
## really going on (street, direction, speed, the car's colour), and sends it to everyone. Lines are dropped, not queued,
## when somebody spoke a moment ago, so what you do hear is always about now.

const WAYS: Array[String] = ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]
const NAMED := {&"garage": "the garage", &"jobs": "the job board", &"vault": "the vault", &"police": "the station", &"truck_depot": "the truck depot", &"stash": "the containers", &"terminal": "the data terminal"}
## what -> [who, mood, prio, s before the same subject comes up again, lines]. {where} {way} {kmh} {car} {n} are filled in.
const LINES := {
	&"speeding": [&"dispatch", &"neutral", 2, 20.0, ["{car} doing {kmh} {where}. All units, we have a runner.", "Clocked a {car} at {kmh}, heading {way}. Pull them over.", "{kmh} {where}. Somebody's in a hurry. Stop that {car}."]],
	&"hit_and_run": [&"dispatch", &"neutral", 2, 20.0, ["Hit and run {where}. Looking for a {car}.", "Caller reports a {car} using other cars as brakes. {where_cap}."]],
	&"ramming": [&"dispatch", &"angry", 2, 20.0, ["That {car} just hit a patrol car! All units!", "Officer struck {where}. The {car} did it on purpose."]],
	&"alarm": [&"dispatch", &"neutral", 2, 20.0, ["Alarm {place}. All available units, respond.", "We have an alarm {place}. Move."]],
	&"truck": [&"dispatch", &"worried", 2, 20.0, ["Bullion truck under attack {where}! All units to the truck!"]],
	&"start": [&"dispatch", &"neutral", 2, 20.0, ["All units, suspect is a {car}, {where}.", "Looking for a {car}, last seen heading {way}."]],
	&"update": [&"dispatch", &"neutral", 1, 15.0, ["Suspect heading {way}, {kmh}.", "{car_cap} {where}, {way}bound.", "Still on them. {way_cap}bound, {kmh}."]],
	&"tunnel": [&"dispatch", &"neutral", 1, 25.0, ["Suspect heading for the tunnel. Cover the far end.", "They're going into the tunnel. Lights on, everyone."]],
	&"highway": [&"dispatch", &"neutral", 1, 30.0, ["They're on the expressway, {way}bound.", "Expressway, {way}bound. This will get fast."]],
	&"alley": [&"dispatch", &"neutral", 1, 25.0, ["Suspect cut into an alley. Get someone to the other end.", "Alley {near}. Watch your mirrors."]],
	&"bridge": [&"dispatch", &"neutral", 1, 25.0, ["They're taking the bridge. Close it behind them."]],
	&"dirt": [&"dispatch", &"neutral", 1, 25.0, ["They've left the asphalt. Mind the edge.", "Dirt road, {way}bound. Eat dust, everyone."]],
	&"jump": [&"dispatch", &"worried", 1, 20.0, ["They jumped it. They actually jumped it.", "Suspect is airborne. No, not that kind."]],
	&"heat2": [&"dispatch", &"neutral", 2, 30.0, ["More units on the way. Box them in.", "Requesting backup {where}. Get around them."]],
	&"heat3": [&"dispatch", &"angry", 2, 30.0, ["Roadblocks authorised. Spikes too.", "That's enough. Block the roads."]],
	&"heat4": [&"thorne", &"angry", 3, 30.0, ["This is Thorne. Send the Bastions. Head on.", "Thorne here. I want that {car} stopped, not followed."]],
	&"heat5": [&"thorne", &"angry", 3, 30.0, ["Everything we have. Now.", "Thorne to all units. Nobody goes home before they do."]],
	&"block": [&"dispatch", &"neutral", 2, 12.0, ["Roadblock going up {ahead}. Keep them coming.", "Block is set {ahead}. Hold your line."]],
	&"block_spikes": [&"dispatch", &"neutral", 2, 12.0, ["Roadblock {ahead}. Spikes are in the gap.", "Strip's down {ahead}. Leave them one way through."]],
	&"block_through": [&"dispatch", &"worried", 2, 10.0, ["They went through the block. After them!", "Block's behind them. Everybody turn around."]],
	&"spiked": [&"dispatch", &"happy", 2, 8.0, ["Tyres are gone! Close in.", "Spikes got them. They can't run on that."]],
	&"wrecked": [&"dispatch", &"worried", 2, 9.0, ["Unit {n} is out. Send a tow.", "We lost {n}. Keep your distance.", "Unit {n} wrecked {where}. Driver's walking."]],
	&"wrecked_heavy": [&"dispatch", &"worried", 2, 9.0, ["They dropped a Bastion. How do you drop a Bastion?", "Bastion is down {where}."]],
	&"wrecked_thorne": [&"thorne", &"angry", 2, 25.0, ["That's another one. Stop admiring their driving.", "I sign for those cars, you know."]],
	&"pit": [&"dispatch", &"neutral", 1, 26.0, ["Going for the spin.", "Tap them on the corner. Now."]],
	&"emp": [&"dispatch", &"neutral", 3, 8.0, ["EMP charging. Everyone else, back off.", "Stand clear, pulse in three."]],
	&"boxed": [&"dispatch", &"neutral", 2, 10.0, ["We've got them boxed. Hold it. Hold it.", "Suspect's stopped. Close the box."]],
	&"busted": [&"dispatch", &"happy", 3, 5.0, ["Suspect in custody. Somebody call a tow.", "Got them. Paperwork's yours, Unit {any}."]],
	&"lost": [&"dispatch", &"worried", 2, 9.0, ["Lost visual {near}. Fan out.", "Anyone have eyes on that {car}? Last seen {near}.", "They've vanished {near}. Check the side streets."]],
	&"found": [&"dispatch", &"neutral", 2, 9.0, ["There they are! {where_cap}, {way}bound.", "Got eyes on the {car}. {near_cap}."]],
	&"clear": [&"dispatch", &"neutral", 2, 5.0, ["No sign of them. All units, stand down.", "That's it, they're gone. Back to patrol."]],
	&"clear_high": [&"thorne", &"neutral", 2, 5.0, ["Call it off. They'll be back. They always come back.", "Let them sleep on it. I know that car now."]],
	&"airborne": [&"dispatch", &"neutral", 2, 20.0, ["They're off the ground. Handing over to the Lancers.", "Suspect has a ship. Lancers, your turn."]],
	&"truck_hit": [&"dispatch", &"worried", 2, 20.0, ["Bullion truck is being rammed! Escort, engage!"]],
	&"truck_cracked": [&"dispatch", &"worried", 3, 5.0, ["The truck's open! Cargo is on the road!"]],
	&"ambush": [&"rook", &"happy", 2, 60.0, ["Nice car. My people would like a closer look.", "Toll road, friend. You've met the toll."]],
}
const GAP := 4.5                    ## s of quiet after anybody spoke, unless it is important

var boss: GroundDirector
var _said := {}
var _last := {}                     ## subject -> index of the line used last
var _quiet_until := 0.0
var _update_t := 9.0
var _hop := -1
var _level := 0
var _air := 0.0
var _was_airborne := false


func _init(d: GroundDirector) -> void:
	boss = d


# ------------------------------------------------------------------ things that happen by themselves
func tick(dt: float) -> void:
	var lv := Heat.level
	if lv != _level:
		if lv > _level and lv >= 2 and Heat.state == Heat.State.PURSUIT: say(StringName("heat%d" % lv), _lead())
		_level = lv
	if Heat.state != Heat.State.PURSUIT:
		_update_t = 8.0; _hop = -1
		return
	if Heat.airborne and not _was_airborne: say(&"airborne")
	_was_airborne = Heat.airborne
	var s := _lead()
	if s == null or not is_instance_valid(s.car) or boss.time - s.seen_at > 1.0 or s.ahead.is_empty(): return
	# In the air for real?
	_air = _air + dt if s.car.grounded == 0 and s.speed > 15.0 else 0.0
	if _air > 0.8: say(&"jump", s); _air = -5.0
	# A change of road is news; otherwise a position report now and then.
	_update_t -= dt
	var h := s.ahead[0]
	if h >> 1 != _hop:
		_hop = h >> 1
		var kind := s.nav.graph.edges[_hop].kind
		var next := s.ahead[1] if s.ahead.size() > 1 else h
		var space := boss.get_viewport().world_3d.direct_space_state
		if s.speed > 14.0 and s.nav.length(next) > 60.0 and s.nav.covered(next, space): say(&"tunnel", s)
		elif kind != &"street" and s.speed > 12.0: say(kind, s)
	elif _update_t <= 0.0 and s.speed > 12.0:
		_update_t = randf_range(13.0, 20.0)
		say(&"update", s)


func _lead() -> Pursuit.Suspect:
	for s in boss.pursuit.suspects:
		if not s.lawless: return s
	return null


func state(from: int, to: int, _who: Array) -> void:
	var s := _lead()
	match to:
		Heat.State.PURSUIT:
			if from == Heat.State.COOLDOWN: say(&"found", s)
			elif boss.time - _last_crime > 3.0: say(&"start", s)
		Heat.State.COOLDOWN: say(&"lost", s)
		Heat.State.CLEAR:
			if from == Heat.State.COOLDOWN: say(&"clear_high" if _level >= 4 else &"clear", s)


var _last_crime := -99.0


func crime(what: StringName, s: Pursuit.Suspect, pos: Vector3 = Vector3.INF) -> void:
	_last_crime = boss.time
	say(what, s, {pos = pos})


# ------------------------------------------------------------------ saying it
func say(what: StringName, s: Pursuit.Suspect = null, info: Dictionary = {}) -> void:
	if what == &"block" and info.get("spikes", false): what = &"block_spikes"
	if what == &"wrecked":
		if info.get("heavy", false): what = &"wrecked_heavy"
		elif Heat.level >= 4 and randf() < 0.35: what = &"wrecked_thorne"
	var l: Array = LINES.get(what, [])
	if l.is_empty(): return
	var now := boss.time
	if now < float(_said.get(what, -1.0)): return
	if now < _quiet_until and int(l[2]) < 3 and not (int(l[2]) == 2 and now > _quiet_until - 2.5): return
	var pool: Array = l[4]
	var i := randi() % pool.size()
	if pool.size() > 1 and i == int(_last.get(what, -1)): i = (i + 1) % pool.size()
	_last[what] = i
	var text := fill(pool[i], s, info)
	if text == "": return
	_said[what] = now + float(l[3])
	_quiet_until = now + GAP + text.length() * 0.05
	Heat.to_all(&"say", [l[0], text, l[1], l[2], &"", 0.0])


func fill(line: String, s: Pursuit.Suspect, info: Dictionary) -> String:
	if "{" not in line: return line
	if s and not is_instance_valid(s.car): s = null
	var out := line
	if s == null and ("{car" in out or "{way" in out or "{kmh" in out): return ""
	var pos: Vector3 = s.pos if s else info.get("pos", Heat.last_seen)
	var words := {near = near(pos), n = "Unit %d" % int(info.get("n", 0)) if "Unit {n}" not in out else str(info.get("n", 0)), any = str(randi() % 30 + 1)}
	words.place = near(info.pos) if info.has("pos") and (info.pos as Vector3).is_finite() else words.near
	words.where = where(s) if s else words.near
	if s:
		words.way = heading(s.dir)
		words.kmh = "%d" % (roundi(s.speed * 0.36) * 10)
		words.car = describe(s.car)
	if info.has("hop") and s:
		var kind := s.nav.graph.edges[int(info.hop) >> 1].kind
		words.ahead = "on the expressway" if kind == &"highway" else "on the bridge" if kind == &"bridge" else near(s.nav.at(info.hop, s.nav.length(info.hop) * 0.5))
	else: words.ahead = "ahead of them"
	for k: String in words:
		out = out.replace("{%s}" % k, words[k])
		var cap: String = words[k]
		out = out.replace("{%s_cap}" % k, cap.left(1).to_upper() + cap.substr(1))
	return out.left(1).to_upper() + out.substr(1)


static func heading(d: Vector3) -> String:
	return WAYS[posmod(roundi(atan2(d.x, -d.z) / (TAU / 8.0)), 8)]


## "near the truck depot", or the part of the island when nothing with a name is close.
static func near(pos: Vector3) -> String:
	var id := Db.island_at(pos, 300.0)
	if id == &"" or Game.world == null: return "over open sky"
	var isl := Game.world.island(id)
	var best := 130.0; var what := ""
	for k: StringName in NAMED:
		for t: Transform3D in isl.places(k):
			var d := t.origin.distance_to(pos)
			if d < best: best = d; what = NAMED[k]
	for p in isl.pads:
		var d := p.global_position.distance_to(pos)
		if d < best: best = d; what = "the landing pads"
	if what != "": return "near " + what
	var c: Vector3 = Db.ISLANDS[id].pos
	var off := Vector3(pos.x - c.x, 0, pos.z - c.z)
	return "in the centre" if off.length() < float(Db.ISLANDS[id].radius) * 0.25 else "on the %s side" % heading(off)


static func where(s: Pursuit.Suspect) -> String:
	if s.ahead.is_empty(): return near(s.pos)
	match s.nav.graph.edges[s.ahead[0] >> 1].kind:
		&"highway": return "on the expressway"
		&"bridge": return "on the bridge"
		&"alley": return "in the alleys"
		&"dirt": return "off the asphalt"
	return near(s.pos)


static func describe(c: Car) -> String:
	return "%s %s" % [colour(c.build.get("paint", Color.WHITE)), String(c.stats.name)]


static func colour(c: Color) -> String:
	if c.v < 0.18: return "black"
	if c.s < 0.16: return "white" if c.v > 0.8 else "grey"
	var h := c.h * 360.0
	if h < 14.0 or h >= 345.0: return "red"
	if h < 42.0: return "orange" if c.v > 0.5 else "brown"
	if h < 68.0: return "yellow"
	if h < 165.0: return "green"
	if h < 198.0: return "teal"
	if h < 252.0: return "blue"
	if h < 292.0: return "purple"
	return "pink"
