extends Node
## Street races, drift trials and time attacks. Host runs the clock; the crew can race together. PLACEHOLDER.
##
## race: {id, island, name, kind: circuit|sprint|drift|outrun, laps, buy_in, prize, tier, points: PackedVector3Array}
## state (Events.race_updated): {phase: idle|countdown|running|done, position, racers, lap, laps, checkpoint, checkpoints,
##        next_pos: Vector3, time, drift_score}

var state: Dictionary = {phase = "idle"}


func list(_island_id: StringName) -> Array: return []
func start(_race_id: StringName) -> bool: return false
func quit() -> void: pass
func running() -> bool: return state.get("phase", "idle") in ["countdown", "running"]
func reset() -> void: state = {phase = "idle"}
func sync_to(_peer: int) -> void: pass
