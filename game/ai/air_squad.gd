class_name AirSquad
extends RefCounted
## A handful of fighters with one purpose. Decides who they are angry at and where they belong when nobody is about;
## each FighterPilot decides how to go about it.

enum Order {
	ROUTE,    ## fly the points in `route`, then ask the director what next
	ESCORT,   ## stay with `ward`
	GUARD,    ## loiter around `anchor`
	LURK,     ## hang still with engines cold until somebody comes within `spring`
	HUNT,     ## go and get `quarry`, wherever it is
	LEAVE,    ## go home; the director removes us once nobody is looking
}

var tag: StringName = &""
var faction: StringName = Tuning.FACTION_PIRATE
var order := Order.GUARD
var pilots: Array[FighterPilot] = []
var started := 0                ## how many there were to begin with
var ward := 0
var quarry := 0
var anchor := Vector3.ZERO
var leash := 1400.0
var spring := 1050.0
var sight := 1700.0
var route := PackedVector3Array()
var at := 0                     ## next point of the route
var speed := 80.0
var hurry := false
var pinned := false             ## belongs to a mission: never despawned or bored
var relentless := false         ## never flees, never loses interest
var raider := false             ## goes for haulers too
var holding: StringName = &""   ## cloud our quarry is hiding in
var foes: Array = []            ## Ships we would shoot at right now, nearest first
var grudge: Dictionary = {}     ## faction -> clock until which we hold it against them
var clock := 0.0
var lost_t := 0.0               ## how long nobody has been in sight
var hold_t := 0.0
var met := false                ## has fought somebody
var cleared := false
var data: Dictionary = {}       ## for whoever made us


func leader() -> FighterPilot: return pilots[0] if not pilots.is_empty() else null


func centre() -> Vector3:
	return pilots[0].ship.global_position if not pilots.is_empty() else anchor


func angry_at(other: Ship) -> bool:
	if other.faction == faction or other.faction == Tuning.FACTION_WILD:
		return false
	if clock < float(grudge.get(other.faction, -1.0)):
		return true
	return Tuning.hostile(faction, other.faction, Heat.level)


func hold_against(other: StringName, seconds: float) -> void:
	if other != faction: grudge[other] = clock + seconds


## Four times a second.
func think(dt: float, sky: AirDirector) -> void:
	clock += dt
	foes.clear()
	if order == Order.LEAVE or pilots.is_empty():
		return
	var here := centre()
	var hub := here
	var reach := sight
	var w: Ship = sky.ship_of(ward)
	if order == Order.ESCORT:
		if w == null or w.state == Ship.State.DEAD:
			order = Order.GUARD
			anchor = here
		else:
			hub = w.global_position
			reach = leash
			anchor = hub
	elif order == Order.GUARD and leash > 0.0:
		hub = anchor
		reach = leash
	var ranked: Array = []
	var cloud: StringName = &""
	for s: Ship in sky.seen:
		if not is_instance_valid(s) or s.state != Ship.State.FLYING or not angry_at(s):
			continue
		var p := s.global_position
		var mine := s.entity_id == quarry
		var d := p.distance_to(hub)
		if not mine and d > reach:
			continue
		if mine and d > (9000.0 if relentless or order == Order.HUNT else reach):
			continue
		if s.stats.length > 45.0 and not raider and not mine:
			continue # leave the big slow ones alone unless that is the job
		var inside := DangerClouds.cloud_at(p)
		if inside != &"":
			cloud = inside
			continue
		if faction == Tuning.FACTION_PIRATE and s.owner_peer > 0 and not relentless and sky.under_police(p):
			continue # too many witnesses
		ranked.append([d - (600.0 if mine else 0.0), s])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r: Array in ranked: foes.append(r[1])
	if not foes.is_empty():
		met = true
		lost_t = 0.0; hold_t = 0.0
		holding = &""
		return
	lost_t += dt
	if cloud != &"" and met:
		if holding == &"": sky.on_quarry_hid(self, cloud)
		holding = cloud
	if holding != &"":
		hold_t += dt
	if pinned or relentless:
		return
	if (holding != &"" and hold_t > 16.0) or (order in [Order.HUNT, Order.LURK] and met and lost_t > 9.0) or (order == Order.HUNT and lost_t > 25.0):
		sky.on_gave_up(self)


## Where wingman i belongs relative to whoever is being followed.
static func slot(i: int, around: float) -> Vector3:
	var row := (i + 1) / 2
	var side := -1.0 if i % 2 == 0 else 1.0
	return Vector3(side * (around + 20.0 * row), 5.0 * (row % 2) + around * 0.15, 16.0 * row)
