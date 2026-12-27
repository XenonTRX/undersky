class_name HudVignette
extends HudWidget
## Red at the edges: a short push when hit, a slow breath while the hull is nearly gone. Never a flicker, never the centre.

const LOW := 0.3
var _edge := TextureRect.new()
var _hit := 0.0
var _low := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new()
	g.offsets = [0.0, 0.6, 0.84, 1.0]
	g.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 1.0)]
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.06, 0.5)
	tex.width = 256; tex.height = 144
	_edge.texture = tex
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge)


func hurt(strength: float) -> void: _hit = maxf(_hit, lerpf(0.25, 0.7, strength))


func tick(delta: float) -> void:
	_t += delta
	_hit = move_toward(_hit, 0.0, delta * 1.5)
	var hp := 1.0
	var v := hud.vehicle()
	if v is Ship: hp = v.hull_ratio()
	elif v is Car: hp = v.armor_ratio()
	var alive := hud.player().mode != PlayerController.Mode.DEAD
	_low = move_toward(_low, 1.0 - hp / LOW if hp < LOW and alive else 0.0, delta * 1.5)
	var a := _hit + (0.34 + 0.4 * _low) * (0.8 + 0.2 * sin(_t * 3.2)) * float(_low > 0.0)
	_edge.visible = a > 0.01
	_edge.modulate = Color(UiKit.BAD.darkened(0.12), minf(a, 0.85))
