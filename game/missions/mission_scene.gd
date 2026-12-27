class_name MissionScene
extends Node3D
## What a job looks like in the world, on every peer: a beam and a ring over each target, the thing you press F at,
## the bell that rings, and the loot strapped to whoever is carrying it. Built from Missions.view, nothing else.

const BEAM := 340.0
const ALARM_TIME := 38.0

var _marks := {}                    ## key -> {root, act: Interactable, ...}
var _rigs := {}                     ## peer -> LootRig
var _home: Node3D                   ## beam over your own ship when it is time to leave
var _alarm: Node3D
var _alarm_pos := Vector3.INF
var _alarm_t := 0.0
var _view := {}

static var _tube: ArrayMesh
static var _wall: ArrayMesh
static var _quad: QuadMesh


func show_view(v: Dictionary) -> void:
	_view = v
	var keep := {}
	for m: Dictionary in v.get("markers", []):
		if m.done: continue
		keep[m.key] = true
		if not _marks.has(m.key):
			_marks[m.key] = _mark(m)
		var act: Interactable = _marks[m.key].act
		if act: act.enabled = m.prompt != ""
	for k: int in _marks.keys():
		if not keep.has(k):
			_marks[k].root.queue_free()
			_marks.erase(k)
	var a: Variant = v.get("alarm")
	if a != null and _alarm_pos != a:
		_ring(a)
	elif v.is_empty():
		_silence()


func _mark(m: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "Target%d" % m.key
	add_child(root)
	root.global_transform = Transform3D((m.xform as Transform3D).basis, m.pos)
	if m.ship:
		var hoop := MeshInstance3D.new()
		hoop.mesh = _quad if _quad else _make_quad()
		hoop.material_override = _mat("hoop", UiKit.GOLD)
		hoop.material_override.set_shader_parameter(&"size", clampf(float(m.radius) * 0.8, 30.0, 60.0))
		hoop.extra_cull_margin = 400.0
		_plain(hoop)
		root.add_child(hoop)
		root.add_child(beam(UiKit.GOLD, BEAM * 0.5, 2.2, false))
		var down := beam(UiKit.GOLD, BEAM * 0.5, 2.2, false)
		down.rotation.x = PI
		root.add_child(down)
	else:
		root.add_child(beam(UiKit.GOLD, BEAM, 1.6))
		var ring := MeshInstance3D.new()
		ring.mesh = _wall if _wall else _make_wall()
		var r := 12.0 if m.has("gate") else clampf(float(m.radius) * 0.55, 4.5, 9.0)
		ring.scale = Vector3(r, 4.0, r)
		ring.position.y = -1.0 # the wall's bright line sits a little above its foot: slopes can't swallow it
		ring.material_override = _mat("curtain", UiKit.GOLD)
		_plain(ring)
		root.add_child(ring)
	var act: Interactable = null
	if m.prompt != "":
		act = Interactable.make(m.prompt, m.radius, m.hold, not m.ship, m.ship)
		act.max_speed = 26.0 if m.ship else 9.0
		act.set_meta(&"owned", m.get("owned", &""))
		var key: int = m.key
		act.used.connect(func(_p: PlayerController) -> void: Missions.marker_used(key))
		act.held.connect(func(_p: PlayerController, ratio: float) -> void:
			if not act.has_meta(&"touched"):
				act.set_meta(&"touched", true)
				Missions.marker_touched(key)
			if fmod(ratio * float(m.hold), 0.5) < 0.02: Sfx.play_at(&"ui_move", root.global_position))
		root.add_child(act)
	return {root = root, act = act}


## Also used for the way home. A cylinder of light, thin and tall.
static func beam(color: Color, height: float, width: float, fade_near: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _tube if _tube else _make_tube()
	var m := _mat("beam", color)
	m.set_shader_parameter(&"height", height)
	m.set_shader_parameter(&"width", width)
	m.set_shader_parameter(&"power", 1.0 if fade_near else 0.6)
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-40, 0, -40), Vector3(80, height, 80))
	_plain(mi)
	return mi


static func _plain(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


static func _mat(shader: String, color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/missions/%s.gdshader" % shader)
	m.set_shader_parameter(&"tint", color)
	return m


# ------------------------------------------------------------------ bells
func _ring(at: Vector3) -> void:
	_silence()
	_alarm_pos = at
	_alarm_t = ALARM_TIME
	_alarm = Node3D.new()
	add_child(_alarm)
	_alarm.global_position = at + Vector3.UP * 6.0
	var bell := Sfx.attach_loop(&"alarm", _alarm, 4.0)
	if bell: bell.max_distance = 900.0
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = UiKit.BAD; lamp.omni_range = 46.0
	_alarm.add_child(lamp)


func _silence() -> void:
	if is_instance_valid(_alarm): _alarm.queue_free()
	_alarm = null
	_alarm_pos = Vector3.INF


# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if _alarm:
		_alarm_t -= delta
		(_alarm.get_node("Lamp") as OmniLight3D).light_energy = 9.0 * maxf(sin(_alarm_t * 7.0), 0.0)
		if _alarm_t <= 0.0:
			_alarm.queue_free(); _alarm = null # but remember where, so the same bell doesn't start over
	for k: int in _marks:
		var act: Interactable = _marks[k].act
		if act and act.get_meta(&"owned") != &"": # the relic itself does the talking for whoever hasn't got it yet
			act.enabled = act.get_meta(&"owned") in Profile.data.relics
	_way_home()
	_loot()


func _way_home() -> void:
	var p := Game.player
	var on: bool = _view.get("objective", {}).get("aim", &"") == &"extract" and p != null and p.mode == PlayerController.Mode.DRIVING and is_instance_valid(p.ship)
	if on and _home == null:
		_home = beam(UiKit.GOLD, BEAM, 2.4)
		add_child(_home)
	if _home:
		_home.visible = on
		if on: _home.global_position = p.ship.global_position


func _loot() -> void:
	var carry: Dictionary = _view.get("carry", {})
	for peer: int in _rigs.keys():
		if not carry.has(peer) or not is_instance_valid(_rigs[peer]):
			if is_instance_valid(_rigs[peer]): _rigs[peer].queue_free()
			_rigs.erase(peer)
	if carry.is_empty(): return
	for c: Car in Entities.all_of(&"car"):
		if c.owner_peer <= 0 or not carry.has(c.owner_peer): continue
		if not _rigs.has(c.owner_peer):
			var r := LootRig.new()
			r.style = _view.get("cargo", &"bag")
			c.add_child(r)
			_rigs[c.owner_peer] = r
		_rigs[c.owner_peer].fill(clampi(ceili(4.0 * float(carry[c.owner_peer]) / maxf(float(_view.get("expected", 1)), 1.0)), 1, 4))


# ------------------------------------------------------------------ shapes
static func _make_tube() -> ArrayMesh:
	_tube = _lathe([[1.0, 0.0], [1.0, 0.12], [1.0, 0.4], [1.0, 1.0]], 14)
	return _tube


static func _make_wall() -> ArrayMesh:
	_wall = _lathe([[1.0, 0.0], [1.0, 1.0]], 48)
	return _wall


static func _make_quad() -> QuadMesh:
	_quad = QuadMesh.new()
	_quad.size = Vector2(2, 2)
	return _quad


## profile: [[radius, y], ..]. UV.x goes round, UV.y goes up.
static func _lathe(profile: Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in profile.size() - 1:
		for i in sides:
			var quad := []
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * c[0] / sides
				quad.append([Vector3(cos(a), 0, sin(a)), Vector3(cos(a) * profile[c[1]][0], profile[c[1]][1], sin(a) * profile[c[1]][0]), Vector2(float(c[0]) / sides, profile[c[1]][1])])
			for q: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(quad[q][0]); st.set_uv(quad[q][2]); st.add_vertex(quad[q][1])
	return st.commit()
