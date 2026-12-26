extends Node
## Global signal bus. Systems talk to each other through here so they never need direct references.
## Everything emitted here is LOCAL to this peer; networking happens before the signal is raised.

@warning_ignore_start("unused_signal")
# --- player
signal player_mode_changed(mode: int)                       ## PlayerController.Mode
signal player_vehicle_changed(entity: Node3D)
signal interact_prompt(text: String, hold_ratio: float)     ## empty text hides the prompt
signal target_changed(entity: Node3D)                       ## local player's locked target, or null
signal landed(island_id: StringName, pad: Node3D)
signal launched(island_id: StringName)
signal island_entered(island_id: StringName)
signal island_left(island_id: StringName)
# --- entities
signal entity_spawned(entity: Node3D)
signal entity_despawned(entity_id: int)
signal entity_damaged(entity_id: int, amount: float, source_id: int, pos: Vector3)
signal entity_destroyed(entity_id: int, killer_id: int)
# --- law
signal heat_changed(level: int, progress: float)
signal pursuit_state_changed(state: int)                    ## Heat.State
signal crime_committed(kind: StringName, pos: Vector3)
signal busted
# --- missions / races
signal offers_changed
signal mission_started(mission: Dictionary)
signal objective_changed(objective: Dictionary)             ## {} clears it
signal mission_completed(mission: Dictionary, payout: int)
signal mission_failed(mission: Dictionary, reason: String)
signal race_countdown(n: int)                               ## 3,2,1,0 = GO
signal race_updated(state: Dictionary)
signal race_finished(result: Dictionary)
# --- driving flavour
signal drift_scored(points: int, total: int)
signal near_miss
signal airtime(seconds: float)
# --- world
signal danger_cloud_entered(cloud_id: StringName)
signal danger_cloud_exited(cloud_id: StringName)
signal relic_found(relic_id: StringName)
# --- ui
signal notify(text: String, kind: StringName)               ## kind: info | good | bad | money
signal credits_changed(total: int, delta: int)
signal loadout_changed
signal radio_started(line: Dictionary)
signal radio_finished
signal open_menu(menu: StringName, context: Dictionary)     ## garage_car | garage_ship | jobs | map | pause | ...
signal menu_closed(menu: StringName)
signal world_loading(progress: float, text: String)
signal world_ready
signal roster_changed
@warning_ignore_restore("unused_signal")
