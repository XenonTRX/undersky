class_name ShowCar
extends Node3D
## A car for looking at.

var id: StringName
var model: Node3D


func show_build(build: Dictionary) -> void:
	var want := StringName(build.id)
	if want != id:
		id = want
		if model: model.free()
		model = ModelLib.instance("res://assets/models/cars/%s.glb" % id)
		add_child(model)
	CarLook.apply(model, build.merged(CarPlate.mine())) # for sale or not, it is yours in the mirror
