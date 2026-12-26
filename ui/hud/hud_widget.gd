class_name HudWidget
extends Control
## One instrument. The Hud calls tick() every frame it is on show; it repaints only when its signature changes.

var hud: Hud
var paint_usec := 0               ## its share of Hud.paint_usec, for tests/bots/hud_perf.gd
var _sig := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	use_parent_material = true         # so danger clouds can scramble everything at once


## Take a position for this safe area (canvas units). Called on start and on every resize.
func place(_safe: Rect2) -> void: pass
## Read the world, then call changed() with whatever the picture depends on.
func tick(_delta: float) -> void: pass
func paint() -> void: pass


func changed(sig: Array) -> void:
	var h := hash(sig)
	if h != _sig:
		_sig = h
		queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_usec()
	paint()
	t = Time.get_ticks_usec() - t
	paint_usec += t
	Hud.paint_usec += t
	Hud.paints += 1
