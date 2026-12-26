class_name ShopScreen
extends RailScreen
## What the garage and the hangar share: a vehicle on a stage, sections of ShopItems, a deck that explains the
## highlighted one, and a colour mixer. The vehicle on show always wears active build + highlighted item; the Profile only
## changes in ShopItem.use(), so leaving puts everything back by itself.

const DECK := Rect2(344, -232, 0, 158)
var show_room: ShowRoom
var deck: ShopDeck
var items: Array[ShopItem] = []
var current: ShopItem
var mixer: ColorMixer
var shown_build: Dictionary = {}         ## what is on the stage right now
var drill: ShopItem                      ## the item whose own list is open, if any
var _mix_item: ShopItem
var _mix_wait := 0.0
var _mix_dirty := false
var _car_mats: Array = []
var _ship_mats: Array = []


func _init() -> void:
	super()
	veil = Veil.SOLID
	show_credits = true
	rail_top = 140.0
	rail_row = 36.0
	rail_width = 250.0
	column_rect = Rect2(352, 138, 412, 516)


# --- for subclasses
func active_build() -> Dictionary: return {}
func put_on_show(_build: Dictionary) -> void: pass
func items_for(_id: StringName) -> Array[ShopItem]: return []
func shot_for(_name: StringName) -> Dictionary: return {}
func stats_for(_now: Dictionary, _then: Dictionary) -> Array: return []
func section_blurb(_id: StringName) -> String: return ""


func _ready() -> void:
	_car_mats = CarLook._mats.keys()
	_ship_mats = ShipPaint._cache.keys()
	super()


## Every shade tried in the mixer became a cached material. Keep only the ones that were there before.
func _exit_tree() -> void:
	for k: Variant in CarLook._mats.keys():
		if not k in _car_mats: CarLook._mats.erase(k)
	for k: Variant in ShipPaint._cache.keys():
		if not k in _ship_mats: ShipPaint._cache.erase(k)


func backdrop() -> void:
	add_child(show_room)
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.02, 0.01, 0.04, 0.88)); g.gradient.set_color(1, Color(0.02, 0.01, 0.04, 0.0))
	g.gradient.add_point(0.55, Color(0.02, 0.01, 0.04, 0.62))
	g.fill_to = Vector2(1, 0)
	var t := TextureRect.new()
	t.texture = g; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.anchor_right = 0.60


func build() -> void:
	deck = ShopDeck.new()
	put(deck, DECK)
	deck.anchor_right = 1.0; deck.offset_right = -PAD
	deck.go.connect(func() -> void: act())
	super()


func fill(id: StringName) -> void:
	_mix_item = null
	deck.mixing = false
	mixer = null
	drill = null
	_list(items_for(id), id)


func _list(what: Array[ShopItem], shot: StringName) -> void:
	items = what
	var at_rest: ShopItem = null
	for i in items:
		if i.title.begins_with("#"):
			section_label(i.title.substr(1))
			continue
		var b := SlabButton.make(i.title, SlabButton.Look.ROW, i.sub)
		b.silent = true
		b.custom_minimum_size.y = 56 if i.sub != "" else 46
		b.set_meta(&"item", i)
		b.focused.connect(func() -> void: highlight(i))
		b.pressed.connect(func() -> void:
			highlight(i)
			act())
		rows.add_child(b)
		if at_rest == null or i.opens.is_null() and i.state() == ShopItem.State.FITTED and at_rest.state() != ShopItem.State.FITTED: at_rest = i
	refresh()
	current = at_rest
	_present(active_build())
	show_room.go(shot_for(shot))
	_tell_deck()


## Back on the rail: show the vehicle as it really is.
func leave_rows() -> void:
	super()
	_present(active_build())
	show_room.go(shot_for(section))
	_tell_deck()


func highlight(i: ShopItem) -> void:
	current = i
	_present(i.preview(active_build()))
	show_room.go(shot_for(i.shot if i.shot != &"" else section))
	_tell_deck()


func _present(b: Dictionary) -> void:
	shown_build = b
	put_on_show(b)


func _tell_deck() -> void:
	if current == null: return
	deck.show_item(current, stats_for(active_build(), current.preview(active_build())) if current.show_stats else [])
	deck.offset_left = DECK.position.x if current.show_stats else DECK.position.x + 470.0


func refresh() -> void:
	for c in rows.get_children():
		if not c.has_meta(&"item"): continue
		var i: ShopItem = c.get_meta(&"item")
		var b := c as SlabButton
		var s := i.state()
		b.marked = s == ShopItem.State.FITTED
		b.locked = s == ShopItem.State.LOCKED
		b.tag = i.tag(); b.tag_color = i.tag_color()
		b.pips = i.pips
		if i.paint_field != &"":
			b.swatch = active_build().get(i.paint_field, Color.WHITE)
			b.tag = UiKit.money(i.price); b.tag_color = UiKit.GOLD if Profile.credits() >= i.price else UiKit.BAD
			b.marked = false
		if i.opens.is_valid():
			b.marked = false; b.locked = false
			b.tag = i.verbs[0]; b.tag_color = UiKit.COLD


## Enter, a click on the row, or a click on the deck.
func act() -> void:
	if current == null: return
	if _mix_item:
		_spray()
		return
	if current.paint_field != &"":
		Sfx.play(&"ui_accept", -4.0)
		_start_mixing(current)
		return
	if current.opens.is_valid():
		Sfx.play(&"ui_accept", -4.0)
		_open_drill(current)
		return
	var s := current.use()
	match s:
		ShopItem.State.FITTED:
			Sfx.play(&"ui_move", -4.0)
		ShopItem.State.OWNED: Sfx.play(&"ui_accept", -2.0)
		ShopItem.State.BUY: Sfx.play(&"ui_buy", -2.0)
		ShopItem.State.SHORT:
			Sfx.play(&"ui_denied", -2.0)
			stack.toast("%s short" % UiKit.money(current.price - Profile.credits()), &"bad")
		ShopItem.State.LOCKED:
			Sfx.play(&"ui_denied", -2.0)
			stack.toast(current.why, &"bad")
	if s in [ShopItem.State.OWNED, ShopItem.State.BUY]:
		after_change()


## Something was bought or fitted. Items that follow from the build (next upgrade stage) are rebuilt in place.
func after_change() -> void:
	var fresh: Array[ShopItem] = drill.opens.call() if drill else items_for(section)
	var k := 0
	for c in rows.get_children():
		while k < fresh.size() and fresh[k].title.begins_with("#"): k += 1
		if not c.has_meta(&"item") or k >= fresh.size(): continue
		var was: ShopItem = c.get_meta(&"item")
		var now := fresh[k]
		for prop: String in ["title", "sub", "blurb", "price", "why", "patch", "fitted", "owned", "pay", "fit", "swap", "pips", "verbs"]:
			was.set(prop, now.get(prop))
		(c as SlabButton).text = was.title; (c as SlabButton).sub = was.sub
		k += 1
	refresh()
	if current: _present(current.preview(active_build()))
	_tell_deck()


func _open_drill(i: ShopItem) -> void:
	drill = i
	clear_rows()
	section_label(i.title)
	_list(i.opens.call(), i.shot)
	_link()
	enter_rows()


func _reopen(at: String) -> void:
	open(section, true)
	for c in rows.get_children():
		if c.has_meta(&"item") and (c.get_meta(&"item") as ShopItem).title == at: (c as Control).grab_focus()


# ------------------------------------------------------------------ colour
func _start_mixing(i: ShopItem) -> void:
	_mix_item = i
	clear_rows()
	section_label(i.title)
	mixer = ColorMixer.make(active_build().get(i.paint_field, Color.WHITE))
	rows.add_child(mixer)
	mixer.changed.connect(func(_c: Color) -> void: _mix_dirty = true)
	var b := SlabButton.make("Spray it", SlabButton.Look.ACTION)
	b.silent = true
	b.pressed.connect(_spray)
	rows.add_child(b)
	mixer.tray.grab_focus()
	deck.mixing = true
	deck.queue_redraw()
	show_room.go(shot_for(i.shot if i.shot != &"" else section))
	refresh_hints()


func _process(delta: float) -> void:
	_mix_wait -= delta
	if _mix_dirty and _mix_wait <= 0.0 and mixer:
		_mix_dirty = false
		_mix_wait = 0.045
		var b := active_build().duplicate(true)
		b[_mix_item.paint_field] = mixer.color()
		_present(b)


func _spray() -> void:
	var f := _mix_item.paint_field
	var c := mixer.color()
	if (active_build()[f] as Color).to_html() == c.to_html():
		Sfx.play(&"ui_denied", -4.0)
		stack.toast("It is already that colour", &"info")
		return
	if Profile.credits() < _mix_item.price:
		Sfx.play(&"ui_denied", -2.0)
		stack.toast("%s short" % UiKit.money(_mix_item.price - Profile.credits()), &"bad")
		return
	if Profile.spend(_mix_item.price):
		_mix_item.fit.call(func(b: Dictionary) -> void: b[f] = c)
		Sfx.play(&"ui_buy", -2.0)
		_stop_mixing()


func _stop_mixing() -> void:
	_reopen(_mix_item.title)


func back() -> bool:
	if _mix_item:
		_stop_mixing()
		return true
	if drill:
		_reopen(drill.title)
		return true
	return super()


func enter_rows() -> void:
	if _mix_item: mixer.tray.grab_focus()
	else: super()


func hints() -> Array:
	if _mix_item: return [["Arrows", "Mix", Callable()], ["Enter", "Spray", _spray], ["Esc", "Keep the old colour", go_back]]
	return [["Enter", "Buy, fit", Callable()], ["Q E", "Section", Callable()], ["Drag", "Turn it round", Callable()], ["Esc", "Back", go_back]]
