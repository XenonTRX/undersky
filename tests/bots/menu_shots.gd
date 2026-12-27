extends Node
## Walks the menus and photographs every screen. --screens=home,settings limits it. Run on the title with
## --scene=res://ui/menus/main_menu.tscn, in the world for the pause, garage, hangar, jobs and map screens, or on
## --scene=res://tests/bots/empty.tscn for the shops alone, which starts in a second. --sections=paint,rims picks sections.

var stack: MenuStack


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _wait(0.6)
	var menu := get_tree().current_scene
	if menu is MainMenu: await _title(menu)
	elif menu.name == &"Empty": await _shops(menu)
	Dev.finish(true, "menu shots")


func _want(n: String) -> bool:
	var only := Dev.opt("screens")
	return only == "" or n in only.split(",")


func _wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout


func _snap(n: String, wait: float = 0.5) -> void:
	await _wait(wait)
	await Dev.shot(n)


func _title(menu: MainMenu) -> void:
	stack = menu.stack
	if _want("home"): await _snap("home", 1.0)
	for pair: Array in [["host", HostScreen], ["join", JoinScreen], ["callsign", CallsignScreen], ["settings", SettingsScreen], ["controls", ControlsScreen]]:
		if not _want(pair[0]): continue
		var s: MenuScreen = pair[1].new()
		stack.push(s)
		if s is JoinScreen: (s as JoinScreen).dial("no such host")
		await _snap(pair[0])
		if s is SettingsScreen or s is ControlsScreen: # every section, not only the first
			for sec: Array in s.sections().slice(1):
				s.open(sec[0])
				await _snap("%s_%s" % [pair[0], sec[0]])
		stack.back()
		if stack.top() == s: stack.back()
	if _want("ask"):
		stack.back()
		await _snap("ask")
		stack.back()
	if _want("loading"):
		var l := LoadingScreen.ensure(get_tree())
		await _wait(0.1)
		for i in 5:
			Events.world_loading.emit(i / 6.0, "Raising %s" % Db.ISLANDS.values()[i].name)
			await _wait(0.35)
		await _snap("loading", 0.6)
		l.queue_free()


func _shops(root: Node) -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	stack = MenuStack.new()
	layer.add_child(stack)
	if Dev.has("build"): Profile.edit_car(func(b: Dictionary) -> void: b.merge(str_to_var(Dev.opt("build")), true))
	for pair: Array in [["garage", &"garage_car"], ["hangar", &"hangar"]]:
		if not _want(pair[0]): continue
		var s := MenuHost.make_screen(pair[1], {}) as RailScreen
		if s == null: continue
		stack.push(s, {island = &"halcyon"})
		await _wait(0.6)
		for id: StringName in s._ids:
			if Dev.has("sections") and not String(id) in Dev.opt("sections").split(","): continue
			s.open(id)
			s.rail[s._ids.find(id)].grab_focus()
			if Dev.has("each"):          # one picture per row
				var all := s.rows.get_children().filter(func(c: Node) -> bool: return c is SlabButton)
				for k in all.size():
					all[k].grab_focus()
					await _snap("%s_%s_%d" % [pair[0], id, k], float(Dev.opt("settle", "0.9")))
				continue
			if Dev.has("row"):
				var n := int(Dev.opt("row"))
				var f := s.rows.get_children().filter(func(c: Node) -> bool: return c is SlabButton)
				if n < f.size(): f[n].grab_focus()
				if Dev.has("press"): f[n].press()
				if Dev.has("then"):
					f = s.rows.get_children().filter(func(c: Node) -> bool: return c is SlabButton)
					f[int(Dev.opt("then"))].grab_focus()
			await _snap("%s_%s" % [pair[0], id], float(Dev.opt("settle", "1.1")))
		stack.clear()
		await _wait(0.2)
