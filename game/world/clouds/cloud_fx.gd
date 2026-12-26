class_name CloudFx
## One-shot light and sparks for things that happen inside the clouds. Local and cosmetic.


static func burst(pos: Vector3, color: Color, size: float) -> void:
	if DisplayServer.get_name() == "headless" or Game.world == null:
		return
	var root := Game.world.fx_root
	var fl := SkyMeshes.flare_node(color, size, 5.0)
	root.add_child(fl)
	fl.global_position = pos
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = size * 5.0
	light.light_energy = 6.0
	light.shadow_enabled = false
	fl.add_child(light)
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = 22
	sparks.lifetime = 0.9
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.gravity = Vector3.DOWN * 9.0
	sparks.initial_velocity_min = size * 0.7
	sparks.initial_velocity_max = size * 2.4
	sparks.damping_min = size; sparks.damping_max = size * 1.8
	var q := BoxMesh.new(); q.size = Vector3.ONE * size * 0.022
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color * 3.0
	q.material = m
	sparks.mesh = q
	fl.add_child(sparks)
	sparks.emitting = true
	var tw := fl.create_tween()
	tw.tween_method(func(v: float) -> void:
		(fl.material_override as ShaderMaterial).set_shader_parameter(&"power", 5.0 * v * v)
		light.light_energy = 6.0 * v, 1.0, 0.0, 0.55)
	tw.tween_interval(0.6)
	tw.tween_callback(fl.queue_free)
	if SkyRig.current:
		var cam := fl.get_viewport().get_camera_3d()
		if cam:
			SkyRig.current.flash(color, clampf(size / maxf(cam.global_position.distance_to(pos), 1.0), 0.0, 0.7))


## Shakes the local camera by how close pos is; reach is where it stops being felt.
static func shake(pos: Vector3, amount: float, reach: float) -> void:
	if Game.player and Game.player.camera is ChaseCamera:
		var cam: ChaseCamera = Game.player.camera
		cam.shake(amount * clampf(1.0 - cam.global_position.distance_to(pos) / reach, 0.0, 1.0))
