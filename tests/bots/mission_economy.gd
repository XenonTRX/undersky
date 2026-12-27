extends Node
## How long until the next purchase? Estimates a person's time for every kind of job from the real distances, then lets
## a sensible shopper play the story with one contract in between and prints what they could buy when.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/mission_economy.gd --max=60

const CART := [["tires 1", 1500], ["engine 1", 2500], ["autocannon", 4500], ["reactor 2", 6500], ["tires 2", 4000], ["shield 2", 7000], ["ronin", 12000], ["marlin", 18000],
	["engine 2", 6000], ["swarm", 9500], ["emp", 5000], ["magnate", 21000], ["reactor 3", 19000], ["ox", 32000], ["shield 3", 17000], ["lance", 15000], ["engine 3", 14000], ["wraith", 58000], ["seraph", 62000]]


func _ready() -> void: _go.call_deferred()


func _go() -> void:
	await get_tree().process_frame
	print("[eco] kind       rank 0          rank 5          rank 10        (credits, minutes, credits a minute)")
	for kind: StringName in Contracts.KIND_PAY:
		var row := "[eco] %-9s" % kind
		for rank: int in [0, 5, 10]:
			var pay := 0.0; var secs := 0.0; var n := 0
			for isl: StringName in Db.ISLANDS:
				for s in 80:
					if Contracts.kind_of(isl, s) != kind: continue
					var d := Contracts.make(isl, s, rank)
					pay += d.payout; secs += seconds(d, isl); n += 1
			row += "%6d %4.1f %5d" % [pay / n, secs / n / 60.0, pay / secs * 60.0]
		print(row)
	for i in Story.count():
		var d := Story.job(i)
		print("[eco] story %-18s %6d  %4.1f min" % [d.id, d.payout, seconds(d, &"halcyon") / 60.0])
	var worst := 0
	var purse := float(Profile.fresh().credits) if Profile.has_method(&"fresh") else 5000.0
	var jobs := 0; var minutes := 0.0; var since := 0; var story := 0
	var g := RandomNumberGenerator.new(); g.seed = 3
	for item: Array in CART:
		while purse < item[1]:
			var d: Dictionary
			if jobs % 2 == 0 and story < Story.count():
				d = Story.job(story); story += 1
			else: # the best paid of the few on the board, most of the time
				var isl: StringName = Db.ISLANDS.keys()[g.randi() % 6]
				var board := range(5).map(func(_k: int) -> Dictionary: return Contracts.make(isl, g.randi() % 100000, story))
				board.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.payout > b.payout)
				d = board[g.randi() % 3]
			purse += d.payout * 0.92 # repairs, fines, the odd dropped bag
			minutes += seconds(d, &"halcyon") / 60.0
			jobs += 1; since += 1
		purse -= item[1]
		worst = maxi(worst, since)
		print("[eco] buy %-10s %6d  after %d jobs  (job %d, story %d, %.1f h, %d left)" % [item[0], item[1], since, jobs, story, minutes / 60.0, purse])
		since = 0
	Dev.finish(worst <= 6, "longest wait %d jobs, everything after %d jobs and %.1f h" % [worst, jobs, minutes / 60.0])


## A person's time, roughly: cruising at 300, town driving at 28, about 20 s a fighter, a while to shake the law.
func seconds(d: Dictionary, from: StringName) -> float:
	var run := MissionRun.new(d, Missions)
	var here: Vector3 = Db.ISLANDS[from].pos
	var out := 0.0
	var hot := false
	for s: Dictionary in d.steps:
		if s.get("heat", 0.0) > 0.0 or s.get("alarm", 0.0) > 0.0: hot = true
		match s.do:
			"launch": out += 8.0
			"fly", "land":
				var to: Vector3 = Db.ISLANDS[s.island].pos if s.do == "land" else run.spot(s.at).origin
				if here.distance_to(to) > 1500.0: out += here.distance_to(to) / 300.0 + 22.0
				if s.do == "land": out += 20.0
				here = to
			"drive", "hold", "drill":
				for at: Variant in (s.at if s.at is Array else [s.at]):
					var to := here + Vector3(30, 0, 0) if at is Dictionary and at.has("last") else run.spot(at).origin
					out += here.distance_to(to) * 1.3 / (80.0 if s.get("ship", false) else 28.0) + float(s.get("hold", 0.0)) + 2.0
					here = to
				out += float(s.get("time_to_open", 0.0))
			"truck": out += 95.0
			"convoy": out += 80.0
			"crates": out += 7.0 * s.n + (here.distance_to(run.spot(s.at).origin) / 260.0 if not s.at.has("last") else 0.0)
			"kill":
				for w: Array in s.waves:
					for g: Dictionary in w:
						if not g.get("ally", false): out += 20.0 * int(g.count) * maxf(float(g.get("hull", 1.0)), 1.0)
			"race": out += 110.0
			"relic": out += 110.0
			"escape": out += 40.0 if hot else 0.0
			"extract":
				out += here.distance_to(Db.ISLANDS[s.island].pos) * 0.6 / 24.0 + 35.0 + (25.0 if hot else 0.0)
				here = Db.ISLANDS[s.island].pos
	return out
