class_name Chatter
extends RefCounted
## The police band. Host only: decides whether anything is worth saying, words it from what is really going on, and sends it
## to everyone. A line is dropped rather than queued when somebody else is talking, unless it matters.

var boss: GroundDirector


func _init(d: GroundDirector) -> void:
	boss = d


func state(_from: int, _to: int, _who: Array) -> void: pass
func crime(_what: StringName, _s: Pursuit.Suspect) -> void: pass
func say(_what: StringName, _s: Pursuit.Suspect = null, _info: Dictionary = {}) -> void: pass
