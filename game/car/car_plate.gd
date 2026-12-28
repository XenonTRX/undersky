class_name CarPlate
## What is written on a car's number plates. A build says it with two keys: `issue`, who gave the plate out (its colours and
## the small line on top), and `plate`, the text. Builds without them get a plate made up from their looks, always the same.
##
## Every plate shares one material and one texture of letters; the text travels as per-instance shader values. The texture
## is baked from ALPHABET and the captions by tools/bake_plates.gd.

const MAX := 8
const ALPHABET := " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-.!?'&+#/ÄÅÆÇČĆĐÉÈÑÖØŠÜŽ"
const SHEET := Vector2i(1024, 1216)
const CELL := Vector2i(102, 128)
const COLUMNS := 10
const CAPTIONS_AT := 896
const CAPTION := 32

## Who issues plates: caption, plate colour, letter colour, colour of the line on top. `wonky` plates were painted by hand.
const ISSUES := {
	&"halcyon": {caption = "HALCYON REACH", ground = "f2eef8", ink = "1a1030", band = "ff3d9a"},
	&"cinder": {caption = "CINDER ROW", ground = "ffc23d", ink = "1c1108", band = "c4400e"},
	&"vantage": {caption = "VANTAGE", ground = "0e1a2c", ink = "dff4ff", band = "3fb4d8"},
	&"mirrorlake": {caption = "MIRRORLAKE", ground = "eafff2", ink = "0d4030", band = "2f9e6c"},
	&"palisade": {caption = "THE PALISADE", ground = "c9cfdf", ink = "141a3c", band = "3a54d8"},
	&"tumbledown": {caption = "TUMBLEDOWN", ground = "8a7f6c", ink = "15100c", band = "5d7d1c", wonky = 1.0},
	&"law": {caption = "CONSTABULARY", ground = "f4f7ff", ink = "1230b8", band = "1230b8"},
	&"bond": {caption = "BONDED CARRIER", ground = "1b1d22", ink = "ffc14d", band = "8a6414"},
	&"freelance": {caption = "FREELANCE", ground = "150e28", ink = "ffffff", band = "ff3d9a"},
	&"undertow": {caption = "NOT YOURS", ground = "14170f", ink = "b6ff3d", band = "3c5a10", wonky = 0.6},
}

## People who paid for the privilege.
const VANITY := {
	&"halcyon": ["DOCK 9", "LATE", "SEA U", "PORTLY", "NO BRAKE", "HUNGRY", "2 LOUD", "MY EX'S"],
	&"cinder": ["HOT", "ASH", "SLAG 1", "OVERTIME", "SMELTER", "TOASTY"],
	&"vantage": ["RICH", "MINE", "ASSETS", "U WISH", "PENTHSE", "TAX XMPT", "LAWYER"],
	&"mirrorlake": ["SKI", "PINES", "UPHILL", "GONE FSH", "DOWNHILL", "QUIET"],
	&"palisade": ["ON DUTY", "INSPECT", "SIR", "YES SIR", "PAPERS?"],
	&"tumbledown": ["OWED", "4 SALE", "HONK", "SORRY", "FOUND IT", "NO LAW", "MINE NOW", "OW", "RUST", "ASK MUM", "BRB", "1 DOOR"],
}

static var _shared: ShaderMaterial


## A plate as traffic on that island would wear it. Now and then somebody's idea of a joke; on Tumbledown, always.
static func issue(island: StringName, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null: rng = RandomNumberGenerator.new(); rng.randomize()
	if not VANITY.has(island): island = &"halcyon"
	var jokes: Array = VANITY[island]
	if island == &"tumbledown" or rng.randf() < 0.12: return {issue = island, plate = jokes[rng.randi() % jokes.size()]}
	var a := func() -> String: return "ABCDEFGHJKLMNPRSTUVWXYZ"[rng.randi() % 23]
	var text := ""
	match island:
		&"cinder": text = "CR %04d" % rng.randi_range(1, 9999)
		&"vantage": text = "V %d" % rng.randi_range(2, 999)      # the shorter, the older the money
		&"mirrorlake": text = "ML %02d%s" % [rng.randi_range(1, 99), a.call()]
		&"palisade": text = "P-%05d" % rng.randi_range(1, 99999)
		_: text = "HR %03d%s" % [rng.randi_range(1, 999), a.call()]
	return {issue = island, plate = text}


## What the player drives with.
static func mine() -> Dictionary: return {issue = &"freelance", plate = clean(String(Profile.data.get("callsign", "")), "ROOKIE")}


## Only what the letters can show, in capitals. Gaps go first when it is too long.
static func clean(raw: String, fallback := "") -> String:
	var out := ""
	for ch in raw.to_upper():
		if ALPHABET.contains(ch) or ch == "_": out += " " if ch == "_" else ch
	out = out.strip_edges()
	while out.contains("  "): out = out.replace("  ", " ")
	if out.length() > MAX: out = out.replace(" ", "")
	out = out.left(MAX).strip_edges()
	return fallback if out == "" else out


## The two keys for a build, made up if it has none.
static func of(build: Dictionary) -> Dictionary:
	var by := StringName(build.get("issue", &""))
	var text := clean(String(build.get("plate", "")))
	if text != "": return {issue = by if ISSUES.has(by) else &"halcyon", plate = text}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([String(build.get("id", "")), (build.get("paint", Color.WHITE) as Color).to_html(), int(build.get("rim", 0))])
	return issue([&"halcyon", &"cinder", &"vantage", &"mirrorlake"][rng.randi() % 4], rng)


static func write(mi: MeshInstance3D, surface: int, build: Dictionary) -> void:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = preload("res://game/car/car_plate.gdshader")
		_shared.set_shader_parameter(&"letters", load("res://assets/textures/cars/plates.png"))
	mi.set_surface_override_material(surface, _shared)
	var p := of(build)
	var look: Dictionary = ISSUES[p.issue]
	var codes := codes_of(p.plate)
	mi.set_instance_shader_parameter(&"plate_text", codes)
	mi.set_instance_shader_parameter(&"plate_shape", Vector3(String(p.plate).length(), ISSUES.keys().find(p.issue), float(look.get("wonky", 0.0))))
	mi.set_instance_shader_parameter(&"plate_ground", Color(look.ground))
	mi.set_instance_shader_parameter(&"plate_ink", Color(look.ink))
	mi.set_instance_shader_parameter(&"plate_band", Color(look.band))


## Four letters to a number, seven bits each, first letter lowest.
static func codes_of(text: String) -> Vector2i:
	var v := Vector2i.ZERO
	for i in mini(text.length(), MAX):
		v[i / 4] |= maxi(ALPHABET.find(text[i]), 0) << (i % 4 * 7)
	return v
