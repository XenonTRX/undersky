extends Node
## Chooses the track from what is going on. Several things can want music at once; the most urgent wins, and a
## calmer track has to stay wanted for a few seconds before it takes over, so scrapes don't flap the score.

const CALM_DOWN := 6.0
const HOSTILE_RANGE := 1800.0
const DUCK_DB := -7.0

var _playing := &""
var _pending := &""
var _since := 0.0
var _tick := 0.0
var _finale := false
var _cloud := &""
var _garage := false
var _duck := 0.0
const URGENCY := {&"finale": 9, &"race": 8, &"island_chase": 7, &"combat": 6, &"garage": 5, &"heist": 4, &"cloud": 3, &"island_cruise": 1, &"flight": 1, &"menu": 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.danger_cloud_entered.connect(func(id: StringName) -> void: _cloud = id)
	Events.danger_cloud_exited.connect(func(_id: StringName) -> void: _cloud = &"")
	Events.open_menu.connect(func(m: StringName, _c: Dictionary) -> void: _garage = _garage or m in [&"garage_car", &"garage_ship", &"hangar"])
	Events.menu_closed.connect(func(_m: StringName) -> void: _garage = false)


func _process(delta: float) -> void:
	var talking := not Radio.current.is_empty()
	_duck = move_toward(_duck, DUCK_DB if talking else 0.0, delta * 24.0)
	var bus := AudioServer.get_bus_index(&"Music")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(Settings.get_v(&"vol_music")), 0.0001)) + _duck)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	var want := _wanted()
	if want == _playing:
		_pending = &""
		return
	if want != _pending:
		_pending = want
		_since = Time.get_ticks_msec() / 1000.0
	var calmer: bool = URGENCY.get(want, 0) < URGENCY.get(_playing, 0)
	if not calmer or _playing in [&"menu", &"garage"] or Time.get_ticks_msec() / 1000.0 - _since > CALM_DOWN:
		_playing = want
		_pending = &""
		Sfx.music(want)


func _wanted() -> StringName:
	if Game.world == null or Game.player == null:
		return &"menu"
	var finale: bool = Missions.active.get("id", &"") == &"keystone"
	var hot := 0.0
	if Races.running():
		Sfx.music_intensity(1.0)
		return &"race"
	if Game.player.mode == PlayerController.Mode.DRIVING:
		if Heat.state != Heat.State.CLEAR:
			Sfx.music_intensity(1.0 if Heat.state == Heat.State.PURSUIT else 0.25)
			return &"finale" if finale else &"island_chase"
		Sfx.music_intensity(clampf(Game.player.speed() / 45.0, 0.3, 1.0))
		if _garage: return &"garage"
		return &"heist" if not Missions.active.is_empty() else &"island_cruise"
	hot = _threat()
	if hot > 0.0:
		Sfx.music_intensity(hot)
		return &"finale" if finale else &"combat"
	if _garage: return &"garage"
	Sfx.music_intensity(1.0)
	return &"cloud" if _cloud != &"" else &"flight"


## 0 = nobody after us, 1 = surrounded.
func _threat() -> float:
	var me := Game.player.ship
	if me == null or not is_instance_valid(me) or me.state != Ship.State.FLYING:
		return 0.0
	var n := 0.0
	for s: Ship in Entities.all_of(&"ship"):
		if s != me and s.state != Ship.State.DEAD and Tuning.hostile(s.faction, me.faction, Heat.level):
			if s.global_position.distance_to(me.global_position) < HOSTILE_RANGE: n += 0.35
	return minf(n, 1.0)
