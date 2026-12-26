class_name Interactable
extends Node3D
## Anything you can press (or hold) F at: garages, heist terminals, race starts, relics, pads.
## PlayerController finds the nearest enabled one in range, shows its prompt and calls it.

signal used(player: PlayerController)
signal held(player: PlayerController, ratio: float)
signal hold_broken(player: PlayerController)

@export var prompt := "Interact"
@export var radius := 10.0
@export var hold_time := 0.0              ## 0 = tap
@export var max_speed := 6.0              ## vehicle must be slower than this
@export var for_ship := false
@export var for_car := true
@export var enabled := true


func _init() -> void:
	add_to_group(&"interactable")


static func make(p_prompt: String, p_radius: float, p_hold: float = 0.0, car: bool = true, ship: bool = false) -> Interactable:
	var i := Interactable.new()
	i.prompt = p_prompt; i.radius = p_radius; i.hold_time = p_hold; i.for_car = car; i.for_ship = ship
	return i


func usable_by(p: PlayerController) -> bool:
	if not enabled or p.vehicle == null:
		return false
	var flying := p.mode != PlayerController.Mode.DRIVING
	if (flying and not for_ship) or (not flying and not for_car):
		return false
	return global_position.distance_to(p.vehicle.global_position) <= radius and p.speed() <= max_speed
