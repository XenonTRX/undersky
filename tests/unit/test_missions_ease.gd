extends Node
## Fights shrink for a lone pilot and after repeated setbacks, and never below one.


func test_counts() -> Array:
	var bad := []
	for c: Array in [[3, 2, 0, 3], [3, 1, 0, 2], [2, 1, 0, 2], [5, 4, 0, 5], [5, 1, 4, 2], [3, 1, 4, 1], [1, 1, 4, 1]]:
		var got := MissionRun.eased_count(c[0], c[1], c[2])
		if got != c[3]: bad.append("%d enemies, crew %d, mercy %d gives %d, wanted %d" % [c[0], c[1], c[2], got, c[3]])
	return bad
