class_name CreditsPlate
extends Control
## What you have to spend, top right. Counts to the new total and shows what just left.

var _shown := 0.0
var _delta := 0
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shown = Profile.credits()
	Events.credits_changed.connect(func(_t: int, d: int) -> void:
		_delta = d; _flash = 1.0
		set_process(true))
	set_process(false)


func _process(delta: float) -> void:
	_shown = move_toward(lerpf(_shown, Profile.credits(), 1.0 - exp(-14.0 * delta)), Profile.credits(), 1.0)
	_flash = move_toward(_flash, 0.0, delta * 0.8)
	queue_redraw()
	if _flash <= 0.0 and is_equal_approx(_shown, Profile.credits()):
		set_process(false)


func _draw() -> void:
	var s := UiKit.money(roundi(_shown))
	var w := MenuKit.text_width(s, 30, &"mono")
	MenuKit.slab(self, Rect2(size.x - w - 52, 0, w + 52, size.y), MenuKit.SLAB_DEEP)
	MenuKit.glow_line(self, Vector2(size.x, 0), Vector2(size.x - size.y * MenuKit.LEAN, size.y), UiKit.GOLD, 2.0)
	MenuKit.text(self, Vector2(size.x - w - 28, MenuKit.mid(size.y, 30)), s, 30, UiKit.GOLD.lerp(Color.WHITE, _flash * 0.6), &"mono")
	if _flash > 0.0 and _delta != 0:
		var d := ("+" if _delta > 0 else "") + UiKit.money(_delta)
		var a := smoothstep(0.0, 0.35, _flash)
		MenuKit.text(self, Vector2(size.x - w - 70 - MenuKit.text_width(d, 22, &"mono"), MenuKit.mid(size.y, 22) + (1.0 - _flash) * 14.0), d, 22, Color(UiKit.GOOD if _delta > 0 else UiKit.HOT, a), &"mono")
