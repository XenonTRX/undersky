class_name HudRadar
extends RefCounted
## What the scanner knows, sorted by how much it matters, and which of it the player has locked.
## Works from the "contacts" and "pickups" groups. Danger clouds shorten its reach and hide what is inside them.

enum Stance { HOSTILE, NEUTRAL, FRIEND, LOOT }

const REACH := 3200.0
const SCAN_TIME := 0.2
const LOSE_AFTER := 1.5             ## s out of reach before the lock drops
const ROWS := 6                      ## lines of the scanner list, and keys that pick one
const AUTO_REACH := 2400.0          ## m within which an enemy is locked without being asked for
const AUTO_WAIT := 0.35
const PICK_RADIUS := 230.0          ## px round the cursor that T prefers

class Contact:
	var node: Node3D
	var id := 0
	var name := ""
	var side := Stance.NEUTRAL
	var dist := 0.0
	var threat := 0.0

var contacts: Array[Contact] = []
var hostiles := 0
var reach := REACH
var _t := 0.0
var _lost := 0.0
var _alone := 0.0                   ## s with enemies about and none of them locked
var by_hand: Node3D                 ## what the pilot picked themselves; never swapped for something else


func tick(p: PlayerController, delta: float, murk: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = SCAN_TIME
		reach = REACH * lerpf(1.0, 0.2, murk)
		scan(p)
	_watch(p, delta)


# ------------------------------------------------------------------ looking
func scan(p: PlayerController) -> void:
	contacts.clear()
	hostiles = 0
	var me := p.vehicle
	if me == null or not is_instance_valid(me):
		return
	var driving := me is Car
	var from := me.global_position
	for n: Node3D in p.get_tree().get_nodes_in_group(&"contacts"):
		if n == me or n == p.ship or not alive(n) or (n is Car) != driving:
			continue
		var d := n.global_position.distance_to(from)
		if d > reach or (driving and not _worth_showing(n)):
			continue
		if d > 500.0 and DangerClouds.density_at(n.global_position) > 0.4:
			continue
		var c := Contact.new()
		c.node = n; c.id = n.entity_id; c.dist = d
		c.name = _name_of(n)
		c.side = side_of(n.faction, me.faction)
		var aimed := 0.0
		if c.side == Stance.HOSTILE:
			hostiles += 1
			aimed = clampf((-n.global_basis.z).dot(n.global_position.direction_to(from)), 0.0, 1.0)
		c.threat = threat(c.side, d, reach, int(n.stats.get("guns", 0)), aimed)
		contacts.append(c)
	if not driving:
		for n: Node3D in p.get_tree().get_nodes_in_group(&"pickups"):
			var d := n.global_position.distance_to(from)
			if d < reach * 0.5 and not n.get(&"taken"):
				var c := Contact.new()
				c.node = n; c.id = n.entity_id; c.dist = d; c.name = n.label; c.side = Stance.LOOT
				c.threat = threat(c.side, d, reach, 0, 0.0)
				contacts.append(c)
	contacts.sort_custom(func(a: Contact, b: Contact) -> bool: return a.threat > b.threat if a.threat != b.threat else a.id < b.id)


## Bigger is more urgent. Anything hostile outranks loot, which outranks passers-by, which outrank the crew.
## Distance counts in steps so two ships at the same range don't keep swapping places.
static func threat(side: Stance, dist: float, reach_m: float, guns: int, aimed: float) -> float:
	var near := snappedf(1.0 - clampf(dist / maxf(reach_m, 1.0), 0.0, 1.0), 0.05)
	match side:
		Stance.HOSTILE: return 3.0 + near + (0.3 if aimed > 0.9 else 0.0) + minf(guns, 6) * 0.05
		Stance.LOOT: return 2.0 + near * 0.9
		Stance.NEUTRAL: return 1.0 + near * 0.9
	return near * 0.9


static func side_of(theirs: StringName, mine: StringName) -> Stance:
	if theirs == mine: return Stance.FRIEND
	return Stance.HOSTILE if Tuning.hostile(theirs, mine, Heat.level) else Stance.NEUTRAL


static func stance_of(n: Node3D, mine: StringName) -> Stance:
	return Stance.LOOT if n is Pickup else side_of(n.faction, mine)


static func alive(n: Variant) -> bool:
	if not is_instance_valid(n) or not (n as Node).is_inside_tree(): return false
	if n is Pickup: return not n.taken
	if n is Car: return not n.dead
	return n.get(&"state") == null or int(n.state) != Ship.State.DEAD


static func side_color(s: Stance) -> Color:
	return [UiKit.BAD, UiKit.TEXT, UiKit.GOOD, UiKit.GOLD][s]


## The same for text and lines over the world, where plain red drowns in the dusk.
static func sky_color(s: Stance) -> Color:
	return HudInk.ALARM if s == Stance.HOSTILE else side_color(s)


## Side is told by shape as well as colour.
static func side_icon(s: Stance) -> StringName:
	return [&"diamond", &"square", &"up", &"crate"][s]


static func _name_of(n: Node3D) -> String:
	if n is Pickup: return n.label
	return String(n.get(&"display_name")) if String(n.get(&"display_name")) != "" else String(n.name)


## On the street only the interesting cars count; traffic is scenery.
static func _worth_showing(c: Car) -> bool:
	return c.owner_peer != 0 or c.faction == Tuning.FACTION_LAW or c.ai_role in [&"racer", &"truck", &"police"]


# ------------------------------------------------------------------ choosing
func pick_near_cursor(p: PlayerController, eye: HudEye, cursor: Vector2) -> void:
	scan(p)
	_pick(p, choose(eye, cursor))


## Whatever sits under the cursor, hostiles first; with nothing there, the most urgent thing around.
func choose(eye: HudEye, cursor: Vector2) -> Node3D:
	var best: Node3D = null
	var best_px := PICK_RADIUS
	for c in contacts:
		if c.side == Stance.LOOT or not eye.on_screen(c.node.global_position, 0.0):
			continue
		var px := eye.at(c.node.global_position).distance_to(cursor) + (0.0 if c.side == Stance.HOSTILE else 90.0)
		if px < best_px:
			best_px = px; best = c.node
	if best:
		return best
	for c in contacts:
		if c.side != Stance.LOOT:
			return c.node
	return null


## What the scanner list shows, in its order.
func rows() -> Array[Contact]:
	return contacts.slice(0, ROWS).filter(func(c: Contact) -> bool: return alive(c.node))


func pick_row(p: PlayerController, i: int) -> void:
	var list := rows()
	if i >= 0 and i < list.size(): _pick(p, list[i].node)


func _pick(p: PlayerController, n: Node3D) -> void:
	by_hand = n
	p.set_target(n)


## A fight needs a target. Without one there is no aiming mark and no scanner picture, so take the enemy the pilot is
## looking at, or the most urgent. A friend or bystander the job locked gives way too. True when it locked something.
func auto_pick(p: PlayerController, eye: HudEye, delta: float) -> bool:
	var t: Variant = p.target
	var open: bool = not alive(t) or (t != by_hand and stance_of(t, p.vehicle.faction) != Stance.HOSTILE)
	_alone = _alone + delta if open and hostiles > 0 else 0.0
	if _alone < AUTO_WAIT: return false
	var best: Node3D = null
	var least := INF
	for c in contacts:
		if c.side != Stance.HOSTILE or c.dist > AUTO_REACH or not alive(c.node): continue
		var px := eye.at(c.node.global_position).distance_to(eye.centre) if eye.on_screen(c.node.global_position, 0.0) else 600.0
		var cost := px + c.dist * 0.35 # in view and close by
		if cost < least: least = cost; best = c.node
	if best == null: return false
	p.set_target(best)
	return true


func pick_next(p: PlayerController) -> void:
	scan(p)
	_pick(p, after(p.target))


## The next contact down the list, hostiles only while there are any.
func after(current: Node3D) -> Node3D:
	var pool := contacts.filter(func(c: Contact) -> bool: return c.side == Stance.HOSTILE or (hostiles == 0 and c.side != Stance.LOOT))
	if pool.is_empty():
		return null
	for i in pool.size():
		if pool[i].node == current:
			return pool[(i + 1) % pool.size()].node
	return pool[0].node


## Lets go of anything dead, gone or long out of reach.
func _watch(p: PlayerController, delta: float) -> void:
	var t: Variant = p.target
	if t == null:
		_lost = 0.0
		return
	if not alive(t):
		p.set_target(null)
		return
	var d: float = p.vehicle.global_position.distance_to(t.global_position) if p.vehicle else INF
	var hidden := d > 500.0 and DangerClouds.density_at(t.global_position) > 0.4
	_lost = _lost + delta if d > reach * 1.2 or hidden else 0.0
	if _lost > LOSE_AFTER:
		p.set_target(null)
