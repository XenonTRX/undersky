class_name Shockwave
extends MeshInstance3D
## Gadget flash: an expanding shell (EMP, jammer) or a wedge racing forward (ram). Purely visual, frees itself.


static func burst(c: Car, pos: Vector3, radius: float, color: Color, time: float) -> void:
	var m := SphereMesh.new(); m.radius = 1.0; m.height = 2.0; m.radial_segments = 40; m.rings = 20
	_spawn(c, m, Transform3D(Basis.from_scale(Vector3.ONE * 0.5), pos), Transform3D(Basis.from_scale(Vector3(radius, radius * 0.55, radius)), pos), color, time, 0.0)


static func cone(c: Car, pos: Vector3, dir: Vector3, reach: float, color: Color) -> void:
	var m := CylinderMesh.new(); m.top_radius = 0.9; m.bottom_radius = 1.15; m.height = 0.5; m.cap_top = false; m.cap_bottom = false; m.radial_segments = 36
	var b := Basis.looking_at(dir) * Basis(Vector3.RIGHT, -PI / 2.0)
	for i in 3:
		_spawn(c, m, Transform3D(b.scaled_local(Vector3(0.9, 1.0, 0.7)), pos), Transform3D(b.scaled_local(Vector3(4.6, 5.0, 2.8)), pos + dir * reach), color, 0.34 + i * 0.09, 1.0)


static func _spawn(c: Car, m: Mesh, from: Transform3D, to: Transform3D, color: Color, time: float, flat: float) -> void:
	var s := Shockwave.new()
	s.mesh = m
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/car/shockwave.gdshader")
	mat.set_shader_parameter(&"color", color)
	mat.set_shader_parameter(&"ring", flat)
	s.material_override = mat
	c.get_parent().add_child(s)
	s.global_transform = from
	var light := OmniLight3D.new()
	light.light_color = color; light.omni_range = 16.0; light.light_energy = 6.0
	c.get_parent().add_child(light)
	light.global_position = from.origin + Vector3.UP
	var tw := s.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void:
		var e := 1.0 - pow(1.0 - k, 3.0)
		s.global_transform = from.interpolate_with(to, e)
		mat.set_shader_parameter(&"fade", 1.0 - k)
		light.light_energy = 6.0 * (1.0 - k), 0.0, 1.0, time)
	tw.chain().tween_callback(func() -> void: light.queue_free(); s.queue_free())
