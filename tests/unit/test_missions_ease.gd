extends Node
## Fights shrink for a lone pilot and after repeated setbacks, and never below one.


func test_counts() -> Array:
	var bad := []
	for c: Array in [[3, 2, 0, 3], [3, 1, 0, 2], [2, 1, 0, 2], [5, 4, 0, 5], [5, 1, 4, 2], [3, 1, 4, 1], [1, 1, 4, 1]]:
		var got := MissionRun.eased_count(c[0], c[1], c[2])
		if got != c[3]: bad.append("%d enemies, crew %d, mercy %d gives %d, wanted %d" % [c[0], c[1], c[2], got, c[3]])
	for c: Array in [[4.0, 2, 0, 4.0], [4.0, 1, 0, 3.1], [4.0, 1, 4, 1.84], [1.0, 1, 4, 1.0]]:
		var got := MissionRun.eased_hull(c[0], c[1], c[2])
		if not is_equal_approx(got, c[3]): bad.append("hull %s, crew %d, mercy %d gives %s, wanted %s" % [c[0], c[1], c[2], got, c[3]])
	return bad


## Patrols that come with Heat stay out of a fight the job already filled with Lancers, and only that one.
func test_law_fights() -> Array:
	var bad := []
	for c: Array in [["law picket", {do = "kill", waves = [[{ship = &"dart", faction = &"pirate"}], [{ship = &"lancer", faction = &"law"}]]}, true],
			["pirates", {do = "kill", waves = [[{ship = &"dart", faction = &"pirate"}]]}, false], ["guarded freighter", {do = "convoy", spec = {escorts = 2}}, true], ["lone freighter", {do = "convoy", spec = {}}, false], ["escape", {do = "escape", far = 3000.0}, false], ["last run", {do = "fly", patrols = false}, true], ["nothing", {}, false]]:
		if MissionRun.brings_law(c[1]) != c[2]: bad.append("%s: %s, wanted %s" % [c[0], not c[2], c[2]])
	return bad


func test_heat_is_a_level_not_a_sum() -> Array:
	var bad := []
	for c: Array in [[2.0, 0.0, 2.0], [2.0, 1.5, 0.5], [2.0, 4.0, 0.25], [0.0, 3.0, 0.0]]:
		var got := MissionRun.heat_due(c[0], c[1])
		if not is_equal_approx(got, c[2]): bad.append("wants %s at heat %s: adds %s, wanted %s" % [c[0], c[1], got, c[2]])
	return bad
