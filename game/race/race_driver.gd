class_name RaceDriver
extends Node
## Drives one car round a course like a person with nerves: looks ahead along the racing line, brakes for what is
## coming, goes round slower cars, closes the door a little, and now and then gets it wrong.
## The car is only ever touched through CarInput. A car with an owner_peer goes through DriverInput.drive instead, so a
## bot standing in for a player has a player's hands.

signal stuck

var car: Car
var course: RaceCourse
var tracker: RaceTracker
var active := false                ## false: sit still (grid, or done)
var coasting := false              ## past the finish: roll home, brake gently

# --- temperament, all 0..1
var skill := 0.7                   ## how much of the tyres and brakes gets used, and how often it goes wrong
var aggression := 0.5              ## how small a gap is a gap; how much the door gets closed
var flair := 0.4                   ## taste for going sideways
var show := false                  ## drift trial: points, not seconds
var pace := 1.0                    ## set by the race: gentle rubber band, 0.93..1.05

# --- bookkeeping for tests
var resets := 0
var mistakes := 0
var off_ticks := 0
var ticks := 0

var _track: RaceTrack
var _plan := PackedFloat32Array()  ## speed at every step of the track
var _grip := 21.0
var _brake := 20.0
var _trust := 1.0                  ## drops when the car runs wide, creeps back: copes with cars that handle worse than their numbers
var _shift := 0.0                  ## metres right of the racing line, for passing and defending
var _want_shift := 0.0
var _slow_for := INF               ## speed of whoever is in the way
var _corner := 0
var _error := 1.0                  ## this corner's misjudgement of speed
var _error_line := 0.0
var _hand_t := 0.0
var _still := 0.0
var _reverse := 0.0
var _mark := -1e9                  ## furthest we had got when we last made real progress
var _mark_t := 0.0
var _need := 0.0                   ## curvature we have been asking for lately
var _wheel := 0.0
var _off_t := 0.0                  ## seconds in a row beyond the kerb
var _nitro := false
var _look := 0
var _rng := RandomNumberGenerator.new()


func setup(c: Car, p_course: RaceCourse, p_tracker: RaceTracker, seed_value: int) -> void:
	course = p_course; tracker = p_tracker; _track = course.track
	_rng.seed = seed_value
	take(c)
	_next_corner()


## New road under the same car and the same driver, mid-drive.
func reroute(p_course: RaceCourse, p_tracker: RaceTracker) -> void:
	course = p_course; tracker = p_tracker; _track = course.track
	_corner = 0; _mark = -1e9; _mark_t = 0.0
	_lay_plan()


## (Re)attach to a car: a player's car is a new node after every change in the garage.
func take(c: Car) -> void:
	car = c
	_grip = float(c.stats.grip) * Tuning.CAR_GRAVITY
	_brake = float(c.stats.brake)
	_lay_plan()


func _lay_plan() -> void:
	var use := lerpf(0.66, 0.93, skill) * (0.85 if show else 1.0)
	_plan = _track.speeds(_grip * use, Car.DOWNFORCE * use, _brake * lerpf(0.5, 0.86, skill), 200.0)
	# Never crawl: a kink in the data must not look like a parking space.
	for i in _plan.size(): _plan[i] = maxf(_plan[i], 7.5)


func _physics_process(dt: float) -> void:
	# Leaving for the title takes the world away at once, and this node gets one more turn after that.
	if car == null or course == null or not is_instance_valid(car) or car.dead or not car.is_inside_tree():
		return
	if not active:
		_out(0.0, 0.0, 0.0, not coasting, false, dt)
		return
	_drive(dt)


func _drive(dt: float) -> void:
	var v := car.linear_velocity
	var sp := v.length()
	var s := tracker.s()
	var i := _track.index(s)
	ticks += 1
	if tracker.off_road: off_ticks += 1
	_look += 1
	if _look % 4 == 0: _watch_traffic(sp, s)
	_corners(s, sp)
	_shift = move_toward(_shift, _want_shift, dt * lerpf(2.2, 5.0, aggression) * clampf(sp / 25.0, 0.3, 1.3))

	# --- where to
	var reach := clampf(6.0 + sp * 0.32, 9.0, 28.0)
	if car.drifting: reach = clampf(5.0 + sp * 0.42, 9.0, 24.0)
	var ts := s + reach
	var ti := _track.index(ts)
	var off := clampf(_track.offset_at(ts) + _shift + _error_line, _track.left[ti], _track.right[ti])
	if _track.air[ti] or _track.air[i]: off = clampf(tracker.across, -1.5, 1.5) * 0.5
	var to := _track.point(ts, off) - car.global_position
	to.y = 0.0
	var nose := -car.global_basis.z; nose.y = 0.0; nose = nose.normalized()
	# Steer where the car is going, not where it points: they differ in every corner, a lot in a slide.
	var way := nose
	if sp > 6.0 and nose.dot(v) > 0.0: way = Vector3(v.x, 0, v.z).normalized() if car.drifting else (nose.lerp(Vector3(v.x, 0, v.z).normalized(), 0.75)).normalized()
	var err := way.signed_angle_to(to.normalized(), Vector3.UP)
	var curve := 2.0 * sin(clampf(err, -1.4, 1.4)) / maxf(to.length(), 3.0)   # + = left

	# --- how fast
	var here := _planned(s + sp * 0.07)
	var want := here * _trust * _error * pace
	if absf(_shift) > 1.2: want *= 0.97
	# The plan is for the line. Off it, the way back may be tighter: never carry more speed than that bend allows.
	# Averaged over a moment, or a wobble would read as a hairpin, the brakes would feed it, and it would never end.
	_need = lerpf(_need, curve, minf(dt * 5.0, 1.0))
	if not car.drifting: want = minf(want, sqrt((_grip + Car.DOWNFORCE * sp * sp) * 0.97 / maxf(absf(_need), 0.0005)))
	if pace < 1.0: want = minf(want, car.top_speed() * (pace + 0.025))
	if tracker.off_road: want = minf(want, 26.0)
	if absf(err) > 0.5: want = minf(want, lerpf(26.0, 11.0, clampf((absf(err) - 0.5) / 0.8, 0.0, 1.0)))
	want = minf(want, _slow_for)
	if coasting: want = minf(want, 16.0)
	var thr := 0.0; var brk := 0.0
	if sp < want: thr = clampf((want - sp) * 0.6 + 0.35, 0.0, 1.0)
	elif sp > want + 0.6: brk = clampf((sp - want) * 0.4, 0.12, 1.0)
	if car.grounded < 2: thr = 1.0; brk = 0.0
	if car.drifting: thr = 1.0; brk = 0.0 if sp < want * 1.35 else 0.35   # the slide itself is the brake; lifting only straightens it

	# --- hands
	var steer := _steer(curve, sp)
	if not car.drifting:
		# damp: the nose is already swinging that way
		steer = clampf(steer + clampf((car.angular_velocity.y - curve * sp) * 0.12, -0.35, 0.35), -1.0, 1.0)
		steer = move_toward(_wheel, steer, dt * 14.0)
	_wheel = steer
	var hand := _drift_entry(dt, s, sp)
	if hand: steer = -_track.corners[_corner].sign
	_nitro = _use_nitro(s, sp, err)
	_unstick(dt, sp, thr)
	if _reverse > 0.0:
		_reverse -= dt
		_out(0.0, 1.0, signf(err) * 0.9, false, false, dt)
		return
	_out(thr, brk, steer, hand, _nitro and brk == 0.0, dt)
	# --- learn: if the tyres said no, believe them for a while
	if not car.drifting and sp > 14.0 and absf(steer) > 0.97 and absf(err) > 0.16 and car.grounded == 4: _trust = maxf(_trust - dt * 0.35, 0.72)
	else: _trust = minf(_trust + dt * 0.03, 1.0)


func _planned(s: float) -> float: return _track._num(_plan, s)


## Yaw rate asked for -> wheel position, using the same limits the car steers with.
func _steer(curve: float, sp: float) -> float:
	var grip := _grip + Car.DOWNFORCE * sp * sp
	if car.drifting:
		# In a slide the wheel trims the arc: work out how much more or less bend is needed.
		var side := signf(car.slip_angle) if absf(car.slip_angle) > 0.05 else signf(curve)
		var base := _slide_bend(sp)
		# Opposite lock past -0.4 would flick it into a slide the other way.
		return -side * clampf((curve * side * sp * sp / base - 0.66) / 0.34, -0.4, 1.0)
	var reach := minf(sp / Car.TURN_RADIUS, grip * 0.96 / maxf(sp, 4.0))
	return clampf(-curve * sp / maxf(reach, 0.05), -1.0, 1.0)


## Sideways acceleration a full slide gives at this speed, in this car.
func _slide_bend(sp: float) -> float:
	return (_grip + Car.DOWNFORCE * sp * sp) * lerpf(0.74, 0.92, float(car.stats.drift)) * lerpf(1.5, 1.0, smoothstep(13.0, 32.0, sp))


func _next_corner() -> void:
	_error = 1.0; _error_line = 0.0
	# roughly one bad corner in five for a beginner, one in fifty for the best
	if _rng.randf() < lerpf(0.24, 0.02, skill):
		mistakes += 1
		match _rng.randi() % 3:
			0: _error = _rng.randf_range(1.05, 1.14)          # brakes late
			1: _error = _rng.randf_range(0.82, 0.9)           # loses heart
			2: _error_line = _rng.randf_range(-1.6, 1.6)      # misses the apex
	else: _error = _rng.randf_range(lerpf(0.955, 0.99, skill), 1.01)


## Which corner comes next, and whether we are far enough past the last to think about it.
func _corners(s: float, _sp: float) -> void:
	var c := _track.corners
	if c.is_empty(): return
	var here := fposmod(s, _track.length) if _track.closed else s
	var k := 0
	while k < c.size() and float(c[k].to) < here: k += 1
	k %= c.size()
	if k != _corner:
		_corner = k
		_next_corner()


## Tail-happy cars with tail-happy drivers pull the handbrake into tight corners.
func _drift_entry(dt: float, s: float, sp: float) -> bool:
	if _hand_t > 0.0:
		_hand_t -= dt
		return not car.drifting and sp > 10.0
	if car.drifting or _track.corners.is_empty() or (not show and (float(car.stats.drift) < 0.5 or flair < 0.4)): return false
	var c := _track.corners[_corner]
	var here := fposmod(s, _track.length) if _track.closed else s
	var gap := float(c.from) - here
	if c.angle < (0.45 if show else 0.9) or c.radius > (110.0 if show else 60.0) or gap > sp * (0.35 if show else 0.2) or gap < (-12.0 if show else -3.0): return false
	if sp < 13.0 or sp > (36.0 if show else 27.0) or sp * sp * float(c.bend) > _slide_bend(sp) * (1.2 if show else 0.76) or (not show and (absf(_shift) > 1.5 or not is_inf(_slow_for))): return false
	_hand_t = 0.35
	return true


func _use_nitro(s: float, sp: float, err: float) -> bool:
	if pace < 0.93: return false     # ahead of a beginner: save it for when it is needed
	if skill < 0.25 or absf(err) > 0.12 or car.grounded < 3: return false
	var held := car.nitro_active
	if car.nitro_ratio() < (0.02 if held else lerpf(0.85, 0.4, skill)): return false
	# only with road to spend it on, never into the back of someone
	if _slow_for < sp + 6.0: return false
	var need := sp + 9.0
	for k in range(1, 9):
		if _planned(s + sp * 0.28 * k) < need: return false
	return true


# ------------------------------------------------------------------ other people
func _watch_traffic(sp: float, s: float) -> void:
	_slow_for = INF
	_want_shift = 0.0
	var fwd := _track.forward(s); var right := _track.right_at(s)
	var pos := car.global_position
	var worst := INF; var chased := INF; var chaser_at := 0.0
	var width := 2.35 if aggression > 0.6 else 2.7
	for o: Car in car.get_tree().get_nodes_in_group(&"cars"):
		if o == car or not is_instance_valid(o): continue
		var rel := o.global_position - pos
		if rel.length_squared() > 95.0 * 95.0 or absf(rel.y) > 6.0: continue
		var ahead := rel.dot(fwd)
		var osp := o.velocity().dot(fwd)
		var closing := sp - osp
		if ahead > 1.0 and ahead < 9.0 + maxf(closing, 0.0) * 1.7:
			# where will it be, seen from the road, when we get there?
			var os := s + ahead
			var oi := _track.index(os)
			var o_off := (o.global_position - _track.centre[oi]).dot(_track.side[oi])
			if absf(o_off) > maxf(_track.half[oi], 5.0) + 3.0: continue # on some other road
			var mine := _track.offset_at(os) + _shift
			if absf(o_off - mine) > width: continue
			if ahead > worst: continue
			worst = ahead
			var room_l := o_off - _track.left[oi]; var room_r := _track.right[oi] - o_off
			# prefer the side we are on, unless there is no room there
			var bias := clampf((mine - o_off) * 0.8, -1.5, 1.5)
			var go_right := room_r + bias > room_l
			var room := room_r if go_right else room_l
			_want_shift = o_off + (width + 0.35) * (1.0 if go_right else -1.0) - _track.offset_at(os)
			if closing > 0.0 or ahead < 7.0:
				if room < width - lerpf(0.0, 0.7, aggression) or (ahead < 5.5 and absf((pos - o.global_position).dot(right)) < 1.7):
					_slow_for = maxf(osp + clampf((ahead - 6.0) * 0.8, -2.0, 8.0), 6.0)
		elif absf(ahead) <= 5.0 and absf(rel.dot(right)) < 2.6:
			# door to door: leave paint width
			_want_shift += -signf(rel.dot(right)) * (2.7 - absf(rel.dot(right)))
		elif ahead < -4.0 and ahead > -16.0 and closing < -0.5 and o.ai_role != &"traffic" and -ahead < chased:
			chased = -ahead; chaser_at = rel.dot(right)
	# Defending: one unhurried move across, on the straights, for those who care enough.
	if worst == INF and chased < INF and aggression > 0.45 and _want_shift == 0.0 and _planned(s + sp * 1.4) > sp:
		_want_shift = clampf(chaser_at, -1.0, 1.0) * 2.6 * aggression


# ------------------------------------------------------------------ trouble
func _unstick(dt: float, sp: float, thr: float) -> void:
	_mark_t += dt
	if tracker.run > _mark + 12.0 or tracker.run < _mark - 60.0: _mark = tracker.run; _mark_t = 0.0
	if sp < 2.2 and _reverse <= 0.0 and (thr > 0.2 or car.grounded < 2): _still += dt
	elif sp > 6.0: _still = 0.0
	if _still > 1.6 and _still < 1.6 + dt * 1.5: _reverse = 1.1; _still += dt * 2.0
	_off_t = _off_t + dt if tracker.off_road else 0.0
	var gone := tracker.lost or tracker.missed or tracker.above < -9.0 or _off_t > 3.0
	if gone: _still += dt * 2.0
	if _still > 4.2 or tracker.above < -26.0 or _mark_t > 6.0:
		_still = 0.0; _reverse = 0.0; _mark = -1e9; _mark_t = 0.0
		resets += 1
		stuck.emit()


func _out(thr: float, brk: float, steer: float, hand: bool, nitro: bool, dt: float) -> void:
	if car.owner_peer != 0:
		DriverInput.drive(car, thr, brk, steer, hand, nitro, false, dt)
		return
	var c := car.input
	c.throttle = thr; c.brake = brk; c.steer = steer; c.handbrake = hand; c.nitro = nitro
