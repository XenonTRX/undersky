extends Node
## Every city model side by side under the island shader, to judge materials and scale.
## tools/run.sh --scene=res://tests/bots/empty.tscn --bot=res://tests/bots/city_lineup.gd --out=/tmp/x

const ROWS := [["tower_a", "tower_b", "tower_c", "midrise_a", "midrise_b", "midrise_c", "factory_a", "crane", "bridge_pylon"],
	["garage_building", "police_station", "vault_building", "warehouse_a", "warehouse_b", "fortress_wall", "fortress_tower", "silo", "gantry", "radar_dish", "tunnel_arch"],
	["lowrise_a", "lowrise_b", "shop_a", "shop_b", "stilt_house", "billboard_a", "billboard_b", "neon_sign_a", "neon_sign_b", "neon_sign_c", "scrap_pile", "container", "rock_a", "rock_b", "tree_a", "tree_b", "street_lamp", "traffic_light", "terminal_kiosk", "barrier", "bench", "crate", "cone"]]


func _ready() -> void: _run.call_deferred()


func _run() -> void:
	IslandKit.prepare()
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.03, 0.03, 0.07)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.4, 0.42, 0.6); env.environment.ambient_light_energy = 0.6; env.environment.glow_enabled = true
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 2.6, 0); sun.light_energy = 0.5; add_child(sun)
	var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/island_model.gdshader"); m.set_shader_parameter(&"noise_map", IslandKit.noise)
	for a: StringName in IslandKit.atlases: m.set_shader_parameter(a, IslandKit.atlases[a])
	var cam := Camera3D.new(); add_child(cam); cam.make_current(); cam.fov = 40.0
	for r in ROWS.size():
		var x := 0.0; var tall := 0.0; var base := r * 1000.0
		for n: String in ROWS[r]:
			var p: Dictionary = IslandKit.pieces[StringName(n)]; var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = p.mesh; mm.instance_count = 1
			x -= p.size.x * 0.5 + 1.0 # fronts face -Z, so left to right on screen is +X to -X
			mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(x, 0, base) - p.offset)); mm.set_instance_color(0, p.tint); mm.set_instance_custom_data(0, Color(0.3, 1.0, 0.15, 0.5))
			x -= p.size.x * 0.5 + 1.0; tall = maxf(tall, p.size.y)
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi)
		var parts := 2 if r < 2 else 3
		for q in parts:
			var w := absf(x) / parts; var c := Vector3(-w * (q + 0.5), 0, base); var d := maxf(w / 1.29, tall / 0.6)
			cam.position = c + Vector3(-w * 0.12, tall * 0.55, -d); cam.look_at(c + Vector3.UP * tall * 0.42)
			for i in 6: await get_tree().process_frame
			await Dev.shot("row%d_%d" % [r, q])
	Dev.finish(true)
