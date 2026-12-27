extends Node
## The jobs as data: every line fits the radio, every step is one the engine knows, every place exists, and the board
## always has something on it. Whether they can be played is tests/bots/mission_all.sh.

const KINDS := ["launch", "fly", "drive", "land", "hold", "drill", "truck", "convoy", "crates", "kill", "race", "relic", "escape", "extract", "wait"]
const PLACES := ["vault", "terminal", "stash", "garage", "race_start", "truck_depot"]
const LEAST := {"terminal": 5, "stash": 8}   ## how many every island has at least; places wrap around
const MOODS := ["neutral", "happy", "angry", "worried"]


func _db() -> Node: return get_node("/root/Db")


## Everything wrong with one job.
func _faults(d: Dictionary) -> Array:
	var bad := []
	var db := _db()
	for k: String in ["id", "title", "giver", "kind", "island", "payout", "tier", "brief", "distance_text", "steps", "ending"]:
		if not d.has(k): bad.append("%s has no %s" % [d.get("id", "?"), k])
	if not bad.is_empty(): return bad
	if not db.CHARACTERS.has(d.giver): bad.append("%s: giver %s" % [d.id, d.giver])
	if String(d.brief).length() > 95 or String(d.brief).contains("{"): bad.append("%s brief: %s" % [d.id, d.brief])
	_lines(d.ending, d.id, bad)
	_lines(d.get("failed", []), d.id, bad)
	var loot := 0
	for i in d.steps.size():
		var s: Dictionary = d.steps[i]
		var here := "%s step %d" % [d.id, i]
		if not KINDS.has(s.do): bad.append("%s: do %s" % [here, s.do])
		for f: String in ["say", "done", "retry", "alarm_say", "half", "spotted"]: _lines(s.get(f, []), here, bad)
		for b: Array in s.get("beats", []): _lines(b[1], here, bad)
		for b: Array in s.get("on", {}).values(): _lines(b, here, bad)
		if s.has("at") and s.at is Array:
			var seen := {}
			for p: Dictionary in s.at:
				if p.has("place") and not p.has("offset"): seen["%s %s %d" % [p.island, p.place, int(p.i) % int(LEAST.get(p.place, 99))]] = true
			if not seen.is_empty() and seen.size() < s.at.size(): bad.append("%s: two of its targets are one place" % here)
		if s.has("close"): _lines(s.close[1], here, bad)
		if s.has("at"):
			for p: Variant in (s.at if s.at is Array else [s.at]): _place(p, here, bad)
		for w: Array in s.get("waves", []) + ([s.foes] if s.has("foes") else []):
			for g: Dictionary in w:
				_place(g.at, here, bad)
				if not db.SHIPS.has(g.ship) and not ["dart", "lancer", "hulk"].has(String(g.ship)): bad.append("%s: ship %s" % [here, g.ship])
		if s.has("island") and not db.ISLANDS.has(s.island): bad.append("%s: island %s" % [here, s.island])
		if String(s.get("text", "")).length() > 78: bad.append("%s text is long: %s" % [here, s.text])
		loot += int(s.get("loot", 0))
	if loot > 0 and loot != int(d.payout): bad.append("%s pays %d but holds %d" % [d.id, d.payout, loot])
	return bad


func _lines(lines: Array, here: String, bad: Array) -> void:
	for l: Array in lines:
		if not _db().CHARACTERS.has(StringName(l[0])): bad.append("%s: nobody called %s" % [here, l[0]])
		if String(l[1]).length() >= 90: bad.append("%s: %d characters: %s" % [here, String(l[1]).length(), l[1]])
		if String(l[1]).contains("{"): bad.append("%s: unfilled: %s" % [here, l[1]])
		if l.size() > 2 and not MOODS.has(l[2]): bad.append("%s: mood %s" % [here, l[2]])


func _place(p: Variant, here: String, bad: Array) -> void:
	if p is Vector3: return
	var d: Dictionary = p
	var db := _db()
	for k: String in ["island", "off"]:
		if d.has(k) and not db.ISLANDS.has(d[k]): bad.append("%s: island %s" % [here, d[k]])
	if d.has("cloud") and not db.CLOUDS.has(d.cloud): bad.append("%s: cloud %s" % [here, d.cloud])
	if d.has("place") and not PLACES.has(String(d.place)): bad.append("%s: place %s" % [here, d.place])


func test_story_is_sound() -> Array:
	var bad := []
	if Story.count() != 10: bad.append("%d story jobs" % Story.count())
	for i in Story.count(): bad.append_array(_faults(Story.job(i)))
	return bad


func test_contracts_are_sound() -> Array:
	var bad := []
	for isl: StringName in _db().ISLANDS:
		var kinds := {}
		for s in 60:
			for rank: int in [0, 4, 10]:
				var d := Contracts.make(isl, s * 977 + 5, rank)
				bad.append_array(_faults(d))
				if d.tier < 1 or d.tier > 5: bad.append("%s tier %d" % [d.id, d.tier])
		for s in 500: kinds[Contracts.kind_of(isl, s)] = true # the rarest is one in twenty or so
		if kinds.size() < Contracts.WEIGHTS[isl].size(): bad.append("%s only ever offers %s" % [isl, kinds.keys()])
	return bad.slice(0, 12)


func test_contracts_repeat_exactly() -> Variant:
	# Every peer builds the board from seeds. If this drifts, people accept different jobs under one id.
	for s in 40:
		if str(Contracts.make(&"vantage", s, 6)) != str(Contracts.make(&"vantage", s, 6)): return "seed %d differs" % s
	return null


func test_pay_grows_with_tier() -> Array:
	var sum := [0.0, 0.0, 0.0, 0.0, 0.0]
	var n := [0, 0, 0, 0, 0]
	for isl: StringName in _db().ISLANDS:
		for s in 120:
			var d := Contracts.make(isl, s, s % 11)
			sum[d.tier - 1] += d.payout; n[d.tier - 1] += 1
	var bad := []
	for k in range(1, 5):
		if n[k] == 0 or n[k - 1] == 0: bad.append("no tier %d jobs" % (k + 1))
		elif sum[k] / n[k] <= sum[k - 1] / n[k - 1]: bad.append("tier %d pays less than tier %d" % [k + 1, k])
	return bad
