class_name HudTargetPanel
extends HudWidget
## The locked contact, top right: a hologram of it, turned the way it is turned as seen from here, who it is, and how
## much of it is left.

const SIZE := Vector2(388, 142)
var _shown: Node3D
var _open := 0.0
var _hull := 1.0
var _shield := 0.0
var _ghost := 1.0
var _dist := 0.0
var _side := HudRadar.Stance.NEUTRAL
var _name := ""
var _cls := ""
var _who := ""
var _state := ""
var _view: SubViewport
var _pivot: Node3D
var _holo: ShaderMaterial
var _screen: TextureRect
var _render_in := 0.0


func _ready() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(230, 200)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.positional_shadow_atlas_size = 0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	cam.near = 0.01; cam.far = 10.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	cam.environment = env
	_view.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.75, 3.0), Vector3.ZERO) # a little from above: a ship seen dead level is a line
	_pivot = Node3D.new()
	_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_pivot)
	_holo = ShaderMaterial.new()
	_holo.shader = preload("res://ui/hud/hologram.gdshader")
	_screen = TextureRect.new()
	_screen.texture = _view.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.position = Vector2(14, 6)
	_screen.size = Vector2(146, 127)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.use_parent_material = true
	add_child(_screen)


func place(safe: Rect2) -> void:
	size = SIZE
	position = Vector2(safe.end.x - SIZE.x, safe.position.y)


func tick(delta: float) -> void:
	var t := hud.target()
	if t and t != _shown:
		_adopt(t)
	_open = move_toward(_open, 1.0 if t else 0.0, delta * 6.0)
	visible = _open > 0.0
	modulate.a = _open
	if t == null or not visible:
		return
	_hull = t.hull_ratio() if t.has_method(&"hull_ratio") else (t.armor_ratio() if t.has_method(&"armor_ratio") else -1.0)
	_shield = t.shield_ratio() if t.has_method(&"shield_ratio") and float(t.stats.get("shield", 0.0)) > 0.0 else -1.0
	_ghost = maxf(_hull, move_toward(_ghost, _hull, delta * 0.5))
	var v := hud.vehicle()
	_dist = t.global_position.distance_to(v.global_position) if v else 0.0
	_side = HudRadar.stance_of(t, v.faction if v else &"crew")
	_state = ""
	if t is Ship:
		if t.is_disabled(): _state = "DISABLED"
		elif t.stalled: _state = "FALLING"
		elif t.cruise == Ship.Cruise.ON: _state = "CRUISING"
		elif t.cruise == Ship.Cruise.CHARGING: _state = "SPOOLING UP"
	_render_in -= delta
	if _render_in <= 0.0: # twenty pictures a second is plenty for a hologram
		_render_in = 0.05
		_pivot.basis = Basis(hud.eye.inv.basis * t.global_basis.orthonormalized()).orthonormalized()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_holo.set_shader_parameter(&"tint", HudRadar.side_color(_side))
	_holo.set_shader_parameter(&"hurt", 1.0 - _hull if _hull >= 0.0 else 0.0)
	changed([_shown.get_instance_id(), snappedf(_hull, 0.004), snappedf(_shield, 0.004), snappedf(_ghost, 0.01), HudInk.metres(snappedf(_dist, 5.0)), _side, _state])


func _adopt(t: Node3D) -> void:
	_shown = t
	_ghost = 1.0
	_name = HudRadar._name_of(t)
	_who = {Tuning.FACTION_CREW: "Crew", Tuning.FACTION_LAW: "Constabulary", Tuning.FACTION_PIRATE: "Undertow", Tuning.FACTION_CIVIL: "Civilian", Tuning.FACTION_WILD: "Wild"}.get(t.get(&"faction"), "Unknown")
	if t is Pickup: _who = "Adrift"
	var build: Variant = t.get(&"build")
	var id := StringName(build.get("id", &"")) if build is Dictionary else &""
	_cls = String(Db.SHIPS.get(id, Db.CARS.get(id, {})).get("cls", "Creature" if t.get(&"kind") == &"creature" else ("Salvage" if t is Pickup else "Unknown")))
	for c in _pivot.get_children():
		_pivot.remove_child(c); c.queue_free()
	var path := "res://assets/models/%s/%s.glb" % ["cars" if t is Car else "ships", id]
	var m: Node3D
	if t is Pickup and Pickup._mesh:
		m = Node3D.new()
		var crate := MeshInstance3D.new(); crate.mesh = Pickup._mesh
		m.add_child(crate)
	elif id == &"" or not ResourceLoader.exists(path): return
	else: m = ModelLib.instance(path)
	if build is Dictionary:
		for slot: StringName in (Db.KIT_SLOTS if t is Car else Db.SHIP_KIT_SLOTS):
			ModelLib.set_variant(m, slot, int(build.get("kit", {}).get(slot, 0)))
	var box := AABB(); var first := true
	for mi in ModelLib.meshes(m):
		mi.material_override = _holo
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var x := Transform3D.IDENTITY
		var n: Node = mi
		while n is Node3D and n != m:
			x = (n as Node3D).transform * x
			n = n.get_parent()
		var b := x * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var k := 1.62 / maxf(Vector2(box.size.x, box.size.z).length(), 0.1)
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	_pivot.add_child(m)
	_render_in = 0.0


func paint() -> void:
	var c := HudRadar.side_color(_side)
	HudInk.plate(self, Rect2(0, 0, SIZE.x - SIZE.y * HudInk.LEAN, SIZE.y), c, 1.0, true, 18.0)
	var x := 170.0; var right := SIZE.x - 22.0
	HudInk.icon(self, HudRadar.side_icon(_side), Vector2(x + 7, 24), 7.0, c)
	var big := 20
	while big > 15 and HudInk.width(_name, big, &"title") > right - x - 24: big -= 1
	HudInk.text(self, Vector2(x + 22, 31), HudInk.fit(_name, big, right - x - 24, &"title"), big, UiKit.TEXT, &"title", -1, 0)
	var line := "%s  ·  %s" % [_who, _cls]
	var small := 15
	while small > 12 and HudInk.width(line, small) > right - x: small -= 1
	HudInk.text(self, Vector2(x, 53), HudInk.fit(line, small, right - x), small, c.lerp(Color.WHITE, 0.35), &"body", -1, 0)
	var y := 66.0
	if _shield >= 0.0:
		HudInk.icon(self, &"shield", Vector2(x + 6, y + 5), 6.0, UiKit.COLD)
		HudInk.bar(self, Rect2(x + 18, y, right - x - 24, 9), _shield, UiKit.COLD)
		y += 18.0
	if _hull >= 0.0:
		HudInk.icon(self, &"ship", Vector2(x + 6, y + 5), 6.0, UiKit.GOOD.lerp(UiKit.BAD, 1.0 - _hull))
		HudInk.bar(self, Rect2(x + 18, y, right - x - 24, 9), _hull, UiKit.GOOD.lerp(UiKit.BAD, 1.0 - _hull), _ghost)
	HudInk.text(self, Vector2(x, 126), HudInk.metres(snappedf(_dist, 5.0)), 22, UiKit.TEXT, &"mono", -1, 0)
	if _state != "":
		HudInk.text(self, Vector2(right - 8, 125), _state, 14, UiKit.GOLD, &"mono", 1, 0)
	draw_line(Vector2(40, 130), Vector2(134, 130), Color(c, 0.5), 1.5, true)
	if _pivot.get_child_count() == 0:
		HudInk.icon(self, HudRadar.side_icon(_side), Vector2(87, 68), 30.0, Color(c, 0.6), 0.0, true)
