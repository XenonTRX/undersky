extends Node
## Times the island build without anything else running: HEADLESS=1 tools/run.sh --scene=res://tests/bots/empty.tscn --bot=res://tests/bots/island_time.gd

func _ready() -> void:
	IslandKit.prepare()
	for id: StringName in Db.ISLANDS:
		if Dev.has("only") and not (String(id) in Dev.opt("only").split(",")): continue
		var t := Time.get_ticks_usec()
		var b := IslandBuilder.new(id)
		b.compute()
		print("[time] %s alone %.0f ms  %s" % [id, (Time.get_ticks_usec() - t) / 1000.0, b.times])
	var t := Time.get_ticks_usec()
	IslandBuilder.prepare(Db.ISLANDS.keys())
	for id: StringName in Db.ISLANDS:
		var isl := Island.new()
		add_child(isl)
		isl.build(id, 0)
	print("[time] all six, threaded, with nodes: %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	Dev.finish(true)
