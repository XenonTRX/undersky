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
	var mat := SkyMeshes.rock_material()
	mat.set_shader_parameter(&"glow_a", Color("ffb04a")); mat.set_shader_parameter(&"glow_b", Color("ff7a5c")) # its own light, not the lanes' teal
	mat.set_shader_parameter(&"top_col", Color("7d6a4e")); mat.set_shader_parameter(&"rock_col", Color("5a4358"))
	mat.set_shader_parameter(&"glow_power", 3.2)
	mat.set_shader_parameter(&"instanced", 0.0) # left on, a single mesh gets no glow at all
	rock.material_override = mat
	if rock.mesh:
		var s := rock.mesh.get_aabb().size
		rock.scale = Vector3(420.0 / s.x, 300.0 / s.y, 360.0 / s.z)
		rock.position.y = -rock.mesh.get_aabb().end.y * rock.scale.y
	add_child(rock)
	# A town small enough to count, stepping up to the lamp: dark gables, and a window or two lit in each.
	var g := RandomNumberGenerator.new(); g.seed = 7
	var wall := _paint(Color("c9a98f"), 0.0)
	var walls := BoxMesh.new(); walls.material = wall
	var roof := PrismMesh.new(); roof.material = _paint(Color("a8483c"), 0.0)
	var pane := BoxMesh.new(); pane.material = _paint(Color("ffb45e"), 3.5)
	var at := [[], [], []]
	for i in HOUSES:
		var ring := sqrt((i + 0.5) / HOUSES)
		var a := i * 2.39996 + g.randf_range(-0.2, 0.2) # sunflower spacing, so no two share a wall
		var size := Vector3(g.randf_range(15, 20), g.randf_range(13, 21), g.randf_range(15, 21))
		var t := Transform3D(Basis(Vector3.UP, a + PI * 0.5), Vector3(cos(a) * ring * 150.0, (1.0 - ring) * 44.0, sin(a) * ring * 130.0))
		at[0].append(t * Transform3D(Basis.from_scale(size + Vector3.UP * 36.0), Vector3(0, size.y * 0.5 - 18.0, 0)))
		at[1].append(t * Transform3D(Basis.from_scale(Vector3(size.x * 1.15, size.y * 0.6, size.z * 1.1)), Vector3(0, size.y * 1.3, 0)))
		for side: float in [-1.0, 1.0]:
			for k in g.randi_range(1, 2):
				at[2].append(t * Transform3D(Basis.from_scale(Vector3(3.6, 4.4, size.z + 0.6)), Vector3(side * size.x * 0.25, size.y * (0.35 + 0.35 * k) - 1.5, 0)))
	_many(walls, at[0]); _many(roof, at[1]); _many(pane, at[2])
	_solid(rock, at[0])
	# Cooper's Steps: a post on the top of the hill with a light on it.
	var post := CylinderMesh.new(); post.top_radius = 2.2; post.bottom_radius = 4.0; post.height = 60.0; post.material = wall
	_many(post, [Transform3D(Basis(), Vector3(0, 52, 0))])
	var flame := SphereMesh.new(); flame.radius = 5.0; flame.height = 13.0; flame.material = _paint(Color("ffd89a"), 4.0)
	_many(flame, [Transform3D(Basis(), Vector3(0, 88, 0))])
	var flare := SkyMeshes.flare_node(Color("ffc27a"), 60.0, 1.6)
	flare.position.y = 88.0
	add_child(flare)
	_lamp = MissionScene.beam(Color("ffcf8a"), 520.0, 5.0) # the lamp on Cooper's Steps
	add_child(_lamp)
	_lamp.position.y = 90.0


## Something to bump into: the rock as it is drawn, and a block for every house.
func _solid(rock: MeshInstance3D, houses: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"; body.collision_layer = Tuning.LAYER_WORLD; body.collision_mask = 0
	if rock.mesh:
		var faces := rock.transform * rock.mesh.get_faces()
		var land := ConcavePolygonShape3D.new(); land.backface_collision = true; land.set_faces(faces)
		var cs := CollisionShape3D.new(); cs.shape = land
		body.add_child(cs)
	for t: Transform3D in houses:
		var box := BoxShape3D.new(); box.size = t.basis.get_scale()
		var cs := CollisionShape3D.new(); cs.shape = box
		cs.transform = Transform3D(t.basis.orthonormalized(), t.origin)
		body.add_child(cs)
	add_child(body)


static func _paint(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = 0.9
	if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m


func _many(mesh: Mesh, at: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)


func _process(delta: float) -> void:
	_shown = lerpf(_shown, maxf(risen(), 0.0), 1.0 - exp(-0.12 * delta))
	position = HOME + Vector3.DOWN * (DEPTH - _shown)
