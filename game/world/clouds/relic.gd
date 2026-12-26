class_name Relic
extends Interactable
## The thing at a cloud's heart. Fly close, slow down, hold. Each player takes their own: it is only gone
## for whoever already has it.

const COLOR2 := {&"singer": Color(1.0, 0.62, 0.95), &"glasswind": Color(1.0, 0.92, 0.7), &"undertow": Color(0.35, 0.6, 1.0), &"stormseed": Color(0.75, 0.3, 1.0)}

var id: StringName
var cloud: DangerCloud
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _halo: MeshInstance3D
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _rings: Array[MeshInstance3D] = []
var _bits: MultiMeshInstance3D
var _t := 0.0
var _charge := 0.0
var _presence := 1.0


func setup(relic_id: StringName, home: DangerCloud) -> void:
	id = relic_id
	cloud = home
	name = "Relic_" + id
	prompt = "Take " + String(Db.RELICS[id].name)
	radius = 62.0
	hold_time = 2.4
	max_speed = 26.0
	for_ship = true
	for_car = false


func _ready() -> void:
	var c := DangerCloud.relic_color(id)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/sky/relic.gdshader")
	_mat.set_shader_parameter(&"noise_tex", load(SkyMeshes.NOISE))
	_mat.set_shader_parameter(&"color", c)
	_mat.set_shader_parameter(&"color2", COLOR2[id])
	_mat.set_shader_parameter(&"prism", 1.0 if id == &"glasswind" else 0.0)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = SkyMeshes.find("relics", id)
	_mesh.material_override = _mat
	_mesh.scale = Vector3.ONE * 1.6
	add_child(_mesh)
	_halo = SkyMeshes.flare_node(c, 46.0, 1.3)
	add_child(_halo)
	_light = OmniLight3D.new()
	_light.light_color = c
	_light.omni_range = 150.0
	_light.light_energy = 7.0
	_light.shadow_enabled = false
	add_child(_light)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.985; ring.outer_radius = 1.0; ring.rings = 72; ring.ring_segments = 5
	for i in 3:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = c
		var r := MeshInstance3D.new()
		r.mesh = ring
		r.material_override = m
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_rings.append(r)
	# Crumbs of rock that orbit it, some of them falling the wrong way.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = SkyMeshes.find("islets", "rock_0")
	mm.instance_count = 26
	for i in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(17.0, 44.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 2.6)), Vector3(cos(a) * d, rng.randfn() * 7.0, sin(a) * d)))
		mm.set_instance_custom_data(i, Color(rng.randf(), 1.0, 0.0))
	var rock := SkyMeshes.rock_material()
	rock.set_shader_parameter(&"glow_a", c)
	_bits = SkyMeshes.multi("Crumbs", mm, rock)
	add_child(_bits)
	_hum = Sfx.attach_loop(&"relic_hum", self, 2.0)
	_hum.max_distance = 620.0
	used.connect(_on_used)
	held.connect(func(_p: PlayerController, ratio: float) -> void: _charge = ratio)
	hold_broken.connect(func(_p: PlayerController) -> void: _charge = 0.0)
	Events.relic_found.connect(func(_id: StringName) -> void: refresh())
	Events.loadout_changed.connect(refresh)
	refresh()


func owned() -> bool: return id in Profile.data.relics


func refresh() -> void:
	enabled = not owned()


func _on_used(_p: PlayerController) -> void:
	if owned():
		return
	_charge = 0.0
	CloudFx.burst(global_position, DangerCloud.relic_color(id), 60.0)
	CloudFx.shake(global_position, 0.5, 300.0)
	Sfx.play_at(&"notify_good", global_position)
	Profile.add_relic(id)


func _process(delta: float) -> void:
	_t += delta
	_presence = move_toward(_presence, 1.0 if enabled else 0.0, delta * 1.6)
	visible = _presence > 0.001
	cloud.mat.set_shader_parameter(&"heart_glow", lerpf(0.12, 1.0 + 0.8 * _charge, _presence))
	_hum.volume_db = linear_to_db(maxf(_presence * (0.7 + _charge), 0.0001))
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(global_position) > 1500.0:
		return # nobody can see any of this from outside
	var k := _presence * (1.0 + 1.4 * _charge)
	var breath := 0.85 + 0.15 * sin(_t * 1.3)
	_mesh.scale = Vector3.ONE * 1.6 * maxf(_presence, 0.01) * (1.0 - 0.25 * _charge)
	_mesh.rotation = Vector3(sin(_t * 0.31) * 0.25, _t * (0.35 + _charge * 3.0), cos(_t * 0.27) * 0.2)
	_mesh.position.y = sin(_t * 0.8) * 1.4
	_mat.set_shader_parameter(&"power", 2.2 * k * breath)
	var hm: ShaderMaterial = _halo.material_override
	hm.set_shader_parameter(&"power", 0.85 * k * breath)
	hm.set_shader_parameter(&"extinction", 0.0030)
	_light.light_energy = 7.0 * k * breath
	_bits.rotation.y = -_t * (0.10 + _charge * 0.9)
	_bits.scale = Vector3.ONE * lerpf(1.0, 0.45, _charge)
	for i in _rings.size():
		# Rings of sound leaving it; they reverse and fall in while you take it.
		var f := fposmod((_t * 0.16 if _charge <= 0.0 else -_t * 0.9) + i / 3.0, 1.0)
		var r := _rings[i]
		r.scale = Vector3.ONE * lerpf(8.0, 62.0, f)
		r.rotation = Vector3(0.35 * sin(_t * 0.2 + i), 0, 0.35 * cos(_t * 0.17 + i * 2.0))
		(r.material_override as StandardMaterial3D).albedo_color = DangerCloud.relic_color(id) * (sin(f * PI) * 0.55 * k)
