class_name ShipPaint
## Dresses a ship model in its build: paint, finish, glow and kit parts. Also for hangar previews:
## ShipPaint.dress(model, build).

const FINISH := { # metallic, roughness, clearcoat
	&"gloss": [0.1, 0.32, 1.0], &"metallic": [0.72, 0.36, 0.6], &"matte": [0.0, 0.85, 0.0],
	&"pearl": [0.35, 0.28, 1.0], &"chrome": [1.0, 0.06, 0.0],
}
static var _cache: Dictionary = {}


static func dress(model: Node3D, build: Dictionary) -> void:
	if build.get("factory", false): # NPCs keep the colours baked into their model
		return
	var finish: StringName = build.get("finish", &"gloss")
	ModelLib.set_material(model, "Paint", paint(build.get("paint", Color.WHITE), finish))
	ModelLib.set_material(model, "Paint2", paint(build.get("paint2", Color.GRAY), finish))
	ModelLib.set_material(model, "Glow", glow(build.get("glow", Color.CYAN)))
	var kit: Dictionary = build.get("kit", {})
	for slot: StringName in Db.SHIP_KIT_SLOTS:
		ModelLib.set_variant(model, slot, clampi(int(kit.get(slot, 0)), 0, int(Db.SHIP_KIT_SLOTS[slot]) - 1))


static func paint(color: Color, finish: StringName) -> StandardMaterial3D:
	var key := [color, finish]
	if _cache.has(key):
		return _cache[key]
	var f: Array = FINISH.get(finish, FINISH[&"gloss"])
	var m := StandardMaterial3D.new()
	m.resource_name = "Paint"
	m.albedo_color = color
	m.metallic = f[0]; m.roughness = f[1]
	m.clearcoat_enabled = f[2] > 0.0; m.clearcoat = f[2]; m.clearcoat_roughness = 0.12
	if finish == &"pearl":
		m.rim_enabled = true; m.rim = 0.9; m.rim_tint = 0.15
	_cache[key] = m
	return m


static func glow(color: Color, energy: float = 3.0) -> StandardMaterial3D:
	var key := [color, energy]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "Glow"
	m.albedo_color = color.darkened(0.6)
	m.emission_enabled = true; m.emission = color; m.emission_energy_multiplier = energy
	_cache[key] = m
	return m
