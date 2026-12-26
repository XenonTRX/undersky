class_name RaceGates
extends Node
## Everything a racer sees of the course: gates, arrows, corner chevrons, the finish. Local to each peer.


func show_course(_c: RaceCourse) -> void: pass
func update(_t: RaceTracker) -> void: pass
func celebrate() -> void: pass
func clear() -> void: pass
