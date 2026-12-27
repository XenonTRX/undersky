extends Node
## Real key events through the real input path: T and Tab choose targets, a dead target lets go, menus hide the HUD.
##   tools/run.sh --human --pos=2600,110,2600 --bot=res://tests/bots/hud_keys.gd

var bad: Array = []


func _ready() -> void:
	var hud: Hud = Game.world.find_children("*", "Hud", true, false)[0]
	var s := Game.player.ship
	var ids: Array = []
	for i in 3:
		ids.append(Entities.spawn(&"ship", {id = &"dart", faction = Tuning.FACTION_PIRATE, xform = Transform3D(Basis.IDENTITY, s.global_position - s.global_basis.z * (500.0 + 120.0 * i) + s.global_basis.x * (i - 1) * 160.0)}))
	await wait(0.5)
	await tap(&"target_nearest")
	var first := Game.player.target
	check(first != null, "T locked nothing")
	await tap(&"target_next")
	var second := Game.player.target
	check(second != null and second != first, "Tab did not move on")
	if second: Entities.despawn(second.entity_id)
	await wait(0.3)
	check(Game.player.target == null, "a gone target stayed locked")
	Game.in_menu = true
	await wait(0.1)
	check(not hud.visible, "HUD shows over a menu")
	Game.in_menu = false
	await wait(0.1)
	check(hud.visible, "HUD did not come back")
	Dev.finish(bad.is_empty(), "HUD input" if bad.is_empty() else "HUD input: " + ", ".join(bad))


func check(ok: bool, what: String) -> void:
	if not ok: bad.append(what)


func wait(t: float) -> void: await get_tree().create_timer(t).timeout


func tap(action: StringName) -> void:
	for down: bool in [true, false]:
		var e: InputEvent = InputMap.action_get_events(action)[0].duplicate()
		e.set(&"pressed", down)
		Input.parse_input_event(e)
		await get_tree().process_frame
	await wait(0.1)
