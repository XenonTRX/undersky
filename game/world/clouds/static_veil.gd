class_name StaticVeil
extends CanvasLayer
## Screen interference while the local pilot is inside Blackglass, swelling into each static surge.

const TELL := 1.25
static var _surge_at := -100.0

var _rect: ColorRect
var _mat: ShaderMaterial
var _amount := 0.0


static func surge(_seed: int) -> void:
	_surge_at = Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	layer = -1
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/sky/static_veil.gdshader")
	_mat.set_shader_parameter(&"tint", Db.CLOUDS[&"blackglass"].color)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)
	visible = false


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var d := DangerClouds.density_in(&"blackglass", cam.global_position) if cam else 0.0
	_amount = lerpf(_amount, d, 1.0 - exp(-4.0 * delta))
	visible = _amount > 0.02
	if not visible:
		return
	var t := Time.get_ticks_msec() / 1000.0 - _surge_at
	var s := 0.0
	if t < TELL:
		s = pow(t / TELL, 3.0) * 0.45 * (0.5 + 0.5 * signf(sin(t * 55.0)))
	elif t < TELL + 0.9:
		s = pow(1.0 - (t - TELL) / 0.9, 2.0)
	_mat.set_shader_parameter(&"amount", _amount)
	_mat.set_shader_parameter(&"surge", s * _amount)
