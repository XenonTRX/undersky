class_name LandingPad
extends Node3D
## A place to park the ship. Origin = touchdown point, -Z = ship's nose. Car rolls out behind (+Z).

var island_id: StringName
var index := 0
var occupied_by := 0 ## entity id of the parked ship, 0 if free
var color := Color("29e0ff")
const CAPTURE_RADIUS := 170.0
const CAPTURE_SPEED := 90.0
const BEAM_HEIGHT := 150.0

var _beam: MeshInstance3D


func _init() -> void:
	add_to_group(&"landing_pad")


## A column of light over free pads, to steer by from the air.
func _ready() -> void:
	_beam = MeshInstance3D.new()
	IslandKit.prepare()
	_beam.mesh = IslandKit.shapes[&"beam"]
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/island_searchlight.gdshader")
	m.set_shader_parameter(&"tint", Color(color, 0.5))
	_beam.material_override = m
	_beam.scale = Vector3(26.0, BEAM_HEIGHT, 26.0)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visibility_range_begin = 90.0
	add_child(_beam)


func _process(_d: float) -> void: _beam.visible = occupied_by == 0


func car_spawn() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.2, 24))
