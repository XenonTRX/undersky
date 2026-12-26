class_name LowCandle
extends Node3D
## The seventh island. Sunk before the story starts, found at the end of it, and lifted a little by every contract after.
## How far it has come is personal, like money: Profile.data.flags.low_candle, metres risen.

const HOME := Vector3(2500, 90, 1700)   ## where it used to hang, and will again
const DEPTH := 640.0                    ## m below that when it is found
const HOUSES := 46

static var current: LowCandle
var _shown := -1.0
var _lamp: MeshInstance3D


static func risen() -> float: return float(Profile.data.flags.get("low_candle", -1.0))


static func raise(metres: float) -> void:
	if risen() >= 0.0:
		Profile.data.flags.low_candle = minf(risen() + metres, DEPTH)


## Puts it in the sky once the last job is done, and moves it to where it has got to.
static func update() -> void:
	if int(Profile.data.story) < Story.count() or Game.world == null: return
	if risen() < 0.0: Profile.data.flags.low_candle = 0.0
	if not is_instance_valid(current):
		current = LowCandle.new()
		current.name = "LowCandle"
		Game.world.add_child(current)


func _ready() -> void:
	_shown = risen()
	position = HOME + Vector3.DOWN * (DEPTH - _shown)
	var rock := MeshInstance3D.new()
	rock.mesh = SkyMeshes.find("islets", "rock_0")
	rock.material_override = SkyMeshes.rock_material()
	if rock.mesh:
		var s := rock.mesh.get_aabb().size
		rock.scale = Vector3(420.0 / s.x, 300.0 / s.y, 360.0 / s.z)
		rock.position.y = -rock.mesh.get_aabb().end.y * rock.scale.y
	add_child(rock)
	# A town of lit windows, small enough to count.
	var g := RandomNumberGenerator.new(); g.seed = 7
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new(); box.size = Vector3.ONE
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("20141c"); lit.emission_enabled = true; lit.emission = Color("ffb45e"); lit.emission_energy_multiplier = 1.4
	box.material = lit
	mm.mesh = box; mm.instance_count = HOUSES
	for i in HOUSES:
		var a := g.randf() * TAU; var r := sqrt(g.randf()) * 120.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3(g.randf_range(5, 10), g.randf_range(6, 16), g.randf_range(5, 10))), Vector3(cos(a) * r, -2.0, sin(a) * r)))
	var town := MultiMeshInstance3D.new()
	town.multimesh = mm
	add_child(town)
	_lamp = MissionScene.beam(Color("ffcf8a"), 520.0, 5.0) # the lamp on Cooper's Steps
	add_child(_lamp)
	_lamp.position.y = 10.0


func _process(delta: float) -> void:
	_shown = lerpf(_shown, maxf(risen(), 0.0), 1.0 - exp(-0.12 * delta))
	position = HOME + Vector3.DOWN * (DEPTH - _shown)
