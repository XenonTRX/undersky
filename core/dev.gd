extends Node
## Test harness, inert unless the game is launched with "-- --dev". Everything agents and CI need to
## launch straight into a situation, drive it with a bot, take screenshots and quit.
##
##   tools/run.sh --island=halcyon --mode=car --shots=2,5 --out=/tmp/x --quit=6
##   --dev               enable (added by tools/run.sh)
##   --scene=res://...   open this scene instead of the world
##   --mode=ship|car     start flying or driving           --island=<id>  start there
##   --pos=x,y,z         start position (ship)             --credits=N    set credits
##   --bot=res://tests/bots/foo.gd   Node script added to the tree once the world is ready
##   --shots=1.5,4       screenshot times (s after ready)  --out=<prefix> files are <prefix>_<t>.png
##   --quit=N            quit N s after ready              --time=N       Engine.time_scale
##   --host | --join=IP  multiplayer                       --port=N       --profile=<name> save slot
##   --max=N             watchdog: fail and quit after N real seconds whatever happens (default 150)
##   --load_delay=N      pretend this machine loads N s slower
##   --human             let the real keyboard/mouse drive (off in dev runs so tests are repeatable)
## Bots may call Dev.shot("name"), Dev.finish(ok, "message").

var active := false
var _opts: Dictionary = {}
var _start := -1.0
var _shots: Array = []


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--dev":
			active = true
		elif a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_opts[kv[0]] = kv[1] if kv.size() > 1 else "1"


func opt(key: String, fallback: String = "") -> String: return _opts.get(key, fallback)
func has(key: String) -> bool: return _opts.has(key)


func boot() -> bool:
	if not active:
		return false
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if has("time"):
		Engine.time_scale = float(opt("time"))
	if has("credits"):
		Profile.data.credits = int(opt("credits"))
	for t in opt("shots").split(",", false):
		_shots.append(float(t))
	if has("scene"):
		get_tree().change_scene_to_file.call_deferred(opt("scene"))
		_begin.call_deferred()
	elif has("menu"):
		return false
	else:
		Events.world_ready.connect(_begin)
		if has("join"):
			Net.join(opt("join"), int(opt("port", str(Net.PORT))))
		else:
			if has("host"):
				var err := Net.host(int(opt("port", str(Net.PORT))))
				if err != OK:
					finish(false, "host failed: %s" % error_string(err))
			Game.start_world()
	return true


func _begin() -> void:
	_start = Time.get_ticks_msec() / 1000.0
	print("[dev] ready after %.1fs" % _start)
	if has("bot"):
		var bot: Node = (load(opt("bot")) as GDScript).new()
		bot.name = "Bot"
		get_tree().root.add_child(bot)


func _process(_d: float) -> void:
	# A run that lost its world, its host or its bot must never sit there holding a slot.
	if active and not has("human") and Time.get_ticks_msec() / 1000.0 > float(opt("max", "150")):
		print("[dev] FAIL watchdog: still running after %s s" % opt("max", "150"))
		get_tree().quit(1)
		return
	if _start < 0.0:
		return
	var t := Time.get_ticks_msec() / 1000.0 - _start
	while not _shots.is_empty() and t >= _shots[0]:
		var at: float = _shots.pop_front()
		shot("%05.1f" % at)
	if has("quit") and t >= float(opt("quit")) and _shots.is_empty():
		finish(true, "quit timer")


func shot(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var p := "%s_%s.png" % [opt("out", ProjectSettings.globalize_path("res://shots/shot")), tag]
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	get_viewport().get_texture().get_image().save_png(p)
	print("[dev] shot ", p, "  fps=", Engine.get_frames_per_second(), " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func finish(ok: bool, message: String = "") -> void:
	print("[dev] %s %s" % ["PASS" if ok else "FAIL", message])
	_start = -1.0
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit(0 if ok else 1)
