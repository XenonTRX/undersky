extends Node
## Life in the sky: where trouble waits, how groups are made up, and what is said about it.


func test_where_pirates_are() -> Array:
	var bad := []
	var tumbledown := Ambushes.lawless(Db.ISLANDS[&"tumbledown"].pos + Vector3(1200, 0, 0))
	var halcyon := Ambushes.lawless(Db.ISLANDS[&"halcyon"].pos + Vector3(900, 0, 0))
	if tumbledown < 0.9: bad.append("Tumbledown is too safe: %.2f" % tumbledown)
	if halcyon > 0.35: bad.append("Halcyon is too dangerous: %.2f" % halcyon)
	for id: StringName in Db.CLOUDS:
		var c: Dictionary = Db.CLOUDS[id]
		var near := Ambushes.lawless(c.pos + Vector3.UP * (float(c.radius) + 100.0))
		if near < 0.85: bad.append("nobody waits outside %s: %.2f" % [id, near])
	return bad


func test_wingmen_have_room() -> Array:
	var bad := []
	for a in 8:
		for b in a:
			var d := AirSquad.slot(a, 14.0).distance_to(AirSquad.slot(b, 14.0))
			if a > 0 and b > 0 and d < 14.0: bad.append("slots %d and %d are %.0f m apart" % [a, b, d])
	return bad


func test_law_answers_in_proportion() -> Array:
	var bad := []
	for l in range(1, LawWing.WAVE.size()):
		if LawWing.WAVE[l] <= LawWing.WAVE[l - 1]: bad.append("heat %d sends no more than heat %d" % [l, l - 1])
		if LawWing.RESERVE[l] < LawWing.RESERVE[l - 1] or LawWing.SKILL[l] <= LawWing.SKILL[l - 1] or LawWing.CHASE[l] <= LawWing.CHASE[l - 1]: bad.append("heat %d is softer than heat %d" % [l, l - 1])
	return bad


func test_lines_are_sayable() -> Array:
	var bad := []
	var code := ""
	for f in DirAccess.get_files_at("res://game/ai"):
		if f.ends_with(".gd"): code += FileAccess.get_file_as_string("res://game/ai/" + f)
	for key: StringName in AirChatter.LINES:
		var e: Dictionary = AirChatter.LINES[key]
		if code.count("&\"%s\"" % key) < 2: bad.append("%s is never said" % key)
		if float(e.cool) < 10.0: bad.append("%s would be nagging" % key)
		for l: Array in e.lines:
			if not Db.CHARACTERS.has(StringName(l[0])): bad.append("who is %s?" % l[0])
			if (l[1] as String).length() > 90: bad.append("too long to read in a fight: " + l[1])
			if not l[2] in ["neutral", "happy", "worried", "angry"]: bad.append("mood %s" % l[2])
	return bad
