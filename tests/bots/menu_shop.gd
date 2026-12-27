extends Node
## Buys its way through the garage and the hangar with real button presses and checks the books: money leaves once, what
## was bought survives a reload, nothing is sold twice or on credit, and a preview is only ever a preview.
##   HEADLESS=1 tools/run.sh --scene=res://tests/bots/empty.tscn --bot=res://tests/bots/menu_shop.gd --profile=shop --max=60

var stack: MenuStack
var shop: ShopScreen
var bad: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	while get_tree().current_scene == null: await get_tree().process_frame
	Profile.reset()
	var layer := CanvasLayer.new()
	get_tree().current_scene.add_child(layer)
	stack = MenuStack.new()
	layer.add_child(stack)
	# A script error ends a coroutine quietly, so each part has to say that it got to its end.
	if not await _garage(): bad.append("the garage part broke off")
	if not await _hangar(): bad.append("the hangar part broke off")
	if not await _everything_opens(): bad.append("the walk through every section broke off")
	Profile.reset()
	Dev.finish(bad.is_empty(), "menu shop" if bad.is_empty() else "\n  ".join(bad))


func _check(ok: bool, what: String) -> void:
	if not ok: bad.append(what)


func _open(id: StringName) -> void:
	shop = MenuHost.make_screen(id, {}) as ShopScreen
	stack.push(shop, {island = &"halcyon"})
	await get_tree().process_frame


func _shut() -> void:
	stack.clear()
	await get_tree().create_timer(0.25).timeout


func _row(title: String) -> SlabButton:
	for c in shop.rows.get_children():
		if c is SlabButton and c.has_meta(&"item") and (c.get_meta(&"item") as ShopItem).title == title: return c
	bad.append("no row called %s in %s" % [title, shop.section])
	return SlabButton.new()


func _state(title: String) -> ShopItem.State: return (_row(title).get_meta(&"item") as ShopItem).state()


func _reload() -> void:
	Profile.save()
	Profile.load_or_new()


## Presses a row and checks what it cost.
func _press(title: String, cost: int, note: String) -> void:
	var was := Profile.credits()
	var b := _row(title)
	b.grab_focus()
	b.press()
	_check(was - Profile.credits() == cost, "%s: %s cost %d, expected %d" % [note, title, was - Profile.credits(), cost])


func _garage() -> bool:
	Profile.data.credits = 20000
	await _open(&"garage_car")
	# looking is free
	shop.open(&"front")
	var dear := String(PriceList.KIT[&"front"][2][0])
	_row(dear).grab_focus()
	_check(int(shop.shown_build.kit[&"front"]) == 2, "preview is not on the car")
	_check(int(Profile.car_build().kit[&"front"]) == 0 and Profile.credits() == 20000, "a preview changed the save")
	stack.back()
	_check(int(shop.shown_build.kit[&"front"]) == 0, "the preview stayed on after leaving the list")
	# buying costs once, refitting nothing
	_press(dear, 900, "first purchase")
	_check(int(Profile.car_build().kit[&"front"]) == 2, "bought but not fitted")
	_press(dear, 0, "second press")
	_press("Factory bumper", 0, "back to factory")
	_check(int(Profile.car_build().kit[&"front"]) == 0, "factory part not fitted")
	_check(_state(dear) == ShopItem.State.OWNED, "bought part not owned")
	_press(dear, 0, "refit")
	_reload()
	_check(int(Profile.car_build().kit[&"front"]) == 2 and PriceList.owns(&"car:stray:front:2"), "purchase lost on reload")
	# no credit
	Profile.data.credits = 100
	shop.open(&"paint")
	_check(_state("Chrome") == ShopItem.State.SHORT, "chrome should be out of reach")
	_press("Chrome", 0, "unaffordable")
	_check(Profile.car_build().finish != &"chrome" and not PriceList.owns(&"finish:chrome"), "got chrome without paying")
	# colours: escape keeps the old one, spraying charges once
	Profile.data.credits = 1000
	var before: Color = Profile.car_build().paint
	_press("Main colour", 0, "opening the mixer")
	shop.mixer.set_color(Color("ff8a1f"))
	shop._mix_dirty = true
	await get_tree().create_timer(0.15).timeout
	_check((shop.shown_build.paint as Color).is_equal_approx(shop.mixer.color()), "mixed colour is not on the car")
	stack.back()
	_check(Profile.car_build().paint == before and (shop.shown_build.paint as Color) == before and Profile.credits() == 1000, "escape from the mixer did not keep the old colour")
	_press("Main colour", 0, "opening the mixer")
	shop.mixer.set_color(Color("ff8a1f"))
	shop.act()
	_check(Profile.credits() == 850 and (Profile.car_build().paint as Color).is_equal_approx(Color("ff8a1f")), "respray: %d left, colour %s" % [Profile.credits(), Profile.car_build().paint])
	# stages go up one at a time and stop at the top
	Profile.data.credits = 100000
	shop.open(&"tune")
	var levels: Array = Db.CAR_UPGRADES[&"engine"].price
	for n in levels.size():
		_press(String(Db.CAR_UPGRADES[&"engine"].name), int(levels[n]), "engine stage %d" % (n + 1))
	_press(String(Db.CAR_UPGRADES[&"engine"].name), 0, "engine past the last stage")
	_check(int(Profile.car_build().upgrades[&"engine"]) == levels.size(), "engine stage is %s" % Profile.car_build().upgrades)
	# another car
	shop.open(&"cars")
	var next: StringName = Db.player_cars().filter(func(c: StringName) -> bool: return not Profile.owns_car(c))[0]
	_row(Db.CARS[next].name).grab_focus()
	_check(shop.shown_build.id == next and Profile.data.active_car == &"stray", "looking at a car switched to it")
	_press(Db.CARS[next].name, int(Db.CARS[next].price), "buying a car")
	_press(Db.CARS[next].name, 0, "buying it again")
	_check(Profile.data.active_car == next, "new car is not the active one")
	_press(Db.CARS[&"stray"].name, 0, "back to the old car")
	_reload()
	_check(Profile.owns_car(next) and Profile.data.active_car == &"stray" and int(Profile.car_build().kit[&"front"]) == 2, "cars wrong after reload")
	await _shut()
	_check(not get_tree().root.disable_3d, "the world is not drawn after the garage closed")
	return true


func _hangar() -> bool:
	Profile.data.credits = 50000
	await _open(&"hangar")
	shop.open(&"guns")
	_row("Gun 1, left").grab_focus(); _row("Gun 1, left").press()
	_check(shop.drill != null, "a mount does not open its list")
	var price := int(Db.GUNS[&"autocannon"].price)
	_press(Db.GUNS[&"autocannon"].name, price, "gun")
	_check(Profile.ship_build().guns == [&"autocannon", &"pulse"], "guns are %s" % [Profile.ship_build().guns])
	stack.back()
	_check(shop.drill == null and shop.in_rows(), "escape did not step out of the mount")
	_row("Every gun").press()
	_press(Db.GUNS[&"autocannon"].name, 0, "same gun on every mount")
	_check(Profile.ship_build().guns == [&"autocannon", &"autocannon"], "guns are %s" % [Profile.ship_build().guns])
	# relics are found, not bought
	var relic: StringName = Db.GUNS.keys().filter(func(g: StringName) -> bool: return Db.GUNS[g].get("relic", false))[0]
	_check(_state(Db.GUNS[relic].name) == ShopItem.State.LOCKED, "relic is not locked")
	_press(Db.GUNS[relic].name, 0, "relic")
	_check(relic not in Profile.ship_build().guns and not Profile.has_part("guns", relic), "relic given away")
	Profile.add_part("guns", relic)
	stack.back()
	_row("Gun 2, right").press()
	_press(Db.GUNS[relic].name, 0, "found relic")
	_check(Profile.ship_build().guns == [&"autocannon", relic], "guns are %s" % [Profile.ship_build().guns])
	for s: Array in [[&"shard", "shard", Db.SHARDS], [&"reactor", "reactor", Db.REACTORS], [&"shield", "shield", Db.SHIELDS]]:
		shop.open(s[0])
		var id: StringName = s[2].keys()[1]
		_press(s[2][id].name, int(s[2][id].price), "core part")
		_press(s[2][id].name, 0, "core part again")
		_check(Profile.ship_build()[s[1]] == id, "%s not fitted" % id)
	# another ship, dearer than what is left
	shop.open(&"ships")
	Profile.data.credits = int(Db.SHIPS[&"marlin"].price) - 1
	_press(Db.SHIPS[&"marlin"].name, 0, "ship one credit short")
	_check(not Profile.owns_ship(&"marlin"), "ship on credit")
	Profile.earn(1)
	_press(Db.SHIPS[&"marlin"].name, int(Db.SHIPS[&"marlin"].price), "ship")
	_check(Profile.credits() == 0 and Profile.data.active_ship == &"marlin", "ship not bought")
	_reload()
	_check(Profile.data.active_ship == &"marlin" and Profile.data.ships[&"kestrel"].reactor == Db.REACTORS.keys()[1], "ships wrong after reload")
	# the garage on top of the hangar: one stage fewer must not switch the world back on early
	shop.open(&"cars")
	_row("Into the garage").press()
	await get_tree().create_timer(0.3).timeout
	_check(stack.top() is GarageScreen, "no way from the hangar to the garage")
	stack.pop()
	await get_tree().create_timer(0.3).timeout
	_check(stack.top() is HangarScreen and get_tree().root.disable_3d, "back from the garage: stage lost")
	await _shut()
	_check(not get_tree().root.disable_3d, "the world is not drawn after the hangar closed")
	return true


## Every section and every row of every car and ship.
func _everything_opens() -> bool:
	for id: StringName in Db.player_cars(): Profile.data.cars[id] = Db.default_car_build(id)
	for id: StringName in Db.player_ships(): Profile.data.ships[id] = Db.default_ship_build(id)
	for pair: Array in [[&"garage_car", Db.player_cars(), "active_car"], [&"hangar", Db.player_ships(), "active_ship"]]:
		for id: StringName in pair[1]:
			Profile.data[pair[2]] = id
			await _open(pair[0])
			for s in shop._ids:
				shop.open(s)
				var all := shop.rows.get_children().filter(func(c: Node) -> bool: return c is SlabButton)
				_check(not all.is_empty(), "%s: nothing in %s" % [id, s])
				for b: SlabButton in all: b.grab_focus()
			await _shut()
	return true
