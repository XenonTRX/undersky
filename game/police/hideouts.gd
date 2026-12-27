class_name Hideouts
extends Node
## Places to disappear. Every peer has the same prompts; the host decides whether anybody saw you drive in.

var spots: Array[Interactable] = []


func _ready() -> void:
	name = "Hideouts"
	for isl: Island in Game.world.islands.values():
		for t: Transform3D in isl.places(&"hideout"):
			var i := Interactable.make("Go dark", 11.0, 1.2)
			i.max_speed = 2.0
			i.used.connect(func(_p: PlayerController) -> void: Heat.to_host(&"hide"))
			add_child(i)
			i.global_position = t.origin
			i.enabled = false
			spots.append(i)
	Events.pursuit_state_changed.connect(func(s: int) -> void:
		for i in spots: i.enabled = s != Heat.State.CLEAR)
