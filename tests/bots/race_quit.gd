extends Node
## Leaves while the race routes are still being worked out on their threads. The engine must survive that:
## run a dozen at once with different --after=<frames past world ready>, and check the exit codes.
##   HEADLESS=1 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/race_quit.gd --after=1 [--again: leave for the title screen and come back first, same way]

var frames := -1
var again := Dev.has("again")


func _ready() -> void:
	Events.world_ready.connect(func() -> void: frames = 0)
	if Game.world and is_instance_valid(Game.world) and Races._books.size() > 0: frames = 0


func _process(_d: float) -> void:
	if frames < 0: return
	frames += 1
	if frames <= int(Dev.opt("after", "1")): return
	if again:
		again = false; frames = -1
		Game.to_menu()
		get_tree().create_timer(0.3).timeout.connect(Game.start_world)
		return
	set_process(false)
	var left := 0
	for b: Dictionary in Races._books.values():
		if not b.done and not WorkerThreadPool.is_task_completed(b.job): left += 1
	Dev.finish(true, "left with %d of %d route jobs unfinished" % [left, Races._books.size()])
