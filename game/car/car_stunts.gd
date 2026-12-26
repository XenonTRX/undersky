class_name CarStunts
extends RefCounted
## Style, for the local player's car only: drift chains, near misses, airtime, clean fast driving. All of it pays in nitrous.
## Events.drift_scored(points, total) fires when a chain is BANKED: points for that chain (multiplier included), total since the car
## rolled out. For a live counter read chain, combo and live().

const GRACE := 1.2                  ## s you have to link into the next drift
const MIN_BANK := 80
const COMBO_MAX := 5
var car: Car
var chain := 0.0                    ## raw points in the open chain
var combo := 1
var total := 0
var best := 0
var _grace := 0.0
var _drift_time := 0.0
var _dir := 0.0
var _clean := 0.0                   ## s of fast driving without touching anything
var _passing := {}                  ## entity id -> time we slipped past it, waiting to be sure we never touched
var _scan := 0


func _init(c: Car) -> void:
	car = c


## What the chain is worth if it ended now.
func live() -> int: return int(chain) * combo


func tick(dt: float) -> void:
	if car.dead:
		return
	var sp := car.linear_velocity.length()
	var angle := absf(car.slip_angle)
	if car.drifting and angle > 0.2 and sp > 7.0:
		chain += rad_to_deg(minf(angle, 1.05)) * sp * 0.12 * dt
		_drift_time += dt
		_grace = GRACE
		if _drift_time > 2.4 * combo:
			_step_combo()
		if _dir != 0.0 and signf(car.slip_angle) != _dir:
			_step_combo()               # linked the other way
		_dir = signf(car.slip_angle)
		refill(dt * lerpf(0.28, 0.6, clampf(angle / 0.8, 0.0, 1.0)))
	elif _grace > 0.0:
		_grace -= dt
		if _grace <= 0.0:
			_bank()
	_clean = _clean + dt if sp > 33.0 and car.grounded >= 3 else maxf(_clean - dt * 2.0, 0.0)
	if _clean > 2.0 and not car.nitro_active:
		refill(dt * 0.11)
	_scan += 1
	if _scan & 1:
		_near_misses(sp)


func refill(seconds: float) -> void:
	car.nitro = minf(car.nitro + seconds, float(car.stats.nitro))


func landed(air: float, _drop: float) -> void:
	if air > 0.55 and car.global_basis.y.y > 0.6:
		Events.airtime.emit(air)
		refill(air * 0.6)
		if chain > 0.0: _step_combo()


func crashed(hit: float) -> void:
	_clean = 0.0
	_passing.clear()
	if hit > 7.0:
		reset()


func reset() -> void:
	chain = 0.0; combo = 1; _grace = 0.0; _drift_time = 0.0; _dir = 0.0


func _step_combo() -> void:
	if combo < COMBO_MAX:
		combo += 1
		Sfx.play(&"drift_tick", -4.0, 1.0 + combo * 0.07)


func _bank() -> void:
	var points := live()
	reset()
	if points < MIN_BANK:
		return
	total += points
	best = maxi(best, points)
	Profile.data.stats.drift_best = maxi(int(Profile.data.stats.get("drift_best", 0)), points)
	Events.drift_scored.emit(points, total)


func _near_misses(sp: float) -> void:
	var t := Car.now()
	for id: int in _passing.keys():
		if t - float(_passing[id]) > 0.25 and float(_passing[id]) > 0.0:
			_passing[id] = -t            # paid; keep the id for a while so weaving beside one car isn't a farm
			Events.near_miss.emit()
			refill(0.4)
			if chain > 0.0: _step_combo()
		elif float(_passing[id]) < 0.0 and t + float(_passing[id]) > 4.0:
			_passing.erase(id)
	if sp < 16.0:
		return
	var pos := car.global_position
	var dir := car.linear_velocity / sp
	for o: Car in car.get_tree().get_nodes_in_group(&"cars"):
		if o == car or _passing.has(o.entity_id):
			continue
		var to := o.global_position - pos
		if to.length_squared() > 40.0 or absf(to.dot(dir)) > 2.2:
			continue
		if (o.velocity() - car.linear_velocity).length() > 14.0:
			_passing[o.entity_id] = t
