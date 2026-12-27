class_name Hud
extends CanvasLayer
## Everything drawn over the world while you play. Works out what is going on once per frame, then lets each
## instrument (a HudWidget) decide whether its picture changed. Also owns target selection.
##
## Bottom left: who is talking. Bottom centre: what keeps you alive. Bottom right: the machine. Right: altitude.
## Top left: what to do. Top centre: the law and the news. Top right: who you are shooting at, or racing.

const MARGIN := 30.0
const WIDEST := 2.06              ## on ultrawide screens the panels stay within this many heights
const RADIO_SCALE := 0.82

static var paint_usec := 0        ## time spent painting, for tests/bots/hud_perf.gd
static var paints := 0
static var tick_usec := 0

var eye := HudEye.new()
var radar := HudRadar.new()
var safe := Rect2(30, 30, 1540, 840)
var flying := false
var driving := false
var landed := false
var racing := false
var murk := 0.0                   ## 0..1 danger cloud density at the vehicle
var objective_at: Variant = null  ## Vector3 or null
var objective_island: StringName = &""
var objective_kind := ""
var crew: Array = []              ## [{peer, name, color, node, me}] everybody but us
var fake_missiles: Array = []     ## bots: stand-in for Combat.incoming()

var root: Control
var radio: RadioPanel
var sight: HudSight
var notices: HudNotices
var vignette: HudVignette
var cards: HudCards
var prompt: HudPrompt
var _coached := {}                ## hints given since the game started
var _groups: Dictionary = {}      ## name -> {node: Control, widgets: Array, a: float}
var _static_mat: ShaderMaterial
var _static := 0.0
var _slow := 0.0
var _quarry := 0                  ## objective entity already offered as a target
var _size := Vector2.ZERO


func _ready() -> void:
	layer = 5
	process_priority = 500        # after the camera has settled, so markers sit on what they mark
	root = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_static_mat = ShaderMaterial.new()
	_static_mat.shader = preload("res://ui/hud/interference.gdshader")

	_group(&"back", [HudVignette])
	_group(&"world", [HudMarks])
	_group(&"flight", [HudAltitude, HudVitals, HudSpeed, HudWeapons, HudTargetPanel, HudContacts])
	_group(&"street", [HudCluster, HudStyle])
	_group(&"shared", [HudObjective, HudCrew, HudCredits, HudRace, HudHeat, HudNotices, HudPrompt])
	_group(&"sight", [HudSight])
	radio = (preload("res://ui/radio/radio_panel.tscn") as PackedScene).instantiate()
	radio.scale = Vector2.ONE * RADIO_SCALE
	root.add_child(radio)
	(radio.get_node(^"Role") as Label).add_theme_font_size_override(&"font_size", 17) # 14 px once scaled
	_group(&"cards", [HudCards])

	Events.entity_damaged.connect(_on_damaged)
	Events.entity_destroyed.connect(_on_destroyed)
	Events.target_changed.connect(func(e: Node3D) -> void:
		if e: Sfx.play(&"lock_on", -8.0))
	_layout()


func _group(id: StringName, scripts: Array) -> void:
	var g := Control.new()
	g.name = String(id).capitalize()
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.use_parent_material = true
	root.add_child(g)
	var made: Array = []
	for s: GDScript in scripts:
		var w: HudWidget = s.new()
		w.hud = self
		g.add_child(w)
		made.append(w)
		if w is HudSight: sight = w
		elif w is HudNotices: notices = w
		elif w is HudVignette: vignette = w
		elif w is HudCards: cards = w
		elif w is HudPrompt: prompt = w
	_groups[id] = {node = g, widgets = made, a = 0.0}


func _layout() -> void:
	_size = root.get_viewport_rect().size
	var w := minf(_size.x, _size.y * WIDEST)
	safe = Rect2((_size.x - w) * 0.5 + MARGIN, MARGIN, w - MARGIN * 2.0, _size.y - MARGIN * 2.0)
	for g: Dictionary in _groups.values():
		for wd: HudWidget in g.widgets: wd.place(safe)
	radio.position = Vector2(safe.position.x - 8.0, safe.end.y - 208.0 * RADIO_SCALE + 4.0)


# ------------------------------------------------------------------ what the instruments ask
func player() -> PlayerController: return Game.player

func vehicle() -> Node3D:
	var v := Game.vehicle()
	return v if is_instance_valid(v) and v.is_inside_tree() else null

func ship() -> Ship: return vehicle() as Ship
func car() -> Car: return vehicle() as Car

func target() -> Node3D:
	var t: Variant = Game.player.target if Game.player else null
	return t if is_instance_valid(t) else null


## Where the aiming cursor is on screen.
func cursor() -> Vector2:
	var reach := eye.size.y * PilotInput.RADIUS
	if Dev.active and not Dev.has("human"): # bots steer directly; show the cursor a human would have needed
		var s := ship()
		var want := Vector2(s.input.steer.x, -s.input.steer.y) if s else Vector2.ZERO
		return eye.centre + want.normalized() * reach * (pow(minf(want.length(), 1.0), 1.0 / 1.6) * (1.0 - PilotInput.DEAD) + PilotInput.DEAD * signf(want.length()))
	if PilotInput._pad.length() > 0.02:
		return eye.centre + PilotInput._pad * reach
	return root.get_viewport().get_mouse_position()


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var p := Game.player
	var v := vehicle()
	visible = p != null and v != null and not Game.in_menu
	if not visible:
		return
	if root.get_viewport_rect().size != _size:
		_layout()
	eye.look(p.camera, _size)
	flying = p.mode == PlayerController.Mode.FLYING
	driving = p.mode == PlayerController.Mode.DRIVING
	landed = p.mode == PlayerController.Mode.LANDED
	racing = Races.running()
	murk = DangerClouds.density_at(v.global_position) if flying else 0.0
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.25
		_find_crew()
	_find_objective()
	if flying or driving:
		radar.tick(p, delta, murk)
	if driving and v.speed() > 6.0:
		coach(&"driving", "[%s] Change camera    [%s] Back on the road" % [Controls.key(&"camera"), Controls.key(&"car_reset")])
	if flying and Settings.get_v(&"auto_target") and radar.auto_pick(p, eye, delta):
		coach(&"targets", "[%s] Target under the cursor    [%s] Next    [1] to    [%d] From the list" % [Controls.key(&"target_nearest"), Controls.key(&"target_next"), HudRadar.ROWS])
	_interfere(delta)
	_show(&"world", flying or driving, delta)
	_show(&"flight", flying, delta)
	_show(&"street", driving, delta)
	var here := p.mode != PlayerController.Mode.DEAD
	_show(&"shared", here, delta)
	for id: StringName in [&"back", &"sight", &"cards"]: _show(id, true, delta)
	tick_usec += Time.get_ticks_usec() - t0


func _show(id: StringName, on: bool, delta: float) -> void:
	var g: Dictionary = _groups[id]
	g.a = move_toward(g.a, 1.0 if on else 0.0, delta * 5.0)
	var n: Control = g.node
	n.visible = g.a > 0.0
	n.modulate.a = g.a
	if n.visible:
		for w: HudWidget in g.widgets: w.tick(delta)


## Danger clouds get into the wiring. The material is only there while it does something.
func _interfere(delta: float) -> void:
	_static = lerpf(_static, murk, 1.0 - exp(-3.0 * delta))
	var on := _static > 0.03
	if on != (root.material != null):
		root.material = _static_mat if on else null
		for g: Dictionary in _groups.values(): (g.node as Control).use_parent_material = true
	if on:
		_static_mat.set_shader_parameter(&"amount", _static)
		_static_mat.set_shader_parameter(&"clock", fmod(Time.get_ticks_msec() / 1000.0, 100.0))


func _find_objective() -> void:
	var o: Dictionary = Missions.objective
	objective_at = null
	objective_kind = String(o.get("kind", ""))
	objective_island = StringName(o.get("island", &"")) if o.get("island") else &""
	var e := Entities.get_entity(int(o.get("entity", 0) if o.get("entity") else 0))
	if e:
		objective_at = e.global_position
		if e.entity_id != _quarry and HudRadar.alive(e) and target() == null and (e is Car) == driving:
			_quarry = e.entity_id # once, so letting go of it stays let go
			Game.player.set_target(e)
	elif o.get("pos") is Vector3:
		objective_at = o.pos
	elif objective_kind in ["escape", "land"] and driving and is_instance_valid(Game.player.ship):
		objective_at = Game.player.ship.global_position


func _find_crew() -> void:
	crew.clear()
	if Net.roster.size() < 2:
		return
	var by_peer := {}
	for e: Variant in Entities.by_id.values():
		if is_instance_valid(e) and int(e.get(&"owner_peer") if e.get(&"owner_peer") != null else 0) != 0 and HudRadar.alive(e):
			if e is Car or not by_peer.has(e.owner_peer): # out driving beats parked ship
				by_peer[e.owner_peer] = e
	for peer: int in Net.roster:
		if peer != Net.my_id():
			crew.append({peer = peer, name = Net.callsign(peer), color = Net.roster[peer].get("color", UiKit.GOOD), node = by_peer.get(peer)})


# ------------------------------------------------------------------ targeting and events
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (flying or driving) or (Dev.active and not Dev.has("human")):
		return
	if event.is_action_pressed(&"target_nearest"):
		radar.pick_near_cursor(Game.player, eye, cursor() if flying else eye.centre)
	elif event.is_action_pressed(&"target_next"):
		radar.pick_next(Game.player)
	elif flying and event is InputEventKey and event.is_action_pressed(&"target_row"):
		radar.pick_row(Game.player, event.physical_keycode - KEY_1)


## Keys worth knowing, shown where F's prompt goes the first two times they matter and never again.
func coach(id: StringName, text: String) -> void:
	if (Dev.active and not Dev.has("coach")) or _coached.has(id): return
	_coached[id] = true
	var seen: Dictionary = Profile.data.get_or_add("coached", {})
	if int(seen.get(id, 0)) >= 2: return
	seen[id] = int(seen.get(id, 0)) + 1
	prompt.coach(text)


func _on_damaged(id: int, amount: float, source: int, pos: Vector3) -> void:
	var v := vehicle()
	if v == null:
		return
	if id == v.entity_id:
		var from := Entities.get_entity(source)
		var strength := clampf(amount / 80.0, 0.1, 1.0)
		sight.hurt(from.global_position if from and from != v else pos, strength)
		vignette.hurt(strength)
	elif source == v.entity_id:
		sight.hit()


func _on_destroyed(id: int, killer: int) -> void:
	var v := vehicle()
	if v and killer == v.entity_id and id != killer:
		sight.kill()
		var e := Entities.get_entity(id)
		if e: notices.push("%s destroyed" % HudRadar._name_of(e), &"kill")
