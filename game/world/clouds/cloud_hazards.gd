class_name CloudHazards
extends Node
## What the clouds do to you. The host decides what happens, where and when, and tells everyone; each peer
## shows it and works out what it does to the ships it simulates, so a dodge on your screen is a dodge.

const WAKE_MARGIN := 900.0              ## creatures appear when a crew ship is this close to a cloud's edge
const SLEEP_AFTER := 25.0
const POPULATION := {
	&"weeping_choir": {&"chorister": 2},
	&"rust_veil": {&"mine": 24, &"scrapmoth": 2},
	&"pale_maw": {&"leviathan": 1},
	&"blackglass": {&"splinter": 3},
}
const RESPAWN := {&"mine": 12.0, &"chorister": 60.0, &"scrapmoth": 60.0, &"splinter": 45.0, &"leviathan": 600.0}
const DRAIN := 21.0                     ## energy/s anywhere properly inside Blackglass; a stock reactor makes 15
const SURGE_DRAIN := 34.0
const SURGE_SHOCK := 380.0               ## what a surge does to a ship that is burning or cruising when it breaks
const SHIELD_SAP := 0.9                 ## shield lost per unit of energy it could not get

static var _noise: Dictionary = {}      ## ship entity id -> 0..1

var _awake: Dictionary = {}             ## cloud -> s since a crew ship was near
var _live: Dictionary = {}              ## cloud -> {species -> Array of entity ids}
var _due: Dictionary = {}               ## [cloud, species] -> time a replacement may appear
var _bolt_in := 2.0
var _surge_in := 6.0
var _now := 0.0
var _rng := RandomNumberGenerator.new()
var _noise_t := 0.0


## How loud a ship is to things that listen: 0 drifting .. 1 cruising or firing.
static func noise_of(s: Ship) -> float:
	var n := 0.30 * clampf(s.speed() / Tuning.SHIP_SPEED, 0.0, 1.0)
	if s.input.boost:
		n = maxf(n, 0.75)
	if s.cruise != Ship.Cruise.OFF:
		n = 1.0
	return maxf(n, float(_noise.get(s.entity_id, 0.0)))


func _ready() -> void:
	_rng.randomize() # only the host's rolls count, and they are sent
	_noise.clear()


func _physics_process(delta: float) -> void:
	_now += delta
	_report_noise(delta)
	_drain(delta)
	if not Net.is_host():
		return
	var crew := CreatureBody.prey(Vector3.ZERO, INF)
	_populate(crew, delta)
	_lightning(crew, delta)
	_static_surges(crew, delta)


func _everyone(method: StringName, args: Array) -> void:
	for p: int in Net.ready_peers():
		callv(&"rpc_id", [p, method] + args)
	callv(method, args)


# ------------------------------------------------------------------ noise
## Only a ship's own peer knows it is firing, so everybody tells the host how loud they are.
func _report_noise(delta: float) -> void:
	_noise_t -= delta
	for id: int in _noise:
		_noise[id] = maxf(float(_noise[id]) - delta * 0.5, 0.0)
	if _noise_t > 0.0:
		return
	_noise_t = 0.25
	var v := Game.vehicle() as Ship
	if v and (v.input.fire or v.input.missile) and DangerClouds.density_at(v.global_position) > 0.0:
		if Net.is_host(): _rpc_noise(v.entity_id, 0.9)
		else: _rpc_noise.rpc_id(1, v.entity_id, 0.9)


@rpc("any_peer", "unreliable")
func _rpc_noise(ship_id: int, level: float) -> void:
	_noise[ship_id] = clampf(level, 0.0, 1.0)


# ------------------------------------------------------------------ who lives where (host)
func _populate(crew: Array, delta: float) -> void:
	for cloud: StringName in POPULATION:
		var c: Dictionary = Db.CLOUDS[cloud]
		var close := crew.any(func(p: Array) -> bool: return (p[0] as Ship).global_position.distance_to(c.pos) < float(c.radius) + WAKE_MARGIN)
		_awake[cloud] = 0.0 if close else float(_awake.get(cloud, INF)) + delta
		var live: Dictionary = _live.get_or_add(cloud, {})
		if float(_awake[cloud]) > SLEEP_AFTER:
			for species: StringName in live:
				for id: int in live[species]:
					Entities.despawn(id)
			live.clear()
			continue
		for species: StringName in POPULATION[cloud]:
			var ids: Array = live.get_or_add(species, [])
			for id: int in ids.duplicate():
				var e := Entities.get_entity(id)
				if e == null or (e as Creature).state == Ship.State.DEAD:
					ids.erase(id)
					_due[[cloud, species]] = _now + float(RESPAWN[species])
			var fresh := ids.is_empty() and not _due.has([cloud, species])
			while ids.size() < int(POPULATION[cloud][species]) and (fresh or _now >= float(_due.get([cloud, species], 0.0))):
				var at := _place(c, species, crew)
				var e := Entities.spawn(&"creature", {species = species, cloud = cloud, seed = _rng.randi() % 100000, xform = at})
				if e == null:
					return # world is still being bound
				ids.append(e.entity_id)
				if not fresh:
					_due[[cloud, species]] = _now + float(RESPAWN[species])
			if not _due.has([cloud, species]):
				_due[[cloud, species]] = 0.0


## Somewhere inside the visible cloud, not on top of anyone.
func _place(c: Dictionary, species: StringName, crew: Array) -> Transform3D:
	var id: StringName = Db.CLOUDS.find_key(c)
	var best := Vector3(c.pos)
	for attempt in 24:
		var dir := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		var p: Vector3 = c.pos + dir * float(c.radius) * (0.42 if species == &"leviathan" else _rng.randf_range(0.12, 0.62) if species == &"mine" else _rng.randf_range(0.14, 0.85))
		if species == &"leviathan":
			p.y = c.pos.y - 60.0
		if DangerClouds.density_in(id, p) < 0.3:
			continue
		best = p
		if crew.all(func(q: Array) -> bool: return (q[0] as Ship).global_position.distance_to(p) > 240.0):
			break
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), best)


# ------------------------------------------------------------------ lightning (Weeping Choir, a little in the others)
func _lightning(crew: Array, delta: float) -> void:
	_bolt_in -= delta
	if _bolt_in > 0.0:
		return
	_bolt_in = 0.4
	var marks := crew.filter(func(p: Array) -> bool: return DangerClouds.density_in(&"weeping_choir", (p[0] as Ship).global_position) > 0.25)
	if marks.is_empty():
		return
	var s: Ship = marks[_rng.randi() % marks.size()][0]
	# Speed gathers charge: hurrying through the Choir only makes it sing more.
	_bolt_in = lerpf(3.8, 0.95, clampf(s.speed() / Tuning.BOOST_SPEED, 0.0, 1.0)) * _rng.randf_range(0.75, 1.3) / sqrt(marks.size())
	# Aimed at where you will be if you do nothing about it.
	var at := s.global_position + s.velocity() * CloudBolt.TELL + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 13.0
	_everyone(&"_rpc_strike", [&"weeping_choir", at, _rng.randi()])


@rpc("authority", "reliable")
func _rpc_strike(cloud: StringName, at: Vector3, seed_value: int) -> void:
	var b := CloudBolt.new()
	b.setup(cloud, at, seed_value)
	add_child(b)


# ------------------------------------------------------------------ static (Blackglass)
func _drain(delta: float) -> void:
	for s: Node3D in Entities.all_of(&"ship"):
		if s.is_multiplayer_authority() and s.state == Ship.State.FLYING:
			var d := DangerClouds.density_in(&"blackglass", s.global_position)
			if d > 0.05:
				_sap(s, DRAIN * smoothstep(0.05, 0.4, d) * delta)


## The static drinks from the reactor. When that is dry it starts on the shield, so burning it all on speed is no way through.
func _sap(s: Ship, amount: float) -> void:
	s.shield = maxf(s.shield - maxf(amount - s.energy, 0.0) * SHIELD_SAP, 0.0)
	s.energy = maxf(s.energy - amount, 0.0)


func _static_surges(crew: Array, delta: float) -> void:
	_surge_in -= delta
	if _surge_in > 0.0:
		return
	_surge_in = _rng.randf_range(5.0, 9.0)
	if crew.any(func(p: Array) -> bool: return DangerClouds.density_in(&"blackglass", (p[0] as Ship).global_position) > 0.15):
		_everyone(&"_rpc_surge", [_rng.randi()])


@rpc("authority", "reliable")
func _rpc_surge(seed_value: int) -> void:
	StaticVeil.surge(seed_value)
	await get_tree().create_timer(StaticVeil.TELL, false, true).timeout
	for s: Node3D in Entities.all_of(&"ship"):
		if s.is_multiplayer_authority() and s.state == Ship.State.FLYING:
			var d := DangerClouds.density_in(&"blackglass", s.global_position)
			if d > 0.15:
				var k := smoothstep(0.05, 0.4, d)
				_sap(s, SURGE_DRAIN * k)
				# Hot engines are a lightning rod. Ease off when the picture tears and it passes over you.
				var shock := SURGE_SHOCK * k * smoothstep(0.17, 0.6, noise_of(s))
				if shock > 5.0:
					Entities.damage(s.entity_id, {amount = shock, source = 0, pos = s.global_position, type = &"lightning", dir = Vector3.UP})
	if DangerClouds.current:
		var c: DangerCloud = DangerClouds.current.clouds[&"blackglass"]
		c.flash_at(c.position + Vector3(sin(seed_value * 0.7), cos(seed_value * 1.3) * 0.4, cos(seed_value * 0.9)) * float(c.def.radius) * 0.3, 3.0, 0.6)
