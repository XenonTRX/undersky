class_name ShopItem
extends RefCounted
## One line in a shop. Knows its state, what the build looks like with it on, and how to buy and fit it.
## Previewing never touches the Profile; only use() does.

enum State { FITTED, OWNED, BUY, SHORT, LOCKED }

var title := ""
var sub := ""
var blurb := ""
var price := 0
var why := ""                            ## why it is locked; empty when it is not
var patch := func(_b: Dictionary) -> void: pass          ## puts it on a build
var fitted := func() -> bool: return false
var owned := func() -> bool: return false
var pay := func() -> bool: return false                  ## takes the money and records ownership
var fit := func(_p: Callable) -> void: pass              ## Profile.edit_car, Profile.edit_ship or switching vehicle
var swap := Callable()                   ## () -> Dictionary, when previewing means another vehicle altogether
var shot: StringName = &""
var show_stats := false
var paint_field: StringName = &""        ## opens the colour mixer for this field instead
var opens := Callable()                  ## () -> Array[ShopItem], a list of its own (what to put on this mount)
var pips := Vector2i(-1, 0)
var verbs := ["Fitted", "Fit", "Buy and fit"]
var owned_word := "Owned"


static func make(p_title: String, p_blurb: String = "", p_price: int = 0) -> ShopItem:
	var i := ShopItem.new()
	i.title = p_title; i.blurb = p_blurb; i.price = p_price
	return i


## A cosmetic owned by key.
func cosmetic(key: StringName, p_fitted: Callable, p_patch: Callable, p_fit: Callable) -> ShopItem:
	fitted = p_fitted; patch = p_patch; fit = p_fit
	owned = func() -> bool: return price == 0 or PriceList.owns(key)
	pay = func() -> bool: return PriceList.buy(key, price)
	return self


## A part from Db, owned through Profile.data.parts[category].
func part(category: String, id: StringName, p_fitted: Callable, p_patch: Callable, p_fit: Callable) -> ShopItem:
	fitted = p_fitted; patch = p_patch; fit = p_fit
	owned = func() -> bool: return price == 0 and why == "" or Profile.has_part(category, id)
	pay = func() -> bool: return Profile.buy_part(category, id, price)
	return self


func state() -> State:
	if fitted.call(): return State.FITTED
	if owned.call(): return State.OWNED
	if why != "": return State.LOCKED
	return State.BUY if Profile.credits() >= price else State.SHORT


## The build to show while this is highlighted.
func preview(active: Dictionary) -> Dictionary:
	if swap.is_valid(): return swap.call()
	var b := active.duplicate(true)
	patch.call(b)
	return b


## Buys if needed, then fits. Returns the state it acted on.
func use() -> State:
	var s := state()
	match s:
		State.OWNED: fit.call(patch)
		State.BUY:
			if pay.call(): fit.call(patch)
			else: s = State.SHORT
	return s


func tag() -> String:
	match state():
		State.FITTED: return String(verbs[0])
		State.OWNED: return owned_word
		State.LOCKED: return ""
	return UiKit.money(price)


func tag_color() -> Color:
	return {State.FITTED: UiKit.COLD, State.OWNED: UiKit.GOOD, State.BUY: UiKit.GOLD, State.SHORT: UiKit.BAD}.get(state(), UiKit.DIM)
