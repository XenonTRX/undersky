class_name SkyMeshes
## Shared bits for things that float: finding a mesh inside a .glb, and the materials they use.

const NOISE := "res://assets/textures/sky/sea_noise.png"


static func find(file: String, node: String) -> Mesh:
	var path := "res://assets/models/sky/%s.glb" % file
	if ResourceLoader.exists(path):
		var root := (load(path) as PackedScene).instantiate()
		for mi in ModelLib.meshes(root):
			if String(mi.name) == node:
				var m := mi.mesh
				root.free()
				return m
		root.free()
	push_warning("Missing sky mesh %s/%s" % [file, node])
	return BoxMesh.new()


static func quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	return q


static func rock_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/sky/sky_rock.gdshader")
	m.set_shader_parameter(&"noise_tex", load(NOISE))
	return m


static func flare(color: Color, size: float, power: float, instanced: bool = true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/sky/flare.gdshader")
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"size", size)
	m.set_shader_parameter(&"power", power)
	m.set_shader_parameter(&"instanced", instanced)
	return m


static func flare_node(color: Color, size: float, power: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = quad()
	mi.material_override = flare(color, size, power, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = size * 2.0 + 40.0
	return mi


static func multi(node_name: String, mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return mi


## A MultiMesh drawn around the camera by its shader: never culled.
static func everywhere(mi: MultiMeshInstance3D) -> MultiMeshInstance3D:
	mi.custom_aabb = AABB(Vector3.ONE * -40000.0, Vector3.ONE * 80000.0)
	return mi
