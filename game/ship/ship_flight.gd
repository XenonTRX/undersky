class_name ShipFlight
## Flight tuning and the pure maths behind it. No state here, so tests and AI can ask "what would it cost?"
## without a ship. Speeds themselves are law and live in Tuning.

const STRAFE_SPEED := 32.0        ## m/s sideways / up / down on thrusters
const BANK_BODY := 0.30           ## rad the body itself rolls into a full turn; the model adds more on top
const BOOST_COST := 2.1           ## afterburner drain, in multiples of the hull's stock regen
const LIFT_COST := 2.0            ## lift drain at full strain, same unit: breaks even about 480 m off-altitude
const LIFT_RECOVER := 0.12        ## energy fraction needed before the engines beat the shard again
const SHARD_PULL := 26.0          ## m/s drift back to altitude at the edge of the band ...
const SHARD_PULL_MORE := 44.0     ## ... plus this much at full strain
const LEVEL_HELP := 1.5            ## engines and shard pulling the same way (H)
const LAUNCH_KICK := 34.0         ## m/s straight up off the pad
const LAUNCH_TIME := 1.1
const DISRUPT_TIME := 3.0         ## s of cruise lockout after a disruptor
const EMP_TIME := 2.5
const FLARE_TIME := 2.5
const FLARE_COOLDOWN := 9.0
const GIMBAL := 30.0              ## deg off the nose a gun can swing, unless the gun says otherwise ("arc")
const SAFE_BUMP := 10.0           ## m/s into a surface that costs nothing


## 0 inside the free band .. 1 at FLOAT_FULL metres from the shard's altitude.
static func strain_at(offset: float, band: float) -> float:
	return clampf((absf(offset) - band) / (Tuning.FLOAT_FULL - band), 0.0, 1.0)


## Energy per second the shard takes. base_regen is the hull's stock value, so a better reactor really buys altitude.
static func lift_cost(strain: float, base_regen: float) -> float:
	return strain * LIFT_COST * base_regen


## Metres either side of the float altitude where a ship can hover forever; the shard costs less than it makes.
static func hover_range(band: float, regen: float, base_regen: float) -> float:
	var s := regen / (LIFT_COST * base_regen)
	return INF if s >= 1.0 else lerpf(band, Tuning.FLOAT_FULL, s)


static func shard_pull(offset: float, strain: float) -> float:
	return -signf(offset) * minf(SHARD_PULL + SHARD_PULL_MORE * strain, absf(offset) * 0.6)


## Damage for meeting something solid at vn m/s along its normal. 80 m/s head-on hurts, 300 kills a light ship.
static func impact_damage(vn: float) -> float:
	return 0.0 if vn <= SAFE_BUMP else 0.15 * pow(vn - SAFE_BUMP, 1.6)


## How hard the velocity vector is pulled round to the nose, 1/s. Lower drifts more.
static func grip(agility: float) -> float:
	return 1.3 + agility * 0.42


## Rough metres needed to stop from v m/s, for AI and landing prompts.
static func stop_distance(stats: Dictionary, v: float) -> float:
	var slow := minf(v, Tuning.BOOST_SPEED)
	return slow * slow / (2.0 * brake(stats.accel)) + slow * 0.05 + (v * v - slow * slow) / (2.0 * cruise_brake(stats.accel))


static func brake(accel: float) -> float: return maxf(accel * 1.05, 14.0)
static func glide(accel: float) -> float: return maxf(accel * 0.7, 14.0)
static func cruise_brake(accel: float) -> float: return maxf(accel * 2.6, 60.0)
static func cruise_accel(accel: float) -> float: return maxf(accel * 2.2, 50.0)
