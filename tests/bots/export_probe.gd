extends Node
## Runs inside a packaged game and opens every file the project has, to catch what the packaging left behind.
## tests/export_check.sh starts it; the package holds no tests, so this script and the list are given by full path.
##   UNDERSKY --headless -- --dev --bot=/full/path/export_probe.gd --list=/full/path/files.txt

func _ready() -> void:
	var missing: PackedStringArray = []
	var n := 0
	for line in FileAccess.get_file_as_string(Dev.opt("list")).split("\n", false):
		var p := "res://" + line.strip_edges()
		n += 1
		if not ResourceLoader.exists(p) or load(p) == null: missing.append(p)
		if n % 40 == 0: await get_tree().process_frame
	var inside := ResourceLoader.exists("res://tests/bots/hud_show.gd")
	print("[probe] %s %s, %d islands, %d files" % [OS.get_name(), "template" if OS.has_feature("template") else "editor", Game.world.islands.size(), n])
	Dev.finish(n > 300 and missing.is_empty() and not inside,
		"every file opens" if missing.is_empty() and n > 300 else "%d of %d files missing: %s" % [missing.size(), n, ", ".join(missing.slice(0, 12))])
