extends Node
## The local player's save: money, garage, story progress. Never networked wholesale; builds are sent
## as spawn data. Dev runs use a throwaway file so tests can't touch a real save.

const VERSION := 1
var path := "user://profile.json"
var data: Dictionary = {}


func _ready() -> void:
	if Dev.active:
		path = "user://dev_profile_%s.json" % Dev.opt("profile", "default")
	load_or_new()


func new_data() -> Dictionary:
	return {
		version = VERSION, callsign = "Rookie", credits = 5000,
		ships = {&"kestrel": Db.default_ship_build(&"kestrel")}, active_ship = &"kestrel",
		cars = {&"stray": Db.default_car_build(&"stray")}, active_car = &"stray",
		parts = {"guns": [], "missiles": [], "shards": [&"meridian"], "reactors": [&"r1"], "shields": [&"s1"], "gadgets": [&"none"]},
		relics = [], story = 0, flags = {}, rep = {}, last_island = &"halcyon",
		stats = {heists = 0, races_won = 0, kills = 0, escapes = 0, busted = 0, distance = 0.0, drift_best = 0},
	}


func load_or_new() -> void:
	data = new_data()
	if FileAccess.file_exists(path):
		var parsed: Variant = str_to_var(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and int(parsed.get("version", 0)) == VERSION:
			data.merge(parsed, true)


func save() -> void:
	# var_to_str keeps Colors and StringNames intact, which JSON would not.
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write save: %s" % FileAccess.get_open_error())
		return
	f.store_string(var_to_str(data))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


func reset() -> void:
	data = new_data()
	save()
	Events.loadout_changed.emit()
	Events.credits_changed.emit(credits(), 0)


# --- money
func credits() -> int: return int(data.credits)


func earn(amount: int, reason: String = "") -> void:
	data.credits = credits() + amount
	Events.credits_changed.emit(credits(), amount)
	if reason != "":
		Events.notify.emit("%s  +%d cr" % [reason, amount], &"money")
	save()


func spend(amount: int) -> bool:
	if credits() < amount:
		Events.notify.emit("Not enough credits", &"bad")
		return false
	data.credits = credits() - amount
	Events.credits_changed.emit(credits(), -amount)
	save()
	return true


# --- garage
func ship_build() -> Dictionary: return data.ships[data.active_ship]
func car_build() -> Dictionary: return data.cars[data.active_car]
func owns_ship(id: StringName) -> bool: return data.ships.has(id)
func owns_car(id: StringName) -> bool: return data.cars.has(id)


func buy_ship(id: StringName) -> bool:
	if owns_ship(id) or not spend(int(Db.SHIPS[id].price)):
		return false
	data.ships[id] = Db.default_ship_build(id)
	_changed()
	return true


func buy_car(id: StringName) -> bool:
	if owns_car(id) or not spend(int(Db.CARS[id].price)):
		return false
	data.cars[id] = Db.default_car_build(id)
	_changed()
	return true


func set_active_ship(id: StringName) -> void:
	if owns_ship(id):
		data.active_ship = id
		_changed()


func set_active_car(id: StringName) -> void:
	if owns_car(id):
		data.active_car = id
		_changed()


## category: guns | missiles | shards | reactors | shields | gadgets
func has_part(category: String, id: StringName) -> bool:
	if category == "guns" and id == &"pulse": return true
	if category == "missiles" and id == &"dart": return true
	return id in data.parts.get(category, [])


func add_part(category: String, id: StringName) -> void:
	if not has_part(category, id):
		data.parts[category].append(id)
		_changed()


func buy_part(category: String, id: StringName, price: int) -> bool:
	if has_part(category, id) or not spend(price):
		return false
	add_part(category, id)
	return true


## Edits the active build in place, e.g. edit_car(func(b): b.paint = Color.RED)
func edit_car(fn: Callable) -> void:
	fn.call(car_build())
	_changed()


func edit_ship(fn: Callable) -> void:
	fn.call(ship_build())
	_changed()


func add_relic(id: StringName) -> void:
	if id in data.relics:
		return
	data.relics.append(id)
	add_part("missiles" if Db.MISSILES.has(id) else "guns", id)
	Events.relic_found.emit(id)


func bump(stat: String, by: float = 1.0) -> void:
	data.stats[stat] = data.stats.get(stat, 0) + by


func _changed() -> void:
	save()
	Events.loadout_changed.emit()
