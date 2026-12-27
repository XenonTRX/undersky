class_name JobsScreen
extends MenuScreen
## The job board: whatever Juno has next, then this island's contracts. Opened away from a board ({remote = true}) it
## shows the current job and the story, which comes over the radio; contracts are only on boards.

const KINDS := {&"vault": "Vault", &"truck": "Bullion truck", &"cores": "Data cores", &"courier": "Courier run", &"raid": "Air raid",
	&"hunt": "Bounty", &"relic": "Relic", &"race": "Race", &"story": "Story"}
const PORTRAIT := "res://assets/portraits/%s_%s.png"
const TILE := Rect2(850, 128, 330, 330)
static var stand_in: Array = []          ## offers to show when Missions has none (tests, screenshots)

var job: Dictionary = {}
var _rows: VBoxContainer
var _card: Control
var _go: SlabButton
var _island: StringName
var _blink := 2.5
var _t := 0.0
var _happy := 0.0
var _faces := {}                         ## path -> Texture2D. Drawing does not keep a texture alive, so this does


func _init() -> void:
	super()
	title = "Job board"
	show_credits = true
	toggle = &"jobs"


func build() -> void:
	_island = ctx.get("island", Game.world.current_island if Game.world and Game.world.current_island != &"" else Profile.data.last_island)
	set_title("Jobs" if ctx.get("remote", false) else "Job board", "On the radio" if ctx.get("remote", false) else String(Db.ISLANDS[_island].name))
	_rows = column(Rect2(PAD + 4, 140, 640, 0))
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill_card()
	_go = SlabButton.make("Take the job", SlabButton.Look.ACTION)
	_go.silent = true
	put(_go, Rect2(850, 706, 340, 64))
	_go.pressed.connect(act)
	_list()
	Events.offers_changed.connect(_list)
	Events.mission_started.connect(func(_m: Dictionary) -> void: _list())
	Events.mission_failed.connect(func(_m: Dictionary, _r: String) -> void: _list())


func _fill_card() -> void:
	body.add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.draw.connect(_draw_card)


func story() -> Dictionary:
	return Missions.call(&"story_next") if Missions.has_method(&"story_next") else {}


func _list() -> void:
	var keep := StringName(job.get("id", &""))
	var had := _rows.get_child_count() > 0 and _rows.is_ancestor_of(get_viewport().gui_get_focus_owner()) if is_inside_tree() and get_viewport().gui_get_focus_owner() else false
	for c in _rows.get_children():
		_rows.remove_child(c); c.queue_free()
	first = null
	job = {}
	var active: Dictionary = Missions.active
	if not active.is_empty():
		_head("On the job")
		_row(active)
	var next := story()
	if not next.is_empty() and next.get("id") != active.get("id"):
		_head("Juno's plan")
		_row(next)
	if ctx.get("remote", false):
		_note("Contracts are pinned up on job boards and in the hangar.")
	else:
		var list: Array = Missions.offers(_island)
		if list.is_empty(): list = stand_in
		list = list.filter(func(m: Dictionary) -> bool: return m.get("id") != active.get("id"))
		_head("Contracts")
		if list.is_empty(): _note("Nothing pinned up today. Try another island, or come back after a drive.")
		for m: Dictionary in list: _row(m)
	for c in _rows.get_children():
		if c is SlabButton and (first == null or (c.get_meta(&"job") as Dictionary).get("id") == keep): first = c
	_go.visible = first != null
	if first: _show((first as SlabButton).get_meta(&"job"))
	if had and first: first.grab_focus()
	_card.queue_redraw()


func _head(t: String) -> void:
	var l := UiKit.label(t.to_upper(), 16, UiKit.COLD, &"mono")
	l.custom_minimum_size.y = 28
	_rows.add_child(l)


func _note(t: String) -> void:
	var l := UiKit.label(t, 19, UiKit.TEXT.lerp(UiKit.DIM, 0.5))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(l)


func _row(m: Dictionary) -> void:
	var b := SlabButton.make(String(m.get("title", "Job")), SlabButton.Look.ROW, "%s, %s" % [KINDS.get(StringName(m.get("kind", &"")), "Job"), Db.ISLANDS[StringName(m.island)].name if Db.ISLANDS.has(StringName(m.get("island", &""))) else "open sky"])
	b.custom_minimum_size.y = 58
	b.silent = true
	b.tag = UiKit.money(int(m.get("payout", 0))); b.tag_color = UiKit.GOLD
	b.marked = m.get("id") == Missions.active.get("id", &"-")
	b.set_meta(&"job", m)
	b.focused.connect(func() -> void: _show(m))
	b.pressed.connect(func() -> void:
		_show(m)
		act())
	_rows.add_child(b)


func _show(m: Dictionary) -> void:
	job = m
	_happy = 0.9
	var mine: bool = m.get("id") == Missions.active.get("id", &"-")
	_go.text = "Drop the job" if mine else "Take the job"
	_go.accent = UiKit.COLD if mine else UiKit.HOT
	_go.locked = not mine and not Missions.active.is_empty()
	_go.queue_redraw()
	_card.queue_redraw()
	refresh_hints()


func act() -> void:
	if job.is_empty(): return
	if job.get("id") == Missions.active.get("id", &"-"):
		stack.push(AskScreen.make("Drop the job", "Whatever you are carrying for it is gone, and %s will hear about it." % Db.character(StringName(job.giver)).name, [["Drop it", func() -> void:
			Missions.abandon()
			_list()], ["Keep going", Callable()]]))
		return
	if not Missions.active.is_empty():
		Sfx.play(&"ui_denied", -2.0)
		stack.toast("Finish or drop the current job first", &"bad")
		return
	if Missions.accept(StringName(job.id)):
		Sfx.play(&"ui_buy", -2.0)
		close()
	else:
		Sfx.play(&"ui_denied", -2.0)
		stack.toast("Somebody else took that one", &"bad")
		_list()


func _process(delta: float) -> void:
	_t += delta
	_blink -= delta
	_happy = move_toward(_happy, 0.0, delta)
	if _blink < -0.12: _blink = randf_range(1.8, 4.5)
	_card.queue_redraw()


func _face(path: String) -> Texture2D:
	if not _faces.has(path): _faces[path] = load(path) if ResourceLoader.exists(path) else null
	return _faces[path]


## [text, small text] for how far away it is.
func distance(m: Dictionary) -> Array:
	if String(m.get("distance_text", "")) != "": return [m.distance_text, ""]
	var to := StringName(m.get("island", &""))
	if not Db.ISLANDS.has(to): return ["Open sky", ""]
	if to == _island: return ["Right here", ""]
	var d: float = (Db.ISLANDS[to].pos as Vector3).distance_to(Db.ISLANDS[_island].pos)
	return ["%.1f km" % (d / 1000.0), "%d s at cruise" % roundi(d / Tuning.CRUISE_SPEED)]


func _draw_card() -> void:
	if job.is_empty(): return
	var who := StringName(job.get("giver", &"juno"))
	var c := Db.character(who)
	var tint: Color = c.color
	var k := 0.12
	MenuKit.slab(_card, Rect2(820, 116, _card.size.x - 820 - PAD, 672), Color(0.035, 0.02, 0.07, 0.72), 30.0, 0.05)
	# portrait
	var p := MenuKit.lean_poly(TILE, 22.0, k)
	_card.draw_polygon(p, PackedColorArray([tint.darkened(0.55), tint.darkened(0.25), tint.darkened(0.75), tint.darkened(0.8), tint.darkened(0.8)]))
	for i in 7:
		var y := TILE.position.y + 24.0 + i * 46.0
		_card.draw_line(Vector2(TILE.position.x + (TILE.end.y - y) * k, y), Vector2(TILE.end.x - (y - TILE.position.y) * k, y), Color(tint, 0.10), 1.0)
	var frame := "happy" if _happy > 0.0 else ("blink" if _blink < 0.0 else "idle")
	var tex: Texture2D = null
	for f: String in [frame, "idle"]:
		if tex == null: tex = _face(PORTRAIT % [who, f])
	if tex:
		var bob := Vector2(0, sin(_t * 1.3) * 2.0)
		var uv := PackedVector2Array()
		for q in p: uv.append((q - TILE.position - bob) / TILE.size)
		_card.draw_colored_polygon(p, Color.WHITE, uv, tex)
	else:
		MenuKit.text(_card, TILE.position + Vector2(0, 220), String(c.name).left(1), 150, Color(tint, 0.7), &"title", TILE.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	MenuKit.edge(_card, p, tint, 2.0)
	# who, and the facts
	var x := TILE.end.x + 26.0
	var wide := _card.size.x - PAD - x - 26.0
	MenuKit.text(_card, Vector2(x + 6, 164), String(c.name), 27, tint.lerp(Color.WHITE, 0.35), &"title", wide)
	MenuKit.text(_card, Vector2(x, 192), String(c.role), 18, UiKit.DIM, &"body", wide)
	var d := distance(job)
	var facts := [["Kind", KINDS.get(StringName(job.get("kind", &"")), "Job"), ""], ["Where", Db.ISLANDS[StringName(job.island)].name if Db.ISLANDS.has(StringName(job.get("island", &""))) else "Open sky", ""], ["Distance", d[0], d[1]], ["Tier", "", ""]]
	for i in facts.size():
		var y := 236.0 + i * 54.0
		MenuKit.text(_card, Vector2(x, y), facts[i][0], 16, UiKit.COLD, &"mono")
		MenuKit.text(_card, Vector2(x, y + 24), facts[i][1], 20, UiKit.TEXT, &"mono", wide)
		if facts[i][2] != "": MenuKit.text(_card, Vector2(x + MenuKit.text_width(facts[i][1], 20, &"mono") + 12.0, y + 24), facts[i][2], 17, UiKit.DIM)
	for i in 5:
		MenuKit.slab(_card, Rect2(x + i * 30.0, 236.0 + 3 * 54.0 + 10.0, 30, 16), (UiKit.HOT if i < int(job.get("tier", 1)) else Color(1, 1, 1, 0.12)))
	# the job
	MenuKit.text(_card, Vector2(868, 512), String(job.get("title", "Job")).to_upper(), 36, UiKit.TEXT, &"title", _card.size.x - 868 - PAD - 20)
	_card.draw_multiline_string(UiKit.font(&"body"), Vector2(860, 552), String(job.get("brief", "")), HORIZONTAL_ALIGNMENT_LEFT, _card.size.x - 860 - PAD - 50, 21, 4, UiKit.TEXT.lerp(UiKit.DIM, 0.25))
	MenuKit.text(_card, Vector2(1222, 728), "EACH OF YOU GETS" if Net.online else "PAYS", 15, UiKit.DIM, &"mono")
	MenuKit.text(_card, Vector2(1220, 764), UiKit.money(int(job.get("payout", 0))), 34, UiKit.GOLD, &"mono")


func hints() -> Array:
	if job.is_empty(): return [["Esc", "Back", go_back]]
	return [["Up Down", "Choose", Callable()], ["Enter", _go.text, Callable()], ["Esc", "Back", go_back]]
