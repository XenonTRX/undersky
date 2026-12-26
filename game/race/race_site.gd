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


func set_busy(on: bool) -> void:
	spot.enabled = not on
	visible = not on
