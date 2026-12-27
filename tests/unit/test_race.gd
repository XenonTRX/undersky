extends Node
## Who beat whom.


func _racer(id: StringName, time: float, out := false) -> RaceHost.Entrant:
	var e := RaceHost.Entrant.new()
	if id != &"": e.card = {id = id}
	e.time = time; e.out = out
	return e


func test_beaten() -> Array:
	var bad := []
	var moss := _racer(&"moss", 80.0); var vesper := _racer(&"vesper", 95.0); var late := _racer(&"brindle", -1.0)
	for c: Array in [["second, ahead of Vesper", _racer(&"", 90.0), [&"vesper", &"brindle"]], ["behind Vesper", _racer(&"", 99.0), [&"brindle"]],
			["gave up", _racer(&"", -1.0, true), []], ["not home yet", _racer(&"", -1.0), []]]:
		var got := RaceHost.beaten(c[1], [moss, vesper, late, c[1]])
		if got != c[2]: bad.append("%s: beat %s, wanted %s" % [c[0], got, c[2]])
	return bad
