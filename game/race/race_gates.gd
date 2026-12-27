class_name RaceGates
extends Node3D
## Everything a racer sees of the course: gates, arrows, corner chevrons, the finish. Local to each peer, no collision.
## Two gates are lit at a time: the next one hot, the one after it cool and dimmer. The last one is gold.

const HEIGHT := 8.0
const BEAM := 60.0                 ## light column over each pylon, to be found from far away


## Two pylons, a crossbar, light columns and an arrow that shows where the road goes afterwards.
class Gate:
	extends Node3D
	var mat := StandardMaterial3D.new()
	var beam_mat := StandardMaterial3D.new()
	var parts: Array[MeshInstance3D] = []   ## left pylon, right pylon, crossbar, left beam, right beam
	var arrow := Node3D.new()
	var tint := Color.WHITE
	var glow := 1.0                 ## what it is fading towards
	var now := 0.0
	var pop := 0.0                  ## 1 the moment it is driven through

	func _init() -> void:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.vertex_color_use_as_albedo = true; beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam_mat.disable_fog = true; mat.disable_fog = true
		for i in 5:
			var m := MeshInstance3D.new()
			if i < 3:
				var b := BoxMesh.new(); b.size = Vector3(0.55, HEIGHT, 0.55) if i < 2 else Vector3(1, 0.4, 0.4)
				m.mesh = b; m.material_override = mat
			else:
				m.mesh = RaceGates.column(); m.material_override = beam_mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parts.append(m); add_child(m)
		add_child(arrow)
		for k in 2: for sgn: float in [-1.0, 1.0]:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new(); b.size = Vector3(0.6, 3.0, 0.3)
			m.mesh = b; m.material_override = mat
			m.transform = Transform3D(Basis(Vector3.BACK, sgn * 0.8), Vector3(sgn * 0.98, 0.9 - k * 1.7, 0))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arrow.add_child(m)

	## turn: heading change of the road after the gate, radians, + = left
	func put(t: Transform3D, half: float, c: Color, turn: float) -> void:
		transform = t; tint = c; pop = 0.0; visible = true
		for i in 2:
			var x := (half + 1.4) * (1.0 if i else -1.0)
			parts[i].position = Vector3(x, HEIGHT * 0.5, 0); parts[i + 3].position = Vector3(x, HEIGHT, 0)
		parts[2].position = Vector3(0, HEIGHT, 0); parts[2].scale.x = (half + 1.4) * 2.0
		arrow.position = Vector3(0, HEIGHT + 2.6, 0)
		arrow.rotation.z = clampf(turn * 1.25, -PI * 0.5, PI * 0.5)

	func _process(dt: float) -> void:
		now = move_toward(now, glow, dt * 4.0)
		if pop > 0.0:
			pop = maxf(pop - dt * 1.8, 0.0)
			if pop == 0.0: visible = false; now = 0.0
		var beat := 1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.007)
		var k := now * (beat if glow >= 1.0 else 1.0)
		var c := tint.lerp(Color.WHITE, 0.15 + pop * 0.6)
		var e := k * (2.4 + pop * 5.0)
		mat.albedo_color = Color(c.r * e, c.g * e, c.b * e)
		beam_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.55 * k + pop)
		scale.y = 1.0 + pop * 0.25


var course: RaceCourse
var _gates: Array[Gate] = []
var _shown := -1
var _chevrons: MultiMeshInstance3D
var _start: Gate
static var _column: ArrayMesh


func _ready() -> void:
	set_process(false)


static func gate_pose(c: RaceCourse, g: Dictionary) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(g.fwd.x, 0, g.fwd.z).normalized()), g.pos)


func show_course(c: RaceCourse) -> void:
	clear()
	course = c
	for i in 3:
		var g := Gate.new(); g.visible = false
		_gates.append(g); add_child(g)
	_start = Gate.new(); add_child(_start)
	var t := c.start_pose()
	_start.put(Transform3D(Basis.looking_at(Vector3(-t.basis.z.x, 0, -t.basis.z.z).normalized()), t.origin), c.track.half_at(c.start_s), UiKit.BAD, 0.0)
	_place_chevrons()
	_light(0)


## Called every tick of the race.
func update(t: RaceTracker) -> void:
	if course == null: return
	if _start and _start.tint != UiKit.GOOD:
		_start.tint = UiKit.GOOD; _start.pop = 1.0
	if t.gate != _shown:
		if not t.finished: _light(t.gate)


func _light(i: int) -> void:
	if _shown >= 0 and i > _shown: _gates[_shown % 3].pop = 1.0
	_shown = i
	for k in 2:
		var n := i + k
		if n >= course.gate_count(): break
		var d := course.gate(n); var g := _gates[n % 3]
		var last := n == course.gate_count() - 1
		var s: float = d.s
		var here: Vector3 = d.fwd; var then := course.track.forward(s + 55.0)
		var turn := Vector3(here.x, 0, here.z).signed_angle_to(Vector3(then.x, 0, then.z), Vector3.UP) if not last else 0.0
		g.put(gate_pose(course, d), d.half, UiKit.GOLD if last else (UiKit.HOT if k == 0 else UiKit.COLD), turn)
		g.glow = 1.0 if k == 0 else 0.4


## Boards on the outside of every serious bend, pointing the way round. Redder where it is tighter.
func _place_chevrons() -> void:
	var at: Array[Transform3D] = []; var paint: Array[Color] = []
	var tr := course.track
	for c in tr.corners:
		if c.angle < 0.6 or c.radius > 80.0: continue
		var steps := clampi(int((c.to - c.from + 16.0) / 8.0), 3, 9)
		for k in steps:
			var s: float = lerpf(c.from - 2.0, c.to + 8.0, float(k) / (steps - 1))
			if not tr.closed and (s < 0.0 or s > tr.length): continue
			if tr.air[tr.index(s)]: continue
			var f := tr.forward(s - 14.0); f.y = 0.0
			var b := Basis.looking_at(-f.normalized())            # facing the cars; its own right is their left
			b = b.rotated(Vector3.UP, 0.35 * c.sign)
			if c.sign < 0.0: b = b * Basis.from_scale(Vector3(-1, 1, 1))
			at.append(Transform3D(b, tr.point(s, (tr.half_at(s) + 1.6) * c.sign) + Vector3.UP * 1.7))
			paint.append(UiKit.GOLD.lerp(UiKit.BAD, clampf((60.0 - c.radius) / 42.0, 0.0, 1.0)))
	if at.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _chevron()
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i]); mm.set_instance_color(i, paint[i])
	_chevrons = MultiMeshInstance3D.new(); _chevrons.multimesh = mm
	_chevrons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chevrons)


## A dark board with two bright arrows pointing at its own +X.
static func _chevron() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for layer in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if layer == 0:
			_quad(st, Vector3(-1.5, -1, 0), Vector3(1.5, -1, 0), Vector3(1.5, 1, 0), Vector3(-1.5, 1, 0))
			_quad(st, Vector3(-0.08, -1.8, 0.02), Vector3(0.08, -1.8, 0.02), Vector3(0.08, -1, 0.02), Vector3(-0.08, -1, 0.02))
		else:
			for x: float in [-1.05, 0.15]:
				for y: float in [-0.8, 0.8]:
					_quad(st, Vector3(x, y, -0.05), Vector3(x + 0.5, y, -0.05), Vector3(x + 1.1, 0, -0.05), Vector3(x + 0.6, 0, -0.05))
		mesh = st.commit(mesh)
		var m := StandardMaterial3D.new(); m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if layer == 0: m.albedo_color = Color(0.03, 0.02, 0.05)
		else: m.vertex_color_use_as_albedo = true; m.albedo_color = Color(2.4, 2.4, 2.4)
		mesh.surface_set_material(layer, m)
	return mesh


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]: st.add_vertex(v)


## Two crossed strips of light that fade out upwards.
static func column() -> ArrayMesh:
	if _column: return _column
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dir: Vector3 in [Vector3.RIGHT * 0.45, Vector3.BACK * 0.45]:
		var low := Color(1, 1, 1, 1); var top := Color(1, 1, 1, 0); var up := Vector3.UP * BEAM
		for q: Array in [[-dir, low], [dir, low], [dir + up, top], [-dir, low], [dir + up, top], [-dir + up, top]]:
			st.set_color(q[1]); st.add_vertex(q[0])
	_column = st.commit()
	return _column


## Over the line: the gate bursts and paper rains.
func celebrate() -> void:
	if course == null: return
	var g := _gates[(course.gate_count() - 1) % 3]
	g.pop = 1.0
	for sgn: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		var m := QuadMesh.new(); m.size = Vector2(0.22, 0.34)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material = mat; p.mesh = m
		p.amount = 150; p.lifetime = 4.5; p.one_shot = true; p.explosiveness = 0.92
		p.direction = Vector3(-sgn * 0.5, 1.0, -1.1); p.spread = 28.0
		p.initial_velocity_min = 14.0; p.initial_velocity_max = 34.0
		p.gravity = Vector3(0, -9, 0); p.damping_min = 4.0; p.damping_max = 8.0
		p.angular_velocity_min = -400.0; p.angular_velocity_max = 400.0; p.angle_max = 360.0
		p.particle_flag_rotate_y = true
		var ramp := Gradient.new(); ramp.colors = PackedColorArray([UiKit.HOT, UiKit.GOLD, UiKit.COLD, UiKit.GOOD]); ramp.offsets = PackedFloat32Array([0, 0.33, 0.66, 1])
		p.color_initial_ramp = ramp
		add_child(p)
		p.global_transform = gate_pose(course, course.gate(course.gate_count() - 1)).translated_local(Vector3(sgn * (float(course.gates[-1].half) + 1.4), 3.0, 0))
		p.emitting = true
		p.finished.connect(p.queue_free)


func clear() -> void:
	for c in get_children(): c.queue_free()
	_gates.clear(); _start = null; _chevrons = null; course = null; _shown = -1
