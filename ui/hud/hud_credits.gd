class_name HudCredits
extends HudWidget
## The wallet. Shows itself when money moves, or whenever you are parked and might want to spend it.

const HOLD := 4.0
var _shown := -1.0
var _total := 0
var _delta := 0
var _t := 0.0
var _a := 0.0


func _ready() -> void:
	Events.credits_changed.connect(func(total: int, delta: int) -> void:
		_total = total
		if delta != 0:
			_delta = _delta + delta if _t > 0.0 else delta
			_t = HOLD)


func place(safe: Rect2) -> void:
	size = Vector2(260, 64)
	position = Vector2(safe.end.x - 260.0 - (400.0 if hud.flying else 0.0), safe.position.y)


func tick(delta: float) -> void:
	if _shown < 0.0: _shown = Profile.credits()
	if _t <= 0.0: _total = Profile.credits()
	_t = maxf(_t - delta, 0.0)
	place(hud.safe)
	var idle := hud.landed or (hud.driving and hud.player().near != null and hud.player().speed() < 2.0)
	_a = move_toward(_a, 1.0 if _t > 0.0 or idle else 0.0, delta * 4.0)
	visible = _a > 0.0 and not hud.racing
	modulate.a = _a
	if absf(_shown - _total) > 0.5: # roll towards the new total, quickly at first
		_shown = move_toward(lerpf(_shown, _total, 1.0 - exp(-5.0 * delta)), _total, 40.0 * delta)
	changed([roundi(_shown), _delta if _t > 0.0 else 0, snappedf(minf(_t, 1.0), 0.1)])


func paint() -> void:
	HudInk.plate(self, Rect2(56, 0, 200, 34), UiKit.GOLD, 0.8, true, 9.0)
	var w := HudInk.text(self, Vector2(246, 24), UiKit.money(roundi(_shown)), 20, UiKit.TEXT, &"mono", 1, 0)
	HudInk.icon(self, &"coin", Vector2(230 - w, 17), 8.0, UiKit.GOLD, 0.0, true)
	if _t > 0.0 and _delta != 0:
		var c := UiKit.GOOD if _delta > 0 else UiKit.BAD
		HudInk.text(self, Vector2(244, 56), ("+" if _delta > 0 else "") + UiKit.money(_delta), 17, Color(c, minf(_t, 1.0)), &"mono", 1)
