class_name Wordmark
extends Control
## UNDERSKY, cut along the cloud line: the top half floats, the bottom half has slipped.

const SIZE := 118


func _init() -> void:
	custom_minimum_size = Vector2(760, 130)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	for below: bool in [true, false]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/menus/shaders/wordmark.gdshader")
		m.set_shader_parameter(&"below", below)
		c.material = m
		if below: c.position = Vector2(-9, 4)
		c.draw.connect(func() -> void: MenuKit.text(c, Vector2(0, 104), "UNDERSKY", SIZE, Color.WHITE, &"title"))
		add_child(c)
