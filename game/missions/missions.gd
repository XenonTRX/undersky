extends Node
## Heists, contracts and the story. The host runs the active job (MissionRun); everybody else sees a mirror of it.
##
## active: {id, title, giver (character id), kind, island, payout, tier, brief, story: bool, distance_text}. {} when idle.
##   kind: vault | truck | cores | courier | raid | hunt | relic | race | story. island is where it happens.
## objective: {text, kind: goto|steal|hack|chase|escape|kill|deliver|land, island, pos: Vector3 or null,
##             entity: int, progress: 0..1, time_left: float or -1}   plus count, total (0 when there is nothing to count)
##   It is the LOCAL player's: with several targets it points at the nearest one left, on the way out at your own ship.
##   The dictionary is updated in place; Events.objective_changed only fires when what to do changes.
##
## For job boards: offers(island), accept(id), abandon(), story_next(), story_list(). Any peer may call them.
## Loot belongs to whoever carries it. It is lost if they are busted or destroyed and only pays once off the island.

const TICK := 0.1
const OFFERS := 5                  ## per island
const REFRESH := 240.0             ## s between one offer per island going stale
const LOW_CANDLE_STEP := 40.0      ## m the seventh island rises per contract, once the story is over

var active: Dictionary = {}
var objective: Dictionary = {}
var loot := 0                      ## credits' worth of cargo aboard, lost if you die

var view: Dictionary = {}          ## everything the host shares, see MissionRun.view()
var run: MissionRun                ## host only
var extras: MissionExtras          ## host only: NPC ships and trucks this module flies itself
var scene: MissionScene            ## markers, beams and loot in the world, on every peer

var _board := {}                   ## island -> Array of [seed, rank]
var _story := 0                    ## the session's story progress (the host's)
var _accum := 0.0
var _aim_t := 0.0
var _refresh_t := 0.0
var _seed := 0
var _aim_key := ""
var _beat := 0
var _talk: Array = []              ## [step, lines] waiting for the radio
var _talk_step := 0


func _ready() -> void:
	Events.world_ready.connect(_on_world_ready)
	Events.entity_destroyed.connect(_on_destroyed)
	Events.entity_damaged.connect(func(id: int, amount: float, source: int, _p: Vector3) -> void:
		if run: run.on_damaged(id, amount, source))
	Events.race_finished.connect(func(r: Dictionary) -> void: _tell(&"race", {id = r.get("id", &""), won = r.get("won", false), beat = r.get("beat", [])}))
	Events.busted.connect(func() -> void: _tell(&"busted"))
	Events.relic_found.connect(func(id: StringName) -> void: _tell(&"relic", id))
	Events.roster_changed.connect(func() -> void: if run: run.on_roster())


# ================================================================== for menus
## Contracts on this island's board, easiest first. The story job is not among them, see story_next().
func offers(island_id: StringName) -> Array:
	var out := []
	for o: Array in _board.get(island_id, []):
		out.append(MissionRun.public(Contracts.make(island_id, o[0], o[1])))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.payout < b.payout)
	return out


## The next story job, or {} once the story is told.
func story_next() -> Dictionary:
	return MissionRun.public(Story.job(_story)) if _story < Story.count() else {}


## All ten jobs with done/locked flags. Finished ones can be accepted again for half the money.
func story_list() -> Array:
	var out := []
	for i in Story.count():
		var d := MissionRun.public(Story.job(i))
		d.done = i < _story; d.locked = i > _story
		if d.done: d.payout = d.payout / 2
		out.append(d)
	return out


func accept(mission_id: StringName) -> bool:
	if not active.is_empty():
		Events.notify.emit("Finish or drop the current job first", &"bad")
		return false
	if _find(mission_id).is_empty():
		return false
	_rpc_accept.rpc_id(1, mission_id)
	return true


func abandon() -> void:
	if not active.is_empty():
		_rpc_abandon.rpc_id(1)


func reset() -> void:
	_drop_run()
	_board = {}
	_talk = []; _talk_step = 0
	_accum = 0.0; _refresh_t = 0.0
	_show({})


func sync_to(peer: int) -> void:
	_rpc_board.rpc_id(peer, _board, _story)
	_rpc_view.rpc_id(peer, view)


func _find(id: StringName) -> Dictionary:
	var s := Story.index_of(id)
	if s >= 0:
		if s > _story: return {}
		var d := Story.job(s)
		if s < _story:
			d.replay = true; d.payout = int(d.payout) / 2
		return d
	for isl: StringName in _board:
		for o: Array in _board[isl]:
			if Contracts.id_of(isl, o[0]) == id:
				return Contracts.make(isl, o[0], o[1])
	return {}


# ================================================================== host
func _on_world_ready() -> void:
	scene = MissionScene.new()
	scene.name = "MissionScene"
	Game.world.add_child(scene)
	LowCandle.update()
	if not Net.is_host():
		return
	_story = int(Dev.opt("story", str(Profile.data.story))) if Dev.active else int(Profile.data.story)
	_seed = int(Dev.opt("board", "7")) if Dev.active else int(Time.get_unix_time_from_system())
	for isl: StringName in Db.ISLANDS:
		_board[isl] = []
		for i in OFFERS: _board[isl].append(_new_offer(isl))
	_share_board()
	if Dev.has("mission"):
		_rpc_accept(StringName(Dev.opt("mission")))
	elif not Dev.active and _story == 0:
		await get_tree().create_timer(2.0).timeout # a new player's first job finds them
		if Game.world and active.is_empty() and _story == 0:
			_rpc_accept(Story.job(0).id)


## Kinds rotate through the board so it is never five of the same.
func _new_offer(isl: StringName) -> Array:
	_seed += 1
	var taken: Array = _board[isl].map(func(o: Array) -> StringName: return Contracts.kind_of(isl, o[0]))
	var pick := 0
	for k in 40:
		pick = absi(hash([_seed, isl, k])) % 1000000
		if Contracts.kind_of(isl, pick) not in taken: break
	return [pick, _story]


func _share_board() -> void:
	_rpc_board.rpc(_board, _story)


func _physics_process(delta: float) -> void:
	if Game.world == null or Game.player == null:
		return
	_pump_radio()
	if not active.is_empty():
		_local(delta)
	if not Net.is_host():
		return
	if extras:
		extras.tick(delta)
	_accum += delta
	if _accum < TICK:
		return
	if run:
		run.tick(_accum)
		if run and run.dirty:
			run.dirty = false
			_rpc_view.rpc(run.view())
		elif run:
			_rpc_pulse(run.progress, run.time_left())
			_beat += 1
			if Net.online and _beat % 4 == 0:
				_rpc_pulse.rpc(run.progress, run.time_left())
	_refresh_t += _accum
	if _refresh_t > REFRESH:
		_refresh_t = 0.0
		for isl: StringName in _board:
			_board[isl].pop_front()
			_board[isl].append(_new_offer(isl))
		_share_board()
	_accum = 0.0


@rpc("any_peer", "reliable", "call_local")
func _rpc_accept(id: StringName) -> void:
	if not Net.is_host() or run != null or Game.world == null:
		return
	var def := _find(id)
	if def.is_empty():
		return
	if extras == null:
		extras = MissionExtras.new()
	run = MissionRun.new(def, self)
	run.advance()
	run.dirty = false
	_rpc_view.rpc(run.view())


@rpc("any_peer", "reliable", "call_local")
func _rpc_abandon() -> void:
	if Net.is_host() and run:
		finish(false, "Job dropped")


## MissionRun calls this when the job is over, one way or the other.
func finish(ok: bool, reason: String = "") -> void:
	var def := run.def
	var pay := run.payout() if ok else 0
	var pub := MissionRun.public(def)
	pub.replay = def.get("replay", false)
	var gift: Array = def.get("gift", [])
	_drop_run()
	_rpc_view.rpc({})
	if def.story:
		if ok and not pub.replay:
			_story = maxi(_story, Story.index_of(def.id) + 1)
	else:
		for isl: StringName in _board:
			for i in _board[isl].size():
				if Contracts.id_of(isl, _board[isl][i][0]) == def.id: # taken jobs leave the board either way
					_board[isl][i] = _new_offer(isl)
	_share_board()
	_rpc_end.rpc(ok, pub, pay, reason, _story, gift if ok and not pub.replay else [])
	var words: Array = def.get("ending" if ok else "failed", [])
	if not words.is_empty():
		talk(words, 9999)


func _drop_run() -> void:
	if extras:
		extras.cleanup()
	run = null


## Things only the peer they happen to knows about.
func _tell(what: StringName, arg: Variant = null) -> void:
	if not active.is_empty():
		_rpc_tell.rpc_id(1, what, arg)


@rpc("any_peer", "reliable", "call_local")
func _rpc_tell(what: StringName, arg: Variant) -> void:
	if run:
		run.on_told(_sender(), what, arg)


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else Net.my_id()


func _on_destroyed(id: int, _killer: int) -> void:
	if run:
		run.on_destroyed(Entities.get_entity(id))


## An exchange that belongs to a step. Exchanges play whole and in order; one whose moment has passed is dropped, so a
## crew that drives faster than Juno talks never hears about the bag they delivered two streets ago.
func talk(lines: Array, step: int) -> void: _rpc_talk.rpc(lines, step)


@rpc("authority", "reliable", "call_local")
func _rpc_talk(lines: Array, step: int) -> void:
	_talk.append([step, lines])
	_talk_step = step


func _pump_radio() -> void:
	if _talk.is_empty() or int(Radio.current.get("prio", 0)) >= 2: return
	var barks: Array = Radio._queue
	if barks.any(func(l: Dictionary) -> bool: return l.prio >= 2): return
	var next: Array = _talk.pop_front()
	if _talk_step != 9999 and _talk_step - int(next[0]) >= 2: return
	Radio._queue = []
	for l: Array in next[1]:
		Radio.say(StringName(l[0]), String(l[1]), StringName(l[2]) if l.size() > 2 else &"neutral", 2)
	Radio._queue.append_array(barks) # chatter waits its turn


func sound(id: StringName, pos: Vector3) -> void: _rpc_sound.rpc(id, pos)


@rpc("authority", "unreliable", "call_local")
func _rpc_sound(id: StringName, pos: Vector3) -> void:
	Sfx.play_at(id, pos)


## Races start on the peer who is sitting at the line.
## Host: the job itself has Lancers in the air right now, so the ones that come with Heat hold back until that fight is over.
func law_fight() -> bool: return run != null and MissionRun.brings_law(run.step)


func ask_race(peer: int, id: StringName) -> void: _rpc_race.rpc_id(peer, id)


@rpc("authority", "reliable", "call_local")
func _rpc_race(id: StringName) -> void:
	if not Races.start(id): _tell(&"no_race", Heat.state == Heat.State.PURSUIT or Game.player == null or Game.player.mode != PlayerController.Mode.DRIVING)


## 3, 2, 1, 0 = go, for races this module runs itself.
func count_down(n: int) -> void: _rpc_count.rpc(n)


@rpc("authority", "reliable", "call_local")
func _rpc_count(n: int) -> void:
	Events.race_countdown.emit(n)
	Sfx.play(&"race_go" if n == 0 else &"race_beep")


# ================================================================== mirrored to everyone
@rpc("authority", "reliable", "call_local")
func _rpc_board(board: Dictionary, story: int) -> void:
	_board = board; _story = story
	Events.offers_changed.emit()


@rpc("authority", "reliable", "call_local")
func _rpc_view(v: Dictionary) -> void:
	_show(v)


@rpc("authority", "unreliable_ordered")
func _rpc_pulse(progress: float, time_left: float) -> void:
	if not objective.is_empty():
		objective.progress = progress
		objective.time_left = time_left


@rpc("authority", "reliable", "call_local")
func _rpc_end(ok: bool, mission: Dictionary, pay: int, reason: String, story: int, gift: Array) -> void:
	if not ok:
		_talk.clear()
		Radio._queue = Radio._queue.filter(func(l: Dictionary) -> bool: return l.prio < 2)
		Sfx.play(&"mission_fail")
		Events.mission_failed.emit(mission, reason)
		return
	Sfx.play(&"mission_done")
	Profile.bump("heists")
	if mission.story:
		Profile.data.story = maxi(int(Profile.data.story), story)
	elif story >= Story.count():
		LowCandle.raise(LOW_CANDLE_STEP)
	if gift.size() == 2 and not Profile.has_part(gift[0], gift[1]):
		Profile.add_part(gift[0], gift[1])
	if pay > 0:
		Profile.earn(pay, String(mission.title))
	Profile.save()
	LowCandle.update()
	Events.mission_completed.emit(mission, pay)


func _show(v: Dictionary) -> void:
	var was: StringName = active.get("id", &"")
	view = v
	active = v.get("active", {})
	loot = int(v.get("loot", 0))
	if is_instance_valid(scene):
		scene.show_view(v)
	if active.is_empty():
		if was != &"":
			objective = {}; _aim_key = ""
			Events.objective_changed.emit({})
		return
	if was != active.id:
		Events.mission_started.emit(active)
		Sfx.play(&"mission_start")
	_aim_key = ""
	_resolve()


# ================================================================== the local player's objective
func _local(delta: float) -> void:
	if objective.get("time_left", -1.0) > 0.0:
		objective.time_left = maxf(objective.time_left - delta, 0.0)
	_aim_t -= delta
	if _aim_t <= 0.0:
		_aim_t = 0.2
		_resolve()
	var me := Game.player.ship
	if view.get("no_cruise", false) and is_instance_valid(me):
		me.cruise_locked_until = Ship.now() + 0.4


## Fills in what differs from player to player: the nearest target, your own ship, a free pad.
func _resolve() -> void:
	var o: Dictionary = view.get("objective", {})
	if o.is_empty() or Game.player == null or Game.player.vehicle == null or not is_instance_valid(Game.player.vehicle):
		if objective.is_empty() and not o.is_empty():
			_put(o, o.text, o.kind, o.get("pos"))
		return
	var p := Game.player
	var here: Vector3 = p.vehicle.global_position
	var text: String = o.text
	var kind: StringName = o.kind
	var pos: Variant = o.get("pos")
	var entity := int(o.get("entity", 0))
	match o.aim:
		&"targets":
			var best := INF
			pos = null
			for k: Dictionary in view.markers:
				var d: float = here.distance_squared_to(k.pos)
				if not k.done and d < best:
					best = d; pos = k.pos
			# Work on the ground, and we are still up here: the way to it is a pad.
			if pos != null and not o.get("air", false) and p.mode == PlayerController.Mode.FLYING:
				pos = _pad_near(o.island, here)
		&"pad":
			pos = _pad_near(o.island, here)
		&"entity":
			var e := Entities.get_entity(entity)
			if e: pos = e.global_position
		&"group":
			var e := _nearest_of(o.group, here)
			if e: pos = e.global_position; entity = e.entity_id if e is Ship or e is Car else 0 # crates are not for aiming at
		&"extract":
			var mine: bool = view.carry.has(Net.my_id()) or view.carry.is_empty()
			var isl: String = Db.ISLANDS[o.island].name
			if p.mode == PlayerController.Mode.DRIVING:
				text = "Get the loot back to your ship" if mine and loot > 0 else "Get back to your ship"
				pos = p.ship.global_position if is_instance_valid(p.ship) else null
			elif p.mode == PlayerController.Mode.LANDED:
				text = "Take off from %s" % isl
			elif mine:
				text = "Get clear of %s" % isl
			else:
				text = "Cover the crew until the loot is off %s" % isl
	_put(o, text, kind, pos, entity)


func _nearest_of(ids: Array, here: Vector3) -> Node3D:
	var out: Node3D = null
	for id: int in ids:
		var e := Entities.get_entity(id)
		if e and (out == null or here.distance_squared_to(e.global_position) < here.distance_squared_to(out.global_position)):
			out = e
	return out


func _pad_near(island_id: StringName, here: Vector3) -> Variant:
	var isl := Game.world.island(island_id)
	if isl == null: return null
	var best: Variant = null
	var best_d := INF
	for pad in isl.pads:
		var d := here.distance_squared_to(pad.global_position)
		if (pad.occupied_by == 0 or pad == Game.player.ship.pad) and d < best_d:
			best = pad.global_position; best_d = d
	return best


func _put(o: Dictionary, text: String, kind: StringName, pos: Variant, entity: int = 0) -> void:
	objective.text = _keys(text)
	objective.kind = kind
	objective.island = o.island
	objective.pos = pos
	objective.entity = entity
	objective.count = int(o.get("count", 0)); objective.total = int(o.get("total", 0))
	if _aim_key == "" or not objective.has("progress"):
		objective.progress = o.progress; objective.time_left = o.time_left
	var spot := "" if pos == null or o.aim in [&"entity", &"group", &"extract"] else str((pos as Vector3).snappedf(4.0))
	var key := "%s|%s|%s|%s" % [text, kind, objective.entity, spot]
	if key != _aim_key:
		_aim_key = key
		Events.objective_changed.emit(objective)


## "{key:ship_cruise}" becomes whatever this player has to press.
static func _keys(text: String) -> String:
	var at := text.find("{key:")
	while at >= 0:
		var end := text.find("}", at)
		text = text.substr(0, at) + "[" + Controls.key(StringName(text.substr(at + 5, end - at - 5))) + "]" + text.substr(end + 1)
		at = text.find("{key:")
	return text


# ================================================================== markers call these on the peer that used them
func marker_used(key: int) -> void: _rpc_marker.rpc_id(1, key, true)
func marker_touched(key: int) -> void: _rpc_marker.rpc_id(1, key, false)


@rpc("any_peer", "reliable", "call_local")
func _rpc_marker(key: int, used: bool) -> void:
	if run:
		run.on_marker(_sender(), key, used)
