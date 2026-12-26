extends Node
## Crew-wide wanted level. Host is authoritative; everyone reads. PLACEHOLDER logic, contract signatures.

enum State { CLEAR, PURSUIT, COOLDOWN }

var level := 0                ## 0..5
var progress := 0.0           ## 0..1 towards the next level
var state := State.CLEAR
var evade := 0.0              ## 0..1 cooldown bar while out of sight
var island: StringName = &""  ## where the pursuit is happening


## Any peer. amount is in heat levels (0.2 = a scrape, 1.0 = alarm at a bank).
func add(amount: float, reason: StringName, pos: Vector3) -> void:
	_rpc_add.rpc_id(1, amount, reason, pos)


@rpc("any_peer", "reliable", "call_local")
func _rpc_add(amount: float, _reason: StringName, pos: Vector3) -> void:
	var isl := Db.island_at(pos, 600.0)
	if isl != &"":
		island = isl
	var total := clampf(level + progress + amount, 0.0, 5.0)
	_sync.rpc(int(total), total - int(total), State.PURSUIT if int(total) > 0 else State.CLEAR, 0.0, island)


## Host only: pursuit over (escaped, busted, mission reset).
func clear() -> void:
	_sync.rpc(0, 0.0, State.CLEAR, 0.0, &"")


func reset() -> void:
	level = 0; progress = 0.0; state = State.CLEAR; evade = 0.0; island = &""


func sync_to(peer: int) -> void:
	_sync.rpc_id(peer, level, progress, state, evade, island)


@rpc("authority", "reliable", "call_local")
func _sync(l: int, p: float, s: int, e: float, isl: StringName) -> void:
	var old := state
	level = l; progress = p; state = s as State; evade = e; island = isl
	Events.heat_changed.emit(level, progress)
	if old != state:
		Events.pursuit_state_changed.emit(state)
