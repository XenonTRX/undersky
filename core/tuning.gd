class_name Tuning
## Numbers the whole game depends on. SHIP_SPEED and CRUISE_SPEED are design law (see docs/DESIGN.md).

const SHIP_SPEED := 80.0          ## m/s, every ship, full throttle
const CRUISE_SPEED := 300.0       ## m/s, every ship, cruise engaged
const BOOST_SPEED := 145.0        ## m/s on afterburner, burns energy
const CRUISE_CHARGE_TIME := 4.0   ## s of spool-up; damage from a disruptor resets it
const FLOAT_BAND := 60.0          ## m either side of the shard altitude that costs nothing
const FLOAT_FULL := 900.0         ## m of offset at which lift effort peaks

const GRAVITY := 9.8
const CAR_GRAVITY := 19.0         ## arcade gravity for cars: planted, but still jumps
const WORLD_RADIUS := 11000.0
const WORLD_FLOOR := -1500.0      ## the Deep: anything below is lost
const NET_HZ := 20.0
const NET_DELAY := 0.1            ## s of interpolation buffer on remote entities
const MAX_PLAYERS := 4

const LAYER_WORLD := 1
const LAYER_SHIPS := 2
const LAYER_CARS := 4
const LAYER_SHIELD := 8
const LAYER_TRIGGERS := 16
const LAYER_PROPS := 32
const LAYER_DEBRIS := 64

const FACTION_CREW := &"crew"         ## players
const FACTION_LAW := &"law"           ## Meridian Constabulary
const FACTION_PIRATE := &"pirate"     ## the Undertow
const FACTION_CIVIL := &"civil"
const FACTION_WILD := &"wild"         ## things living in the clouds


## Whether a attacks b on sight. The law only fights the crew while there is heat.
static func hostile(a: StringName, b: StringName, heat_level: int) -> bool:
	if a == b:
		return false
	var pair := [a, b]
	if FACTION_WILD in pair:
		return true
	if FACTION_PIRATE in pair:
		return true
	if FACTION_LAW in pair and FACTION_CREW in pair:
		return heat_level > 0
	return false
