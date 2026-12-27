class_name MenuBackdrop
extends Node3D
## Behind the main menu: your own ship parked on a lonely rock above the cloud sea, camera drifting.

const AT := Vector3(300, -520, -300)         ## low enough for the cloud sea to fill the view
const VIEW_YAW := 62.0                       ## puts the sun low on the right, behind the ship's shoulder
var ship: ShowShip
var cam: Camera3D
var _t := 0.0
var _look := Vector3.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child((preload("res://game/world/sky/sky_rig.gd") as GDScript).new())
	add_child((preload("res://game/world/sky/islets.gd") as GDScript).new())
	var base := Node3D.new()
	base.position = AT
	base.rotation.y = deg_to_rad(VIEW_YAW)
	add_child(base)
	_rock(base, Vector3(0, -31, 0), 34.0, 0, 0.4)
	_rock(base, Vector3(-150, -70, -260), 34.0, 2, 1.9)
	_rock(base, Vector3(250, 30, -520), 40.0, 3, 0.2)
	var pad := ModelLib.instance("res://assets/models/city/pad_deck.glb", Vector3(30, 1, 30), Color(0.1, 0.1, 0.13))
	base.add_child(pad)
	var top := 0.0
	for mi in ModelLib.meshes(pad):
		top = maxf(top, (mi.transform * mi.get_aabb()).end.y)
	ModelLib.set_material(pad, "Neon", CarLook.glow(UiKit.HOT, 4.0))
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.10, 0.09, 0.13); wet.roughness = 0.42; wet.metallic = 0.0; wet.metallic_specular = 0.20   # the sun is low and straight ahead
	ModelLib.set_material(pad, "Wall", wet)
	ModelLib.set_material(pad, "LampGlow", CarLook.glow(Color("ffc98a"), 4.0))
	ship = ShowShip.new()
	base.add_child(ship)
	ship.show_build(Profile.ship_build())
	ship.position.y = 0.3
	ship.rotation.y = deg_to_rad(146.0)
	for l: Array in [[Vector3(-9, 4.0, 9), UiKit.HOT, 5.0, 22.0], [Vector3(10, 3.0, 6), UiKit.COLD, 3.2, 20.0], [Vector3(0, 9, 14), Color("ffd9b0"), 2.4, 30.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]; o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.omni_attenuation = 1.3
		base.add_child(o)
	cam = Camera3D.new()
	cam.fov = 38.0; cam.far = 30000.0
	add_child(cam)
	cam.make_current()
	Events.loadout_changed.connect(func() -> void: ship.show_build(Profile.ship_build()))
	_process(0.0)


func _rock(base: Node3D, at: Vector3, r: float, variant: int, turn: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = SkyMeshes.find("islets", "rock_%d" % variant)
	mi.material_override = _stone()
	mi.position = at; mi.scale = Vector3.ONE * r; mi.rotation.y = turn
	base.add_child(mi)


static func _stone() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.10, 0.17); m.roughness = 0.95
	return m


func _process(delta: float) -> void:
	_t += delta
	var l := float(Db.SHIPS[ship.id].length)
	var yaw := deg_to_rad(4.0 + 7.0 * sin(_t * 0.075))
	var d := 7.0 + l * 1.25
	var to := Vector3(0, 1.4 + l * 0.05, 0)
	var from := to + Vector3(sin(yaw) * d, 0.2 + 0.5 * sin(_t * 0.11 + 1.0), cos(yaw) * d)
	var turn := Basis(Vector3.UP, deg_to_rad(VIEW_YAW))
	cam.position = AT + turn * from
	cam.look_at(AT + turn * to)
	cam.translate_object_local(Vector3(-0.27 * d * cam.fov / 38.0, 0.035 * d, 0))
