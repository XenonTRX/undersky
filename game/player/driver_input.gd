class_name DriverInput
## Keyboard / pad -> CarInput. A key is on or off, a steering wheel is not: this is where taps become small corrections and
## a held key becomes full lock, quickly at parking speed and calmly at 80 m/s.

const TIME_IN_SLOW := 0.11          ## s from centre to full lock when slow
const TIME_IN_FAST := 0.34          ## ... at 60 m/s
const TIME_BACK := 0.10             ## s to come back to centre
static var _steer := 0.0
static var _car_id := 0


static func read(_p: PlayerController, c: Car, delta: float) -> void:
	if Dev.active and not Dev.has("human"):
		return
	if Input.is_action_just_pressed(&"car_horn"):
		Entities.event(c.entity_id, &"horn")
	drive(c, Input.get_action_strength(&"car_throttle"), Input.get_action_strength(&"car_brake"), Input.get_axis(&"car_left", &"car_right"),
		Input.is_action_pressed(&"car_handbrake"), Input.is_action_pressed(&"car_nitro"), Input.is_action_pressed(&"car_gadget"), delta)


## Raw controls in, shaped controls out. Bots call this with -1/0/1 steering to drive exactly like a keyboard does.
static func drive(c: Car, throttle: float, brake: float, steer: float, handbrake: bool, nitro: bool, gadget: bool, delta: float) -> void:
	if _car_id != c.entity_id:
		_car_id = c.entity_id
		_steer = 0.0
	_steer = shape(_steer, steer, c.speed(), c.drifting, delta)
	c.input.throttle = throttle
	c.input.brake = brake
	c.input.steer = _steer
	c.input.handbrake = handbrake
	c.input.nitro = nitro
	c.input.gadget = gadget


static func shape(from: float, to: float, sp: float, drifting: bool, delta: float) -> float:
	var fast := clampf(sp / 60.0, 0.0, 1.0)
	var rate := 1.0 / lerpf(TIME_IN_SLOW, TIME_IN_FAST, fast)
	if drifting:
		rate = 1.0 / 0.13               # sliding needs quick hands
	if to == 0.0 or signf(to) != signf(from):
		rate = maxf(rate, 1.0 / TIME_BACK)
	return move_toward(from, to, rate * delta)
