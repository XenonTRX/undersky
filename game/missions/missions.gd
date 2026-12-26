extends Node
## Heists, contracts and the story. Host runs the active mission; the crew shares it. PLACEHOLDER.
##
## mission: {id, title, giver (character id), kind, island, payout, tier, brief, story: bool}
## objective: {text, kind: goto|steal|hack|chase|escape|kill|deliver|land, island, pos: Vector3 or null,
##             entity: int, progress: 0..1, time_left: float or -1}

var active: Dictionary = {}
var objective: Dictionary = {}
var loot := 0                   ## credits' worth of cargo aboard, lost if you die


func offers(_island_id: StringName) -> Array: return []
func accept(_mission_id: StringName) -> bool: return false
func abandon() -> void: pass
func reset() -> void:
	active = {}; objective = {}; loot = 0
func sync_to(_peer: int) -> void: pass
