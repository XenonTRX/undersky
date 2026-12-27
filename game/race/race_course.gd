class_name RaceCourse
extends RefCounted
## One event ready to run: its road, checkpoints and grid. "run" is metres raced since the start line, laps included;
## it goes from 0 to total. s is RaceTrack's own distance (run + start_s).

const GATE_GAP_MAX := 340.0
const GATE_GAP_MIN := 120.0

var spec: Dictionary = {}
var track: RaceTrack
var start_s := 0.0
var total := 0.0
var laps := 1
var lap_length := 0.0
## Checkpoints of one lap in order; the last one is the finish line. {run, s, pos, fwd, right, half}
var gates: Array[Dictionary] = []


## gated = false: just the road, with nothing but its end to reach.
static func make(p_spec: Dictionary, trace: Dictionary, gated := true) -> RaceCourse:
	var c := RaceCourse.new()
	c.spec = p_spec
	c.track = RaceTrack.build(trace.points, trace.halves, p_spec.loop, trace.gaps, trace.caps)
	c.start_s = trace.start_s
	c.laps = int(p_spec.laps)
	# lengths change a little when junctions are rounded off
	c.lap_length = c.track.length if p_spec.loop else float(trace.finish_s) - c.start_s
	c.total = c.lap_length * c.laps
	if gated: c._place_gates()
	else: c._add_gate(c.total + c.start_s)
	return c


func _place_gates() -> void:
	var at: Array[float] = []
	for c in track.corners:
		if c.angle < 0.75: continue
		var r: float = c.to + 24.0 - start_s
		if r < 90.0 or r > lap_length - 80.0: continue
		if not at.is_empty() and r - at[-1] < GATE_GAP_MIN:
			# two corners in a row: one gate after both, unless the first would then be easy to skip
			if r - at[-1] < 70.0: at[-1] = r
			continue
		at.append(r)
	at.append(lap_length)
	var full: Array[float] = []; var prev := 0.0
	for r in at:
		var parts := ceili((r - prev) / GATE_GAP_MAX)
		for k in range(1, parts): full.append(prev + (r - prev) * k / parts)
		full.append(r); prev = r
	for r in full:
		var s := r + start_s
		for tries in 60: # never over a gap, nor where cars are still coming down
			if (track.air[track.index(s)] == 0 and track.air[track.index(s - 30.0)] == 0) or r == lap_length: break
			s += 8.0
		if not gates.is_empty() and s - start_s < float(gates[-1].run) + 50.0: continue
		_add_gate(s)


func _add_gate(s: float) -> void:
	gates.append({run = s - start_s, s = s, pos = track.centre_at(s), fwd = track.forward(s), right = track.right_at(s), half = track.half_at(s)})


func gate_count() -> int: return gates.size() * laps
func gate(i: int) -> Dictionary: return gates[i % gates.size()]
func gate_run(i: int) -> float: return -INF if i < 0 else (i / gates.size()) * lap_length + float(gates[i % gates.size()].run)


## Grid slot i, 0 = pole. Two by two, staggered, noses behind the line.
func grid(i: int) -> Transform3D:
	var s := start_s - 6.0 - (i / 2) * 9.0 - (i % 2) * 4.0
	var w := clampf(track.half_at(s) * 0.44, 1.7, 3.4)
	return track.pose(s, w if i % 2 else -w)


func start_pose() -> Transform3D: return track.pose(start_s)


## Where a car at `run` should be put back on the road, already moving.
func reset_pose(run: float, across: float = 0.0) -> Transform3D:
	var s := run + start_s
	for tries in 60:
		if track.air[track.index(s)] == 0: break
		s -= 6.0 # back to the run-up of a jump
	if track.air[track.index(s - 4.0)] or track.air[track.index(s + 60.0)]: s = maxf(s - 70.0, 0.0 if not track.closed else s - 70.0)
	return track.pose(s, clampf(across, track.left[track.index(s)], track.right[track.index(s)]), 0.15)


## Best stock-Stray time over the whole thing for someone who is very good at it; medals and target times hang off this.
func par() -> float:
	return track.par_time(Db.car_stats(Db.default_car_build(&"stray")), start_s, start_s + total, 0.9)
