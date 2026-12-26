extends SceneTree
## Runs every test_* method in tests/unit/test_*.gd. A test fails by returning a non-empty String
## (or an Array of them). Tests may be coroutines. Autoloads are available.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var passed := 0
	var failed := 0
	for f in DirAccess.get_files_at("res://tests/unit"):
		if not (f.begins_with("test_") and f.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/unit/" + f)
		if script == null or not script.can_instantiate():
			failed += 1
			print("[test] FAIL %s does not compile" % f)
			continue
		var o: Variant = script.new()
		if o is Node:
			root.add_child(o)
		for m: Dictionary in script.get_script_method_list():
			if not String(m.name).begins_with("test_"):
				continue
			var r: Variant = await o.call(m.name)
			var msgs: Array = r if r is Array else ([] if r == null or str(r) == "" else [r])
			if msgs.is_empty():
				passed += 1
			else:
				failed += 1
				print("[test] FAIL %s.%s: %s" % [f.get_basename(), m.name, "; ".join(msgs.map(str))])
		if o is Node:
			o.queue_free()
	print("[test] %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
