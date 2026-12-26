class_name LandingPad
extends Node3D
## A place to park the ship. Origin = touchdown point, -Z = ship's nose. Car rolls out behind (+Z).

var island_id: StringName
var index := 0
var occupied_by := 0 ## entity id of the parked ship, 0 if free
const CAPTURE_RADIUS := 170.0
const CAPTURE_SPEED := 90.0


func _init() -> void:
	add_to_group(&"landing_pad")


func car_spawn() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.2, 24))
