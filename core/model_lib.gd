class_name ModelLib
## Loads Blender-made models with a visible fallback so gameplay never waits for art.
## Naming contract for every vehicle .glb is in docs/ARCHITECTURE.md ("Model contract").

static func instance(path: String, fallback_size: Vector3 = Vector3(2, 1.2, 4), color: Color = Color.MAGENTA) -> Node3D:
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var root := Node3D.new()
	root.set_meta(&"fallback", true)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var bm := BoxMesh.new()
	bm.size = fallback_size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.resource_name = "Paint"
	bm.material = m
	mi.mesh = bm
	root.add_child(mi)
	return root


## Every MeshInstance3D under root, for material overrides.
static func meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		out.append_array(meshes(c))
	return out


## Overrides every surface whose material is named mat_name (e.g. "Paint").
static func set_material(root: Node, mat_name: String, mat: Material) -> void:
	for mi in meshes(root):
		for s in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m := mi.mesh.surface_get_material(s)
			if m and (m.resource_name == mat_name or m.resource_name.begins_with(mat_name + ".")):
				mi.set_surface_override_material(s, mat)


## Shows only variant i of a kit slot: nodes named <slot>_0, <slot>_1, ...
static func set_variant(root: Node, slot: String, i: int) -> void:
	for n in 8:
		var node := root.find_child("%s_%d" % [slot, n], true, false) as Node3D
		if node:
			node.visible = n == i


## Local transforms (relative to root) of marker nodes whose name starts with prefix, sorted by name.
static func markers(root: Node3D, prefix: String) -> Array[Transform3D]:
	var found: Array = []
	_find(root, prefix, found)
	found.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	var out: Array[Transform3D] = []
	for n: Node3D in found:
		var t := n.transform
		var p := n.get_parent()
		while p and p != root and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		out.append(t)
	return out


static func _find(n: Node, prefix: String, out: Array) -> void:
	if n is Node3D and String(n.name).begins_with(prefix):
		out.append(n)
	for c in n.get_children():
		_find(c, prefix, out)
