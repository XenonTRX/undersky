class_name DangerClouds
extends Node3D
## The four named clouds. Static queries answer "am I in one, and how thick is it" for AI, radar and HUD
## anywhere, even headless. The node draws them, thickens the air around the camera and raises the events.

const EDGE_IN := 0.12   ## density at which you count as inside
const EDGE_OUT := 0.04  ## and at which you have left again

static var current: DangerClouds

var clouds: Dictionary = {}         ## id -> DangerCloud
var inside: StringName = &""        ## cloud the local vehicle is in
var _quality := 2
var _shown := true
var _wind: AudioStreamPlayer


## Cloud containing pos, or &"".
static func cloud_at(pos: Vector3) -> StringName:
	for id: StringName in Db.CLOUDS:
		if density_in(id, pos) > EDGE_IN:
			return id
	return &""


## 0 in clear air, 1 in the thick of it. Thins out a little around the relic at the heart.
static func density_at(pos: Vector3) -> float:
	var best := 0.0
	for id: StringName in Db.CLOUDS:
		best = maxf(best, density_in(id, pos))
	return best


static func density_in(id: StringName, pos: Vector3) -> float:
	var c: Dictionary = Db.CLOUDS[id]
	var q: Vector3 = (pos - c.pos) / float(c.radius)
	if q.length_squared() > 1.7:
		return 0.0
	var d := smoothstep(0.03, -0.17, CloudShapes.sdf(id, q)) * lerpf(0.55, 1.0, smoothstep(0.05, 0.20, q.length()))
	return maxf(d, CloudShapes.throat(q) * 0.7) if id == &"pale_maw" else d


func _enter_tree() -> void: current = self
func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	add_to_group(&"danger_clouds")
	process_priority = 900 # after cameras, before SkyRig
	for id: StringName in Db.CLOUDS:
		var c := DangerCloud.new()
		c.setup(id)
		add_child(c)
		clouds[id] = c
		var r := Relic.new()
		r.setup(c.def.relic, c)
		add_child(r)
		r.position = c.def.pos
	var hazards := CloudHazards.new()
	hazards.name = "Hazards" # RPCs find it by path
	add_child(hazards)
	add_child(StaticVeil.new())
	_wind = AudioStreamPlayer.new()
	_wind.bus = &"SFX"
	_wind.stream = Sfx.stream(&"cloud_wind")
	_wind.volume_db = -60.0
	add_child(_wind)
	_quality = int(Settings.get_v(&"quality"))
	Settings.changed.connect(func(key: StringName) -> void:
		if key == &"quality": _quality = int(Settings.get_v(&"quality")))


func set_visuals(on: bool) -> void:
	_shown = on


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var pos := cam.global_position
	var best := 0.0
	var where: DangerCloud = null
	for c: DangerCloud in clouds.values():
		c.update(delta, pos, _quality)
		var d := density_in(c.id, pos)
		if d > best:
			best = d
			where = c
	for c: DangerCloud in clouds.values():
		c.visible = _shown and (best < 0.85 or c == where) # the others are lost in the murk
	if _wind.stream:
		_wind.volume_db = linear_to_db(maxf(best * 0.7, 0.001))
		if best > 0.01 and not _wind.playing: _wind.play()
		elif best <= 0.01 and _wind.playing: _wind.stop()
	if SkyRig.current:
		if where:
			SkyRig.current.set_murk(best, where.look.inside, where.look.visibility, where.look.light)
		else:
			SkyRig.current.set_murk(0.0, SkyRig.FOG_COLOR, 150.0, 1.0)


func _physics_process(_delta: float) -> void:
	var v := Game.vehicle()
	var now := &""
	if v and is_instance_valid(v):
		now = cloud_at(v.global_position)
		if now == &"" and inside != &"" and density_in(inside, v.global_position) > EDGE_OUT:
			now = inside # hysteresis: skimming the edge must not flap
	if now == inside:
		return
	var old := inside
	inside = now
	if old != &"":
		Events.danger_cloud_exited.emit(old)
	if now != &"":
		Events.danger_cloud_entered.emit(now)
