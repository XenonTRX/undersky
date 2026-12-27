class_name RaceSite
extends Node3D
## Where a race starts when nobody is racing: an Interactable by the road and a glowing gate over it.

var spec: Dictionary
var spot: Interactable


func setup(s: Dictionary, isl: Island) -> void:
	spec = s
	name = "Race_" + String(s.slug)
	transform = Transform3D((s.lot as Transform3D).basis, (s.lot as Transform3D).origin - isl.position)
	var what: String = {&"circuit": "circuit", &"sprint": "sprint", &"drift": "drift trial", &"time": "time attack"}.get(s.kind, "race")
	if int(s.laps) > 1: what += ", %d laps" % s.laps
	var text := "%s: %s" % [s.name, what]
	if int(s.buy_in) > 0: text += "    buy-in %s" % UiKit.money(s.buy_in)
	text += "    win %s" % UiKit.money(s.prize)
	spot = Interactable.make(text, 16.0)
	spot.max_speed = 14.0
	spot.used.connect(func(_p: PlayerController) -> void: Races.start(spec.id))
	add_child(spot)
	# The gate glows in the colour of its tier, the sign says what waits behind it.
	var c: Color = [UiKit.GOOD, UiKit.COLD, UiKit.GOLD, UiKit.HOT][clampi(int(s.tier), 0, 3)]
	var g := RaceGates.Gate.new()
	g.put(Transform3D(Basis.IDENTITY, Vector3(0, 0, 3.6)), 7.2, c, 0.0); g.glow = 0.75   # around the arch the city builds there
	g.arrow.visible = false
	add_child(g)
	for back in 2:
		var l := Label3D.new()
		l.text = String(s.name).to_upper(); l.font = UiKit.font(&"title"); l.font_size = 150; l.pixel_size = 0.0085
		l.outline_size = 26; l.outline_modulate = Color(0.02, 0.01, 0.05); l.modulate = c.lerp(Color.WHITE, 0.55) * 1.6
		l.position = Vector3(0, 7.0, 3.6); l.rotation.y = PI * back
		l.visibility_range_end = 260.0; l.double_sided = false
		add_child(l)


func set_busy(on: bool) -> void:
	spot.enabled = not on
	visible = not on
