class_name CombatFx
extends Node3D
## Everything you see and hear when weapons do things. Purely local and cosmetic: Combat decides what happened,
## this shows it. All visuals live in a few FxPools, so a fight costs about ten draw calls and creates no nodes.
## Radii are metres, velocities m/s, colours the sRGB ones from Db.

enum Shot { PULSE, SLUG, PELLET, LANCE, SINGER, GLASS, UNDERTOW, FLAME, SHARD, SEED }
enum Glow { SOFT, STAR, RING, FLARE, ARC, SPARKLE }
enum Trail { SMOKE, SONG, STATIC, FIRE }

const WARM := Color(1.0, 0.62, 0.3)
const SMOKE := Color(0.56, 0.47, 0.54)
const SOOT := Color(0.34, 0.27, 0.32)
const LIGHTS := 8
const EMBERS := 48
const SHIELDS := 10
const WELLS := 4
const HEARING := 1300.0

## A burning fragment that drags a smoke trail; the only effect with per-tick work.
class Ember:
	var org: Vector3; var vel: Vector3; var born := 0.0; var life := 0.0; var drag := 1.0; var fall := 7.0
	var width := 1.0; var last: Vector3; var last_t := 0.0; var last_dir: Vector3; var dist := 0.0; var on := false

	func at(t: float) -> Vector3:
		var a := t - born
		return org + vel * (1.0 - exp(-drag * a)) / drag + Vector3(0, -0.5 * fall * a * a / (1.0 + drag * a * 0.6), 0)

class Bubble:
	var node: MeshInstance3D; var mat: ShaderMaterial; var who: Node3D; var centre: Vector3
	var hits: Array[Vector4] = [Vector4(0, 0, 0, -9), Vector4(0, 0, 0, -9), Vector4(0, 0, 0, -9), Vector4(0, 0, 0, -9)]
	var powers := Vector4.ZERO; var next := 0; var until := -1.0

class Well:
	var lens: MeshInstance3D; var motes: MeshInstance3D; var until := -1.0

class Later:
	var t: float; var pos: Vector3; var vel: Vector3; var radius: float

var clock := 0.0                    ## combat time at the last physics tick
var view_clock := 0.0               ## same, interpolated for the frame being drawn
var shots: FxPool
var bodies: FxPool
var mines: FxPool
var glows: FxPool
var sparks: FxPool
var puffs: FxPool
var ribbons: FxPool
var bolts: FxPool
var shells: FxPool
var debris: Array[FxPool] = []
var _pools: Array[FxPool] = []
var _mats: Array[ShaderMaterial] = []
var _lights: Array[OmniLight3D] = []
var _light_t := PackedFloat32Array() ## birth, life, energy per light
var _next_light := 0
var _embers: Array[Ember] = []
var _next_ember := 0
var _bubbles: Array[Bubble] = []
var _wells: Array[Well] = []
var _later: Array[Later] = []
var _rng := RandomNumberGenerator.new() ## cosmetic only, never seeded from the network
var _heard: Dictionary = {}
var _env_t := 0.0
var _last_put := 0.0


func _ready() -> void:
	var noise: Texture2D = load("res://assets/shaders/fx_noise.png")
	var puff: Texture2D = load("res://assets/shaders/fx_puff.png")
	var n := {&"noise_tex": noise}
	ribbons = _pool(FxPool.make(FxMeshes.strip(4), "fx_ribbon", 4096, 0, n))
	puffs = _pool(FxPool.make(FxMeshes.swarm(11), "fx_puff", 384, 1, {&"noise_tex": noise, &"puff_tex": puff}))
	shells = _pool(FxPool.make(_sphere(48, 24), "fx_shell", 32, 2, n))
	shots = _pool(FxPool.make(FxMeshes.shot(), "fx_shot", 1024, 3, n))
	sparks = _pool(FxPool.make(FxMeshes.swarm(14), "fx_spark", 384, 3, n))
	bolts = _pool(FxPool.make(FxMeshes.lightning(), "fx_bolt", 64, 3, n))
	glows = _pool(FxPool.make(FxMeshes.sprite(), "fx_glow", 512, 4, n))
	bodies = _pool(FxPool.make(FxMeshes.missile(), "fx_body", 128, 0, n))
	mines = _pool(FxPool.make(FxMeshes.seed_burr(), "fx_body", 32, 0, {&"noise_tex": noise, &"crystal": true}))
	for k in 3:
		debris.append(_pool(FxPool.make(FxMeshes.debris(k), "fx_debris", 160, 0, n)))
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.visible = false; l.shadow_enabled = false; l.omni_attenuation = 1.4
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(l); _lights.append(l)
		_light_t.append_array(PackedFloat32Array([-9.0, 0.1, 0.0]))
	for i in EMBERS:
		_embers.append(Ember.new())
	var ball := _sphere(32, 16)
	for i in SHIELDS:
		var b := Bubble.new()
		b.mat = _material("fx_shield", 3, n)
		b.node = _mesh_node(ball, b.mat)
		_bubbles.append(b)
	var card := FxMeshes.sprite(); var motes := FxMeshes.swarm(90)
	for i in WELLS:
		var w := Well.new()
		w.lens = _mesh_node(card, _material("fx_well", 2, n)); w.motes = _mesh_node(motes, _material("fx_infall", 3, n))
		w.lens.custom_aabb = AABB(Vector3.ONE * -90.0, Vector3.ONE * 180.0); w.motes.custom_aabb = w.lens.custom_aabb
		_wells.append(w)
	Events.world_ready.connect(find_sun)


func _pool(p: FxPool) -> FxPool:
	add_child(p)
	_pools.append(p)
	_mats.append(p.material_override)
	return p


func _material(shader: String, priority: int, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	m.render_priority = priority
	for k: StringName in params:
		m.set_shader_parameter(k, params[k])
	_mats.append(m)
	return m


func _mesh_node(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = m; mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


func _sphere(seg: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0; s.height = 2.0; s.radial_segments = seg; s.rings = rings
	return s


## Smoke is lit by the scene's sun. Called when a world finishes loading.
func find_sun() -> void:
	for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var m: ShaderMaterial = puffs.material_override
		m.set_shader_parameter(&"sun_dir", l.global_basis.z.normalized())
		return


func clear() -> void:
	for p in _pools: p.reset()
	for e in _embers: e.on = false
	for l in _lights: l.visible = false
	for b in _bubbles: b.who = null; b.until = -1.0; b.node.visible = false
	for w in _wells: w.until = -1.0; w.lens.visible = false; w.motes.visible = false
	_later.clear()
	_heard.clear()


func idle() -> bool: return clock - _last_put > 12.0


# ------------------------------------------------------------------ time
func tick(t: float) -> void:
	clock = t
	for e in _embers:
		if e.on: _step_ember(e)
	for i in range(_later.size() - 1, -1, -1):
		var l := _later[i]
		if t >= l.t:
			_later.remove_at(i)
			blast(l.pos + l.vel * 0.3, l.radius, l.vel)


func _process(_delta: float) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	# Bodies are drawn between their last two ticks, and the clock names the older of the two while shots are stepped.
	view_clock = clock + dt * Engine.get_physics_interpolation_fraction()
	for m in _mats:
		m.set_shader_parameter(&"now", view_clock)
	for i in LIGHTS:
		var l := _lights[i]
		if l.visible:
			var k := (view_clock - _light_t[i * 3]) / _light_t[i * 3 + 1]
			l.visible = k < 1.0
			l.light_energy = _light_t[i * 3 + 2] * maxf(1.0 - k, 0.0) ** 2.0
	for b in _bubbles:
		if b.node.visible:
			if view_clock > b.until or not is_instance_valid(b.who):
				b.node.visible = false; b.who = null
			else:
				var x := b.who.get_global_transform_interpolated()
				b.node.global_transform = Transform3D(x.basis.orthonormalized() * Basis.from_scale(b.node.get_meta(&"size")), x * b.centre)
	for w in _wells:
		if w.lens.visible and view_clock > w.until:
			w.lens.visible = false; w.motes.visible = false
	_env_t -= _delta
	if _env_t <= 0.0:
		_env_t = 0.5
		var env := get_viewport().find_world_3d().environment
		var haze := 0.0
		if env:
			haze = (env.fog_density if env.fog_enabled else 0.0) + (env.volumetric_fog_density * 0.5 if env.volumetric_fog_enabled else 0.0)
		for m in _mats:
			m.set_shader_parameter(&"haze", haze)


# ------------------------------------------------------------------ building blocks
func _rand_dir() -> Vector3:
	return Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()


func glow(style: int, pos: Vector3, from: float, to: float, life: float, color: Color, power: float = 1.0, vel: Vector3 = Vector3.ZERO, normal: Vector3 = Vector3.ZERO) -> void:
	_last_put = clock
	glows.put(pos, vel, Vector3(from, to, style), normal, color.srgb_to_linear(), Color(clock, life, _rng.randf(), power))


## spread 0 is a jet along dir, 1 is all round.
func spark(pos: Vector3, dir: Vector3, speed: float, spread: float, size: float, life: float, color: Color, vel: Vector3 = Vector3.ZERO, gravity: float = 9.0, drag: float = 2.2) -> void:
	_last_put = clock
	sparks.put(pos, vel, dir * speed, Vector3(spread, size, gravity), color.srgb_to_linear(), Color(clock, life, _rng.randf(), drag))


## heat: 0 plain smoke, 1 fireball, 1.4 white-hot. delay holds it back so smoke follows fire.
func puff(pos: Vector3, spread: float, from: float, to: float, life: float, heat: float, color: Color, opacity: float = 0.9, vel: Vector3 = Vector3.ZERO, blow: Vector3 = Vector3.ZERO, delay: float = 0.0) -> void:
	_last_put = clock
	var c := color.srgb_to_linear()
	c.a = opacity
	puffs.put(pos, vel, Vector3(spread, from, to), blow, c, Color(clock + delay, life, _rng.randf(), heat))


func shell(pos: Vector3, from: float, to: float, life: float, style: int, color: Color, power: float = 1.0, vel: Vector3 = Vector3.ZERO) -> void:
	_last_put = clock
	shells.put(pos, Vector3(from, to, style), vel, Vector3.ZERO, color.srgb_to_linear(), Color(clock, life, _rng.randf(), power))


func chunk(pos: Vector3, vel: Vector3, size: float, life: float, color: Color, ground: float = -1e5, gravity: float = 7.0, drag: float = 0.5) -> void:
	_last_put = clock
	debris[_rng.randi() % 3].put(pos, vel, Vector3(size, ground, gravity), _rand_dir() * _rng.randf_range(2.0, 9.0) / maxf(sqrt(size), 0.6),
		color.srgb_to_linear(), Color(clock, life, _rng.randf(), drag))


func light(pos: Vector3, reach: float, energy: float, life: float, color: Color) -> void:
	if not visible_from_here(pos, maxf(reach * 6.0, 500.0)):
		return
	var l := _lights[_next_light]
	_light_t[_next_light * 3] = clock; _light_t[_next_light * 3 + 1] = life; _light_t[_next_light * 3 + 2] = energy
	_next_light = (_next_light + 1) % LIGHTS
	l.position = pos; l.omni_range = reach; l.light_color = color; l.light_energy = energy; l.visible = true


func visible_from_here(pos: Vector3, within: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(pos) < within * within


## One stretch of trail. Returns the instance so the newest stretch can be stretched further next tick.
func trail(index: int, style: int, a: Vector3, b: Vector3, dir_a: Vector3, dir_b: Vector3, born_a: float, born_b: float, life: float, dist: float, color: Color, width: float) -> int:
	var c := color # already linear: called every tick
	c.a = width
	var custom := Color(born_a, born_b, life, style * 1024.0 + fmod(dist, 1024.0))
	_last_put = clock
	if index < 0:
		return ribbons.put(a, b, dir_a, dir_b, c, custom)
	ribbons.write(index, a, b, dir_a, dir_b, c, custom)
	return index


func _ember(pos: Vector3, vel: Vector3, width: float, life: float) -> void:
	var e := _embers[_next_ember]
	_next_ember = (_next_ember + 1) % EMBERS
	e.org = pos; e.vel = vel; e.born = clock; e.life = life; e.width = width; e.on = true
	e.last = pos; e.last_t = clock; e.last_dir = vel.normalized(); e.dist = _rng.randf() * 100.0


func _step_ember(e: Ember) -> void:
	if clock - e.last_t < 0.045:
		return
	var p := e.at(clock)
	var step := p - e.last
	var d := step.length()
	if d > 0.05:
		var dir := step / d
		var fade := 1.0 - (clock - e.born) / e.life
		trail(-1, Trail.FIRE, e.last, p, e.last_dir, dir, e.last_t, clock, 0.5 + e.life * 0.35, e.dist, Color.WHITE, e.width * (0.35 + 0.65 * maxf(fade, 0.0)))
		e.dist += d; e.last = p; e.last_dir = dir
	e.last_t = clock
	if clock - e.born > e.life:
		e.on = false


## Plays at most once per `gap` seconds per id, and not at all out of earshot: a four-gun salvo is one sound.
func sound(id: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, gap: float = 0.03) -> void:
	if clock - float(_heard.get(id, -9.0)) < gap or not visible_from_here(pos, HEARING):
		return
	_heard[id] = clock
	Sfx.play_at(id, pos, volume_db, pitch * _rng.randf_range(0.95, 1.05))


func shake(pos: Vector3, radius: float) -> void:
	if Game.player == null or Game.player.camera == null or not Game.player.camera.has_method(&"shake"):
		return
	var d := Game.player.camera.global_position.distance_to(pos)
	var reach := radius * 9.0
	if d < reach:
		Game.player.camera.shake(clampf(radius / 30.0, 0.12, 0.8) * (1.0 - d / reach))


# ------------------------------------------------------------------ guns
func muzzle(weapon: StringName, pos: Vector3, dir: Vector3, vel: Vector3, color: Color) -> void:
	match weapon:
		&"pulse":
			glow(Glow.SOFT, pos, 0.5, 1.5, 0.07, color, 1.3, vel)
			glow(Glow.STAR, pos, 0.5, 1.3, 0.06, color, 0.7, vel)
		&"autocannon":
			glow(Glow.STAR, pos + dir * 0.6, 1.2, 2.5, 0.07, WARM, 1.4, vel)
			spark(pos, dir, 55.0, 0.35, 0.03, 0.2, color, vel)
			puff(pos, 0.5, 0.25, 1.1, 0.5, 0.0, SMOKE, 0.28, vel * 0.8, dir * 1.6)
		&"scatter":
			glow(Glow.STAR, pos + dir * 0.6, 1.6, 4.0, 0.12, color, 1.5, vel)
			glow(Glow.RING, pos + dir * 1.5, 0.4, 3.4, 0.2, color, 1.0, vel, dir)
			spark(pos, dir, 90.0, 0.4, 0.05, 0.25, color, vel, 0.0, 4.0)
			light(pos, 25.0, 3.0, 0.12, color)
		&"lance":
			glow(Glow.RING, pos + dir * 2.0, 0.5, 5.0, 0.35, color, 1.6, vel, dir)
			glow(Glow.FLARE, pos, 3.0, 7.0, 0.3, color, 1.0, vel)
			light(pos, 60.0, 6.0, 0.3, color)
		&"singer":
			glow(Glow.RING, pos + dir, 0.3, 2.2, 0.3, color, 1.2, vel, dir)
			glow(Glow.SOFT, pos, 0.6, 1.6, 0.12, color, 0.9, vel)
		&"glasswind":
			glow(Glow.SPARKLE, pos + dir * 0.5, 2.0, 4.0, 0.2, color, 1.3, vel)
			glow(Glow.STAR, pos, 0.7, 1.7, 0.08, Color(1.0, 0.75, 0.9), 0.9, vel)
		&"undertow":
			shell(pos + dir * 2.0, 5.0, 0.6, 0.28, 0, color, 1.0, vel)
			glow(Glow.RING, pos + dir * 2.0, 6.0, 1.0, 0.3, color, 1.6, vel, dir)
			light(pos, 40.0, 4.0, 0.3, color)
		_: # missile launches: a cough of smoke as it drops off the rail
			puff(pos, 0.9, 0.4, 1.9, 0.9, 0.45, SMOKE, 0.5, vel * 0.9, -dir * 0.9)
			glow(Glow.SOFT, pos, 1.0, 2.4, 0.14, color, 1.0, vel)


## A hit on bare hull, ground or rock.
func impact(weapon: StringName, pos: Vector3, normal: Vector3, vel: Vector3, color: Color) -> void:
	match weapon:
		&"pulse", &"glasswind", &"singer":
			glow(Glow.SOFT, pos, 1.0, 2.4, 0.14, color, 1.4, vel)
			spark(pos, normal, 34.0, 0.7, 0.05, 0.35, color, vel)
			if weapon == &"singer": glow(Glow.RING, pos, 0.5, 5.0, 0.4, color, 1.5, vel)
			if weapon == &"glasswind": glow(Glow.SPARKLE, pos, 2.0, 3.6, 0.3, color, 1.2, vel)
		&"autocannon":
			glow(Glow.STAR, pos, 1.3, 2.8, 0.09, WARM, 1.3, vel)
			spark(pos, normal, 52.0, 0.55, 0.06, 0.55, color, vel, 14.0, 1.6)
			spark(pos, normal, 20.0, 1.0, 0.05, 0.7, WARM, vel, 14.0, 1.2)
			puff(pos, 0.8, 0.3, 1.5, 0.7, 0.35, SOOT, 0.6, vel * 0.7, normal * 1.2)
		&"scatter":
			glow(Glow.STAR, pos, 0.9, 2.0, 0.12, color, 1.0, vel)
			spark(pos, normal, 28.0, 0.8, 0.05, 0.3, color, vel, 4.0, 3.0)
		&"lance":
			glow(Glow.FLARE, pos, 5.0, 12.0, 0.35, color, 1.3, vel)
			spark(pos, normal, 80.0, 0.7, 0.09, 0.8, color, vel)
			spark(pos, normal, 40.0, 1.0, 0.07, 1.0, WARM, vel)
			puff(pos, 1.6, 0.8, 2.8, 0.8, 1.2, SOOT, 0.8, vel * 0.8, normal * 1.0)
			light(pos, 45.0, 6.0, 0.35, color)
		_:
			glow(Glow.SOFT, pos, 0.8, 2.0, 0.12, color, 1.0, vel)
			spark(pos, normal, 30.0, 0.8, 0.05, 0.4, color, vel)


## Lights up the shield around `who` where it was struck. box is its local bounds.
func shield_hit(who: Node3D, box: AABB, pos: Vector3, power: float, color: Color) -> void:
	var b: Bubble = null
	for c in _bubbles:
		if c.who == who: b = c; break
	if b == null:
		for c in _bubbles:
			if b == null or c.until < b.until: b = c
		b.who = who
		b.centre = box.get_center()
		var size := box.size * 0.5
		var pad := size.length() * 0.22
		b.node.set_meta(&"size", size * 1.12 + Vector3.ONE * pad)
		b.mat.set_shader_parameter(&"cells", clampf(size.length() * 0.8, 5.0, 26.0))
		for i in 4: b.hits[i].w = -9.0
	var x := who.global_transform
	var size2: Vector3 = b.node.get_meta(&"size")
	var d := ((x.affine_inverse() * pos - b.centre) / size2).normalized()
	b.hits[b.next] = Vector4(d.x, d.y, d.z, clock)
	b.powers[b.next] = clampf(power, 0.25, 2.0)
	b.next = (b.next + 1) % 4
	b.until = clock + 0.8
	b.mat.set_shader_parameter(&"hits", b.hits)
	b.mat.set_shader_parameter(&"powers", b.powers)
	b.mat.set_shader_parameter(&"color", color)
	b.node.global_transform = Transform3D(x.basis.orthonormalized() * Basis.from_scale(size2), x * b.centre)
	b.node.visible = true
	_last_put = clock


# ------------------------------------------------------------------ explosions
## The one explosion recipe, at any size: flash, fireball, shock ring, sparks, then smoke that hangs around.
func blast(pos: Vector3, r: float, vel: Vector3 = Vector3.ZERO, tint: Color = WARM, with_debris: bool = true) -> void:
	var slow := sqrt(maxf(r, 1.0) / 9.0) # big things burn slower; it is what sells their size
	glow(Glow.SOFT, pos, r * 0.9, r * 2.0, 0.13 * slow, tint, 0.6, vel)
	glow(Glow.FLARE, pos, r * 2.2, r * 4.6, 0.26 * slow, tint, 0.8, vel)
	var lean := _rand_dir() * 0.35 # never a perfect ball
	puff(pos, r * 0.4, r * 0.3, r * 0.68, 1.15 * slow, 1.35, SOOT, 0.95, vel * 0.6, lean)
	puff(pos, r * 0.95, r * 0.2, r * 0.46, 1.5 * slow, 1.05, SOOT, 0.95, vel * 0.5, -lean)
	puff(pos, r * 1.0, r * 0.35, r * 0.95, 3.4 * slow, 0.0, SMOKE, 0.4, vel * 0.35, lean + Vector3.UP * 0.2, 0.5 * slow)
	glow(Glow.RING, pos, r * 0.6, r * 3.2, 0.38 * slow, tint, 0.9, vel, (_rand_dir() * 0.45 + Vector3.UP).normalized())
	var speed := 26.0 * sqrt(r)
	for i in 3 if r > 5.0 else 1:
		spark(pos, _rand_dir(), speed * (1.0 if i == 0 else 0.6), 1.2, 0.035 * sqrt(r), 0.7 * slow, tint if i else Color(1.0, 0.85, 0.6), vel, 6.0, 2.4)
	light(pos, r * 9.0, 9.0, 0.5 * slow, tint)
	if with_debris and r > 5.0:
		for i in 3 if r < 14.0 else 6:
			_ember(pos, vel * 0.7 + _rand_dir() * speed * _rng.randf_range(0.35, 0.7), r * 0.06, _rng.randf_range(0.7, 1.4) * slow)
	shake(pos, r)


func explosion(pos: Vector3, r: float, vel: Vector3 = Vector3.ZERO, tint: Color = WARM) -> void:
	blast(pos, r, vel, tint)
	sound(&"explosion", pos, clampf(-6.0 + r * 0.5, -6.0, 6.0), clampf(1.35 - r * 0.02, 0.6, 1.35), 0.05)


## Something large going up: a main blast that hides the wreck, then the wreck cooking off along its length.
func big_explosion(pos: Vector3, r: float, axis: Vector3 = Vector3.ZERO, vel: Vector3 = Vector3.ZERO) -> void:
	blast(pos, r, vel)
	shell(pos, r * 0.3, r * 3.2, 0.7, 0, Color(1.0, 0.75, 0.55), 0.9, vel)
	glow(Glow.RING, pos, r * 0.6, r * 4.6, 1.1, Color(1.0, 0.8, 0.6), 1.3, vel, Vector3.UP)
	for k: float in [-0.7, 0.7]:
		puff(pos + axis * k * 0.35, r * 1.1, r * 0.3, r * 0.85, 2.6, 1.1, SOOT, 0.95, vel * 0.4, Vector3.UP * 0.15, 0.1)
	puff(pos, r * 1.4, r * 0.4, r * 0.95, 7.0, 0.0, SMOKE.lerp(SOOT, 0.5), 0.5, vel * 0.3, Vector3.UP * 0.3, 1.0)
	for i in 9:
		var l := Later.new()
		l.t = clock + 0.12 + 0.16 * i + _rng.randf() * 0.12
		l.pos = pos + axis * _rng.randf_range(-0.55, 0.55) + _rand_dir() * r * 0.3
		l.vel = vel; l.radius = r * _rng.randf_range(0.22, 0.5)
		_later.append(l)
	sound(&"ship_explode", pos, 8.0, 0.7, 0.1)
	sound(&"explosion", pos, 6.0, 0.55, 0.05)


## Throws the pieces of something that just died. size is its length in metres.
func wreck(pos: Vector3, basis: Basis, size: Vector3, vel: Vector3, paint: Color, count: int, ground: float = -1e5) -> void:
	var length := size.z
	for i in count:
		var local := Vector3(_rng.randf_range(-0.4, 0.4) * size.x, _rng.randf_range(-0.3, 0.4) * size.y, _rng.randf_range(-0.45, 0.45) * size.z)
		var out := (basis * local).normalized() * _rng.randf_range(0.4, 1.0) + _rand_dir() * 0.4
		var speed := _rng.randf_range(5.0, 17.0) * sqrt(length / 12.0)
		var s := length * _rng.randf_range(0.07, 0.2) if i > 2 else length * _rng.randf_range(0.24, 0.36)
		var v := vel * 0.8 + out * speed + (Vector3.UP * speed * 0.8 if ground > -9000.0 else Vector3.ZERO)
		chunk(pos + basis * local, v, s, _rng.randf_range(3.0, 6.0), paint if _rng.randf() < 0.7 else Color(0.2, 0.2, 0.25),
			ground, 16.0 if ground > -9000.0 else 7.0, 0.35 if ground > -9000.0 else 0.45)
		if i < 5 and ground < -9000.0:
			_ember(pos + basis * local, v, s * 0.22, _rng.randf_range(1.6, 2.8))


func emp(pos: Vector3, r: float, vel: Vector3 = Vector3.ZERO) -> void:
	var c := Color(0.37, 0.8, 1.0)
	shell(pos, r * 0.15, r * 1.1, 0.5, 1, c, 1.4, vel)
	glow(Glow.SOFT, pos, r * 0.4, r * 1.1, 0.2, c, 0.8, vel)
	glow(Glow.FLARE, pos, r * 1.0, r * 2.2, 0.3, c, 0.8, vel)
	for i in 2:
		glow(Glow.ARC, pos, r * 0.2, r * 1.25, 0.55, c, 1.2, vel, _rand_dir())
	for i in 5:
		bolt(pos, pos + _rand_dir() * r * _rng.randf_range(0.6, 1.0), 0.12, 0.35, c, 1.0)
	light(pos, r * 5.0, 7.0, 0.4, c)
	sound(&"emp", pos, 3.0, 1.0, 0.05)


func bolt(a: Vector3, b: Vector3, width: float, life: float, color: Color, power: float = 1.4, restrike: float = 22.0) -> void:
	_last_put = clock
	bolts.put(a, b - a, Vector3(width, a.distance_to(b) * 0.16, restrike), Vector3.ZERO, color.srgb_to_linear(), Color(clock, life, _rng.randf(), power))


## Chain lightning through a list of points.
func chain(points: PackedVector3Array, color: Color) -> void:
	for i in points.size() - 1:
		for k in 2:
			bolt(points[i], points[i + 1], 0.55 if k == 0 else 0.22, 0.55, color if k == 0 else Color(1.0, 0.75, 0.9))
		glow(Glow.FLARE, points[i + 1], 5.0, 11.0, 0.45, color, 1.2)
		spark(points[i + 1], Vector3.UP, 45.0, 1.3, 0.08, 0.6, color)
		light(points[i + 1], 50.0, 6.0, 0.5, color)
	if points.size() > 0:
		sound(&"thunder", points[0], 4.0, 1.3, 0.1)


func open_well(pos: Vector3, radius: float, life: float, color: Color) -> void:
	_last_put = clock + life
	for w in _wells:
		if not w.lens.visible:
			w.until = clock + life
			for mi: MeshInstance3D in [w.lens, w.motes]:
				mi.position = pos; mi.visible = true
				var m: ShaderMaterial = mi.material_override
				m.set_shader_parameter(&"born", clock); m.set_shader_parameter(&"life", life)
				m.set_shader_parameter(&"radius", radius); m.set_shader_parameter(&"color", color)
			break
	shell(pos, radius, radius * 0.1, 0.5, 0, color, 1.0)
	light(pos, radius * 1.5, 6.0, life, color)


func close_well(pos: Vector3, radius: float, color: Color) -> void:
	shell(pos, radius * 0.1, radius * 0.9, 0.5, 0, color, 1.8)
	glow(Glow.FLARE, pos, radius * 0.4, radius * 1.2, 0.4, color, 1.4)
	glow(Glow.RING, pos, radius * 0.1, radius * 1.3, 0.6, color, 1.6, Vector3.ZERO, Vector3.UP)
	for i in 3: spark(pos, _rand_dir(), 130.0, 1.2, 0.14, 0.9, color, Vector3.ZERO, 0.0, 2.0)
	light(pos, radius * 2.0, 8.0, 0.4, color)


# ------------------------------------------------------------------ the public effect names (see Combat.fx)
func play(effect: StringName, pos: Vector3, s: float) -> void:
	match effect:
		&"explosion":
			explosion(pos, s if s > 3.0 else 8.0 * s)
		&"big_explosion":
			big_explosion(pos, s if s > 3.0 else 34.0 * s)
		&"spark":
			glow(Glow.SOFT, pos, 0.5 * s, 1.4 * s, 0.12, WARM, 1.0)
			spark(pos, Vector3.UP, 13.0 * sqrt(s), 1.1, 0.03 * sqrt(s), 0.6, Color(1.0, 0.76, 0.42), Vector3.ZERO, 14.0, 1.4)
			sound(&"hull_hit", pos, -10.0, 1.5)
		&"shield_hit":
			glow(Glow.ARC, pos, 0.6 * s, 3.4 * s, 0.35, Color(0.35, 0.8, 1.0), 1.4)
			glow(Glow.SOFT, pos, 1.0 * s, 2.2 * s, 0.14, Color(0.35, 0.8, 1.0), 1.2)
			sound(&"shield_hit", pos)
		&"hull_hit":
			impact(&"autocannon", pos, Vector3.UP, Vector3.ZERO, Color(1.0, 0.76, 0.42))
			sound(&"hull_hit", pos)
		&"emp":
			emp(pos, s if s > 3.0 else 16.0 * s)
		&"smoke":
			puff(pos, 1.6 * s, 0.7 * s, 2.6 * s, 2.6, 0.0, SMOKE, 0.6, Vector3.ZERO, Vector3.UP * 0.6)
		&"water":
			var white := Color(0.75, 0.8, 0.95)
			puff(pos, 1.3 * s, 0.5 * s, 1.8 * s, 0.9, 0.0, white, 0.7, Vector3.UP * 3.0 * s, Vector3.UP * 1.1)
			for i in 2: spark(pos, Vector3.UP, 15.0 * sqrt(s), 0.55, 0.05 * sqrt(s), 1.0, Color(0.55, 0.7, 1.0), Vector3.ZERO, 19.0, 0.8)
			glow(Glow.RING, pos + Vector3.UP * 0.2, 0.5 * s, 5.0 * s, 0.8, Color(0.6, 0.75, 1.0), 0.5, Vector3.ZERO, Vector3.UP)
			sound(&"car_land", pos, -4.0, 0.8)
		&"pickup":
			var gold := Color(1.0, 0.78, 0.35)
			shell(pos, 6.0 * s, 0.8 * s, 0.3, 0, gold, 1.0)
			glow(Glow.SPARKLE, pos, 3.0 * s, 9.0 * s, 0.5, gold, 1.6)
			glow(Glow.RING, pos, 1.0 * s, 8.0 * s, 0.45, gold, 1.2)
			spark(pos, Vector3.UP, 26.0, 1.2, 0.08, 0.8, gold, Vector3.ZERO, -6.0, 2.6)
			sound(&"crate_pickup", pos, 2.0)
		&"warp":
			var violet := Color(0.55, 0.6, 1.0)
			glow(Glow.FLARE, pos, 6.0 * s, 30.0 * s, 0.4, violet, 1.6)
			glow(Glow.RING, pos, 2.0 * s, 26.0 * s, 0.6, violet, 1.6)
			shell(pos, 2.0 * s, 18.0 * s, 0.45, 0, violet, 1.4)
			for i in 2: spark(pos, _rand_dir(), 120.0 * s, 1.2, 0.1, 0.5, violet, Vector3.ZERO, 0.0, 3.0)
			light(pos, 80.0 * s, 6.0, 0.35, violet)
			sound(&"cruise_on", pos, 2.0)
		&"flare": # countermeasures: a fan of slow, very bright embers
			for i in 6:
				var v := (_rand_dir() + Vector3.DOWN * 0.6) * _rng.randf_range(14.0, 26.0)
				_ember(pos, v, 0.35 * s, _rng.randf_range(1.6, 2.4))
				glow(Glow.FLARE, pos, 4.0 * s, 1.5 * s, _rng.randf_range(1.4, 2.0), Color(1.0, 0.7, 0.4), 0.6, v * 0.6)
			light(pos, 60.0, 5.0, 1.0, WARM)
			sound(&"flare", pos)
		_:
			push_warning("Unknown effect '%s'" % effect)
