class_name RaceTracker
extends RefCounted
## Follows one car along a course: how far it has come, which checkpoint is next, when it finished. Progress can only
## grow through the next checkpoint, so cutting across town gets you nowhere until you go back for the one you missed.

var course: RaceCourse
var run := 0.0             ## metres since the start line; never beyond a gate that was not taken
var across := 0.0          ## metres right of the centre line
var above := 0.0           ## height over the road
var gate := 0              ## index of the next checkpoint, counted over all laps
var finished := false
var finish_time := 0.0
var off_road := false      ## wheels beyond the kerb
var lost := false          ## nowhere near the route
var wrong_way := false
var missed := false        ## drove past the next gate without going through it
var _ahead := -INF         ## signed distance to the next gate's plane last tick
var _back := 0.0
var _scan := 0


func _init(c: RaceCourse, start_run: float = -10.0) -> void:
	course = c; run = start_run


func lap() -> int: return clampi(gate / course.gates.size(), 0, course.laps - 1) + 1
func s() -> float: return run + course.start_s


## Where a car that needs putting back on the road should go: short of the gate it still has to take.
func rescue_run(back: float = 6.0) -> float:
	var from := maxf(run - back, course.gate_run(gate - 1) + 2.0 if gate > 0 else -14.0)
	return minf(from, course.gate_run(gate) - 26.0)


## After a teleport: believe this position, keep the gates.
func moved_to(new_run: float) -> void:
	run = new_run; _ahead = -INF; _back = 0.0; wrong_way = false; missed = false


## Returns the number of gates taken this tick (0 or 1). now = race clock at the end of this tick.
func update(pos: Vector3, vel: Vector3, now: float, dt: float) -> int:
	if finished: return 0
	var lo := maxf(course.gate_run(gate - 1) - 45.0, -60.0 - course.start_s if course.track.closed else -course.start_s)
	var hi := course.gate_run(gate) + 14.0
	_scan += 1
	var wide := lost or _scan % 20 == 0
	var from := lo if wide else maxf(run - 14.0, lo)
	var to := hi if wide else minf(run + 34.0, hi)
	var at := course.track.locate(pos, from + course.start_s, maxf(to, from + 8.0) + course.start_s)
	run = at.x - course.start_s; across = at.y; above = at.z
	var i := course.track.index(at.x)
	var half := course.track.half[i]
	# beside a rounded-off junction the tarmac reaches further than the lane does
	var reach := maxf(half, maxf(course.track.right[i], -course.track.left[i]) + RaceTrack.MARGIN)
	off_road = absf(across) > reach + 0.6 and not course.track.air[i]
	lost = absf(across) > half + 24.0 or absf(above) > 14.0
	var fwd := course.track.forward(at.x)
	var along := vel.dot(fwd)
	_back = _back + dt if along < -4.0 else maxf(_back - dt * 3.0, 0.0)
	wrong_way = _back > 0.9
	var g := course.gate(gate)
	var to_gate: Vector3 = pos - g.pos
	var ahead := to_gate.dot(g.fwd)
	var taken := 0
	if _ahead < 0.0 and ahead >= 0.0 and ahead - _ahead < 30.0:
		if absf(to_gate.dot(g.right)) < float(g.half) + 9.0 and absf(to_gate.y) < 12.0:
			gate += 1; taken = 1; missed = false
			if gate >= course.gate_count():
				finished = true
				finish_time = now - dt * ahead / maxf(ahead - _ahead, 0.001)
				run = course.total
			g = course.gate(gate)
			ahead = (pos - (g.pos as Vector3)).dot(g.fwd)
		elif to_gate.length() < 70.0: missed = true
	if missed and ahead < -20.0: missed = false
	_ahead = ahead
	return taken
