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
	await wait(0.6)
	var third := Game.player.target
	check(third != null and third != second, "nothing took the place of a gone target")
	# a bystander the job locked gives way to an enemy; one the pilot picked does not
	var ferry: Ship = Entities.spawn(&"ship", {id = &"hulk", faction = Tuning.FACTION_CIVIL, xform = Transform3D(Basis.IDENTITY, Game.player.ship.global_position + Vector3(0, 60, -500))})
	await wait(0.4)
	hud.radar.by_hand = null
	Game.player.set_target(ferry)
	await wait(0.8)
	check(Game.player.target != ferry and Game.player.target != null, "a bystander kept the lock in a fight")
	hud.radar._pick(Game.player, ferry)
	await wait(0.8)
	check(Game.player.target == ferry, "what the pilot picked was swapped")
	hud.radar._pick(Game.player, third)
	await get_tree().physics_frame
	var list := hud.radar.rows()
	for i in list.size():
		if list[i].node == third: continue
		var k := InputEventKey.new(); k.physical_keycode = (KEY_1 + i) as Key; k.pressed = true
		var want := list[i].node
		Input.parse_input_event(k)
		await wait(0.1)
		check(Game.player.target == want, "key %d did not lock line %d" % [i + 1, i + 1])
		break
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
