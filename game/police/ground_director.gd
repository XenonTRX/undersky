class_name GroundDirector
extends Node
## Everyone else on the streets: traffic, patrols, pursuits, the bullion truck, Tumbledown's road pirates, hideouts.
## Exists on every peer; only the host's one thinks. Vehicles are ordinary entities, everything else that has to be seen
## (roadblocks, chatter) travels through Heat.to_all().
##
## For missions and races:
##   GroundDirector.instance.spawn_truck(island, from, to, opts) -> id    truck_cracked(id, pos), truck_arrived(id)
##   GroundDirector.instance.alarm(pos, amount)                           somebody pressed the button
##   GroundDirector.instance.set_quiet(true)                              thin traffic, patrols look away (races)

## Host only. The truck gave up its cargo: put the loot at pos. The wreck stays where it is.
signal truck_cracked(id: int, pos: Vector3)
## Host only. It got where it was going with the cargo aboard.
signal truck_arrived(id: int)

static var instance: GroundDirector


## Somebody the streets have to look real for: one crew member, in a car or in a ship close to the ground.
class Viewer:
	var peer := 0
	var car: Car              ## null when in a ship
	var body: Node3D
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var fwd := Vector3.FORWARD
	var island: StringName = &""
	var nav: RoadNav          ## null when not on an island
	var since := 0.0          ## when we first saw them here


var viewers: Array[Viewer] = []
var sirens: Array = []        ## [position, velocity] of every unit with its siren on
var quiet := false
var traffic: Traffic
var pursuit: Pursuit
var chatter: Chatter
var convoys: Array[Convoy] = []
var time := 0.0               ## s of simulation, so everything here also works at other time scales
var cost_ms := 0.0            ## smoothed cost of one tick of everything in here
var _peers := {}              ## peer -> Viewer
var _scan := 0.0
var _focus := 0
var _talk := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self: instance = null


func _ready() -> void:
	_ray.collision_mask = Tuning.LAYER_WORLD
	traffic = Traffic.new(self)
	pursuit = Pursuit.new(self)
	chatter = Chatter.new(self)
	add_child(Hideouts.new())


func _physics_process(dt: float) -> void:
	if not Net.is_host() or Entities._root == null: return
	var t0 := Time.get_ticks_usec()
	time += dt
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.2
		_find_viewers()
	for v in viewers:
		if is_instance_valid(v.body): _follow(v)
	pursuit.tick(dt)
	_talk += dt
	if _talk >= 0.2:
		chatter.tick(_talk); _talk = 0.0
	traffic.tick(dt)
	for i in range(convoys.size() - 1, -1, -1):
		convoys[i].tick(dt)
		if convoys[i].tidy(): convoys.remove_at(i)
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.02)


# ------------------------------------------------------------------ public API
func set_quiet(on: bool) -> void:
	quiet = on
	traffic.quiet = on


func alarm(pos: Vector3, amount: float = 1.0) -> void:
	Heat.add(amount, &"alarm", pos)


## Host, for every crime wherever it was reported from (see Heat.add).
func on_crime(reason: StringName, pos: Vector3) -> void:
	if Heat.level > 0: pursuit.at_crime(pos)
	if reason in [&"alarm", &"truck"] and Heat.level > 0: chatter.crime(reason, null, pos)
	elif reason == &"hit_and_run" and Heat.level > 0 and Heat.state != Heat.State.PURSUIT: chatter.crime(reason, chatter._lead(), pos)


## Host only. A bullion truck drives from -> to with an escort; see Convoy for opts. Returns its entity id, 0 if there is no road.
## Give it up with recall_truck().
func spawn_truck(island_id: StringName, from: Vector3, to: Vector3, opts: Dictionary = {}) -> int:
	if not Net.is_host() or Game.world.island(island_id) == null: return 0
	var c := Convoy.new(self, island_id, from, to, opts)
	if c.id != 0: convoys.append(c)
	return c.id


## Host only: the mission is over, drive off and disappear.
func recall_truck(id: int) -> void:
	for c in convoys:
		if c.id == id and not c.over: c._finish()


## A minor crime somebody noticed. Stricter islands take it more seriously.
func petty(amount: float, reason: StringName, pos: Vector3) -> void:
	var isl := Db.island_at(pos, 300.0)
	if quiet or isl == &"" or int(Db.ISLANDS[isl].police) == 0: return
	Heat.add(amount * (0.8 + 0.1 * int(Db.ISLANDS[isl].police)), reason, pos)


# ------------------------------------------------------------------ the crew
func _find_viewers() -> void:
	var seen := {}
	for e: Variant in Entities.by_id.values():
		if not is_instance_valid(e): continue
		var peer: int = e.owner_peer if e is Car or e is Ship else 0
		if peer == 0: continue
		if e is Car: seen[peer] = e
		elif not seen.has(peer) and (e as Ship).state != Ship.State.DEAD: seen[peer] = e
	viewers.clear()
	for peer: int in seen:
		var v: Viewer = _peers.get(peer)
		if v == null:
			v = Viewer.new(); v.peer = peer
			_peers[peer] = v
		v.body = seen[peer]
		v.car = v.body as Car
		_follow(v)
		var isl := Db.island_at(v.pos, 60.0)
		if v.car == null and isl != &"" and (v.pos.y > Db.ISLANDS[isl].pos.y + 170.0 or v.vel.length() > 120.0): isl = &""
		if isl != v.island:
			v.island = isl; v.since = time
			v.nav = RoadNav.of(Game.world.island(isl).roads) if isl != &"" else null
		viewers.append(v)
	for peer: int in _peers.keys():
		if not seen.has(peer): _peers.erase(peer)


func _follow(v: Viewer) -> void:
	v.pos = v.body.global_position
	v.fwd = -v.body.global_basis.z
	v.vel = v.car.velocity() if v.car else (v.body as Ship).velocity()


func viewer_of(peer: int) -> Viewer: return _peers.get(peer)


func nearest_viewer(pos: Vector3) -> Viewer:
	var best: Viewer = null
	var d := INF
	for v in viewers:
		var q := v.pos.distance_squared_to(pos)
		if q < d: d = q; best = v
	return best


## Crew members on an island, one after the other, so spawning is shared fairly.
func next_focus() -> Viewer:
	for i in viewers.size():
		_focus += 1
		var v := viewers[_focus % viewers.size()]
		if v.nav: return v
	return null


## True if nobody in the crew could be looking at this spot.
func hidden(pos: Vector3) -> bool:
	for v in viewers:
		var to := pos - v.pos
		var d := to.length()
		if d > 360.0: continue
		if d < 55.0: return false
		if v.car and d > 95.0 and to.dot(v.fwd) < -0.35 * d and v.vel.dot(v.fwd) > -1.0: continue
		if not blocked(v.pos + Vector3.UP * 2.4, pos + Vector3.UP * 1.1): return false
	return true


## True if the world is in the way.
func blocked(from: Vector3, to: Vector3) -> bool:
	_ray.from = from; _ray.to = to
	return not get_viewport().world_3d.direct_space_state.intersect_ray(_ray).is_empty()


# ------------------------------------------------------------------ placing cars
## Somewhere on the road between near and far metres from v that nobody can see: {hop, s, pos} or {}.
## ahead: 0 = anywhere, 1 = only in front of where v is going.
func find_spot(v: Viewer, near: float, far: float, room: float, tries: int, ahead: float) -> Dictionary:
	var fresh := time - v.since < 2.5      # nobody has had time to look around yet
	var best := {}; var best_score := -INF
	var dir := v.vel.normalized() if v.vel.length() > 5.0 else v.fwd
	for i in tries:
		var a := randf() * TAU
		var p := v.pos + Vector3(cos(a), 0, sin(a)) * lerpf(near, far, sqrt(randf()))
		var n := v.nav.locate(p, Vector3(randf() - 0.5, 0, randf() - 0.5), 70.0)
		if n.is_empty(): continue
		var hop: int = n.hop
		var s := clampf(n.s, v.nav.cut[hop], v.nav.length(hop) - v.nav.cut[hop ^ 1])
		if v.nav.exits[v.nav.end_node(hop)].size() < 2 and v.nav.length(hop) - s < 30.0: continue
		var pos := v.nav.at(hop, s, v.nav.lane_offset(hop))
		var d := pos.distance_to(v.pos)
		if d < (50.0 if fresh else near) or d > far + 60.0 or taken(pos, room): continue
		var front := (pos - v.pos).dot(dir) / maxf(d, 1.0)
		var score := front * ahead * 2.0 + randf() * (1.0 - ahead)
		if score <= best_score: continue
		if not (fresh and d > 60.0) and not hidden(pos): continue
		best_score = score
		best = {hop = hop, s = s, pos = pos}
	return best


func taken(pos: Vector3, room: float) -> bool:
	RoadDriver.refresh(get_tree())
	for p in RoadDriver._f_pos:
		if p.distance_squared_to(pos) < room * room: return true
	return false


static func on_road(nav: RoadNav, hop: int, s: float, u: float) -> Transform3D:
	return Transform3D(Basis.looking_at(nav.dir_at(hop, s)), nav.at(hop, s, u) + Vector3.UP * 0.25)


## Full simulation only where it can be told from the simple one.
func set_lod(c: Car, d: float, full: float) -> void:
	if c.lod == Car.LOD_SIMPLE:
		if d < full: c.lod = Car.LOD_FULL
	elif d > full + 15.0 and c.global_basis.y.y > 0.95: c.lod = Car.LOD_SIMPLE


# ------------------------------------------------------------------ messages from the host's director / to it
func on_net(what: StringName, args: Array) -> void:
	match what:
		&"doors": _open_doors(Entities.get_entity(int(args[0])))
		&"dark": _on_dark(args)
		&"block":
			if Game.world and Game.world.fx_root: Game.world.fx_root.add_child(Roadblock.build(args[0]))
		&"say": Radio.say(StringName(args[0]), args[1], StringName(args[2]), args[3], StringName(args[4]), args[5])


func on_ask(peer: int, what: StringName, _args: Array) -> void:
	match what:
		&"hide": pursuit.go_dark(peer)
		&"spiked":
			pursuit.stats.spiked += 1
			chatter.say(&"spiked", pursuit.suspect_of(peer))


## The bullion truck gives up: its back doors swing out on their hinges and the gold is there to see.
func _open_doors(truck: Node3D) -> void:
	if truck == null: return
	for side: Array in [["cargo_door_l", -1.9], ["cargo_door_r", 1.9]]:
		var door := truck.find_child(side[0], true, false) as Node3D
		if door: door.create_tween().tween_property(door, "rotation:y", door.rotation.y + float(side[1]), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_dark(args: Array) -> void:
	if int(args[0]) != Net.my_id(): return
	if args.size() > 2: Events.notify.emit("They're watching. Lose them first.", &"bad")
	elif args[1]: Events.notify.emit("Lights off. Sit tight.", &"good")
	else: Events.notify.emit("You're out in the open again", &"info")
