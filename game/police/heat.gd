extends Node
## Crew-wide wanted level. The host decides; everyone reads.
##
## CLEAR -> crimes add up -> PURSUIT while the law has eyes on somebody -> COOLDOWN when it does not (evade fills) -> CLEAR.
## Whoever looks for the crew, on the road or in the air, calls Heat.sight() each time it sees them. That is all it takes to
## keep a pursuit alive, so ground units and Lancers hand over to each other without knowing about it.
##
## For the air side: `level`, `state`, `airborne`, `last_seen`, air_targets(), and sight(pos) from every ship that sees a target.

enum State { CLEAR, PURSUIT, COOLDOWN }

const LOST_AFTER := 2.6             ## s without a sighting before the search begins
const LOST_AFTER_AIR := 12.0        ## Lancers need time to get there
const HEAD_START: Array[float] = [8.0, 8.0, 8.0, 12.0, 17.0, 20.0] ## s after the first alarm in which they know where you went anyway
const COOL_TIME: Array[float] = [6.0, 9.0, 13.0, 17.0, 21.0, 26.0] ## s out of sight to be forgotten, by level
const FINE_PER_LEVEL := 400
const PETTY_DECAY := 0.012          ## progress lost per second while nobody is after us

var level := 0                ## 0..5
var progress := 0.0           ## 0..1 towards the next level
var state := State.CLEAR
var evade := 0.0              ## 0..1 cooldown bar while out of sight
var island: StringName = &""  ## where the pursuit is happening
var bust := 0.0               ## 0..1 how close the LOCAL player's car is to being arrested
var last_seen := Vector3.ZERO ## last place the law saw anyone; centre of the search
var airborne := false         ## no wanted crew on the ground any more: the sky's problem now
# --- host only
var cooling := 1.0            ## how much faster than usual we are being forgotten: hideouts, jammers
var pursuit_time := 0.0
var creep := 0.0              ## levels per second a pursuit escalates by itself; set by the ground director
var creep_cap := 3.0
var _unseen := 0.0
var _grace := 0.0
var _calm := 0.0
var _sent := 0.0
var _tick := 0.0


## Any peer. amount is in heat levels (0.2 = a scrape, 1.0 = alarm at a bank). Crimes on lawless islands do not count, except
## with the reason &"lancers": somebody there sent for the law, and it comes by air.
func add(amount: float, reason: StringName, pos: Vector3) -> void:
	_rpc_add.rpc_id(1, amount, reason, pos)


@rpc("any_peer", "reliable", "call_local")
func _rpc_add(amount: float, reason: StringName, pos: Vector3) -> void:
	if not Net.is_host(): return
	var isl := Db.island_at(pos, 600.0)
	if isl != &"":
		if int(Db.ISLANDS[isl].police) > 0: island = isl
		elif reason != &"lancers": return
	var total := clampf(level + progress + amount, 0.0, 5.0)
	var to := State.PURSUIT if int(total) > 0 else State.CLEAR
	_calm = 0.0
	if to == State.PURSUIT:
		last_seen = pos
		_unseen = 0.0
		_grace = maxf(_grace, HEAD_START[int(total)] if state == State.CLEAR else 2.0)
		if state == State.CLEAR: pursuit_time = 0.0
	_sync.rpc(int(total), total - int(total), to, 0.0, island)
	_rpc_crime.rpc(reason, pos)
	if GroundDirector.instance: GroundDirector.instance.on_crime(reason, pos)


@rpc("authority", "reliable", "call_local")
func _rpc_crime(reason: StringName, pos: Vector3) -> void:
	Events.crime_committed.emit(reason, pos)


## Host only: somebody from the law can see a wanted crew vehicle at pos right now.
func sight(pos: Vector3) -> void:
	last_seen = pos
	_unseen = 0.0
	var isl := Db.island_at(pos, 600.0)
	# The law does not patrol lawless islands and will not follow you onto one, unless the trouble began in open sky.
	if isl == &"" or (island != &"" and int(Db.ISLANDS[isl].police) == 0): isl = island
	if state == State.COOLDOWN or (isl != island and state == State.PURSUIT):
		_sync.rpc(level, progress, State.PURSUIT, 0.0, isl)


## Host only: pursuit over (escaped, busted, mission reset).
func clear() -> void:
	_grace = 0.0; _unseen = 0.0; pursuit_time = 0.0
	_sync.rpc(0, 0.0, State.CLEAR, 0.0, &"")


func reset() -> void:
	level = 0; progress = 0.0; state = State.CLEAR; evade = 0.0; island = &""; bust = 0.0; airborne = false
	_grace = 0.0; _unseen = 0.0; pursuit_time = 0.0; cooling = 1.0


func sync_to(peer: int) -> void:
	_sync.rpc_id(peer, level, progress, state, evade, island)


## Crew ships in the air, wherever they are. Lancers want these while level > 0.
func air_targets() -> Array[Ship]:
	var out: Array[Ship] = []
	for s: Ship in Entities.all_of(&"ship"):
		if s.owner_peer != 0 and s.state != Ship.State.DEAD and s.state != Ship.State.LANDED: out.append(s)
	return out


func cool_time() -> float: return COOL_TIME[clampi(level, 0, 5)]


@rpc("authority", "reliable", "call_local")
func _sync(l: int, p: float, s: int, e: float, isl: StringName) -> void:
	var old := state; var was := level; var had := progress
	level = l; progress = p; state = s as State; evade = e; island = isl
	if l > was: Sfx.play(&"heat_up")
	if was != l or not is_equal_approx(had, p): Events.heat_changed.emit(level, progress)
	if old != state:
		Events.pursuit_state_changed.emit(state)


@rpc("authority", "unreliable_ordered", "call_local")
func _sync_bars(p: float, e: float, seen: Vector3, air: bool) -> void:
	evade = e; last_seen = seen; airborne = air
	if absf(p - progress) > 0.001:
		progress = p
		Events.heat_changed.emit(level, progress)


@rpc("authority", "reliable", "call_local")
func _rpc_escaped() -> void:
	Profile.bump("escapes")
	Sfx.play(&"heat_clear")
	Events.notify.emit("Lost them", &"good")


# ------------------------------------------------------------------ host: the state machine
func _physics_process(dt: float) -> void:
	if Game.world == null or not Net.is_host(): return
	_tick += dt
	if _tick < 0.1: return
	if airborne: _ask_the_lancers()
	step(_tick)
	_tick = 0.0
	_sent += 0.1
	if _sent >= 0.2 and (state != State.CLEAR or progress > 0.0):
		_sent = 0.0
		airborne = level > 0 and _nobody_on_the_ground()
		_sync_bars.rpc(progress, evade, last_seen, airborne)


## In the air LawWing decides when they have lost us, and clears the Heat itself. As long as it has contact we are not being forgotten.
func _ask_the_lancers() -> void:
	var sky := AirDirector.instance
	if not is_instance_valid(sky) or sky.law == null or not sky.law.active or not sky.law.contact: return
	var flying := air_targets()
	if not flying.is_empty(): sight(flying[0].global_position)


func step(dt: float) -> void:
	match state:
		State.CLEAR:
			_calm += dt
			if progress > 0.0 and _calm > 8.0:
				progress = maxf(progress - PETTY_DECAY * dt, 0.0)
				if progress == 0.0: _sync.rpc(level, 0.0, state, 0.0, island)
		State.PURSUIT:
			pursuit_time += dt
			_unseen += dt
			_grace -= dt
			if creep > 0.0 and _unseen < 1.0 and level + progress < creep_cap:
				var total := minf(level + progress + creep * dt, creep_cap)
				if int(total) != level: _sync.rpc(int(total), total - int(total), state, 0.0, island)
				else: progress = total - int(total)
			if _grace <= 0.0 and _unseen > (LOST_AFTER_AIR if airborne else LOST_AFTER):
				_sync.rpc(level, progress, State.COOLDOWN, 0.0, island)
		State.COOLDOWN:
			evade += dt * cooling / cool_time()
			if evade >= 1.0:
				_rpc_escaped.rpc()
				clear()


func _nobody_on_the_ground() -> bool:
	for c: Car in Entities.all_of(&"car"):
		if c.owner_peer != 0 and not c.dead: return false
	return not air_targets().is_empty()


# ------------------------------------------------------------------ busted
## Host: tell a player how close they are to being arrested.
func set_bust(peer: int, amount: float) -> void:
	_rpc_bust.rpc_id(peer, amount)


@rpc("authority", "unreliable_ordered", "call_local")
func _rpc_bust(amount: float) -> void:
	bust = amount


## Host: this player is done. The rest of the crew stays wanted.
func arrest(peer: int) -> void:
	_rpc_busted.rpc_id(peer, FINE_PER_LEVEL * maxi(level, 1))


@rpc("authority", "reliable", "call_local")
func _rpc_busted(fine: int) -> void:
	bust = 0.0
	var pay := mini(fine, Profile.credits())
	Profile.earn(-pay)
	Profile.bump("busted")
	Missions.loot = 0
	Sfx.play(&"busted")
	Events.busted.emit()
	Events.notify.emit("Busted: -%d cr" % pay, &"bad")
	if Game.player: Game.player.force_respawn(3.5)


# ------------------------------------------------------------------ the ground director's line to every peer
## Heat is an autoload, so its path is the same everywhere even while worlds come and go.
func to_all(what: StringName, args: Array = []) -> void:
	_rpc_ground.rpc(what, args)


@rpc("authority", "reliable", "call_local")
func _rpc_ground(what: StringName, args: Array) -> void:
	if GroundDirector.instance: GroundDirector.instance.on_net(what, args)


## Any peer -> host.
func to_host(what: StringName, args: Array = []) -> void:
	_rpc_ask.rpc_id(1, what, args)


@rpc("any_peer", "reliable", "call_local")
func _rpc_ask(what: StringName, args: Array) -> void:
	if not Net.is_host() or GroundDirector.instance == null: return
	var from := multiplayer.get_remote_sender_id()
	GroundDirector.instance.on_ask(from if from != 0 else 1, what, args)
