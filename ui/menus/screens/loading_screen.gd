class_name LoadingScreen
extends CanvasLayer
## Covers the change from title to world. The progress bar is the archipelago itself: islands climb out of the cloud to
## their real altitudes as the world builds them. Lives on the root, because both scenes around it come and go.

const TIPS := [
	"Falling off the island costs 250 credits. The view on the way down is free.",
	"Lift rock wants to be at one height. Argue with it for too long and it wins.",
	"The Constabulary cannot fly into a danger cloud. Officially, neither can you.",
	"A near miss refills nitrous. A near hit refills the panel beater's order book.",
	"Kill the engines and the ship keeps going. So does whoever was behind you.",
	"Bram says the car can take it. Bram has not seen the car today.",
	"Vantage has the best roads in the sky and the least patience for people using them.",
	"Tumbledown has no police, some guard rails and no refunds.",
	"Cruise is 300 metres a second. The brakes are other people's disruptors.",
	"If the police have you boxed in, the box has a lid. Try the ramp.",
	"Drift with the handbrake, hold it with the throttle, explain it to Bram.",
	"The Weeping Choir hums in the key of regret. Bring a relic scholar.",
	"Every crew member gets the full payout. Nobody asks how that works.",
	"A higher shard means patrols have to climb to you. They complain on the radio.",
	"Rook Calloway always keeps his word, until the payment clears.",
]
const SPREAD := {&"mirrorlake": 0.10, &"cinder": 0.24, &"tumbledown": 0.40, &"halcyon": 0.55, &"vantage": 0.73, &"palisade": 0.89}

var _p := 0.0
var _rise: Dictionary = {}
var _line := "Finding the archipelago"
var _tip := ""
var _art: Control
var _sky: ColorRect
var _t := 0.0
var _done := false


static func ensure(tree: SceneTree) -> LoadingScreen:
	var had := tree.root.get_node_or_null(^"LoadingScreen") as LoadingScreen
	if had:
		return had
	var s := LoadingScreen.new()
	s.name = "LoadingScreen"
	tree.root.add_child.call_deferred(s)
	return s


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.world_loading.connect(_on_progress)
	Events.world_ready.connect(_finish)
	Net.disconnected.connect(func(reason: String) -> void:
		MainMenu.notice = reason
		queue_free())
	_tip = TIPS[randi() % TIPS.size()]


func _ready() -> void:
	_sky = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/menus/shaders/dusk_card.gdshader")
	_sky.material = m
	add_child(_sky)
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art = Control.new()
	add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.draw.connect(_draw_art)


func _on_progress(p: float, text: String) -> void:
	_p = p
	_line = text
	var ids: Array = Db.ISLANDS.keys()
	for i in ids.size():
		if p * ids.size() >= i and not _rise.has(ids[i]): _rise[ids[i]] = _t


func _finish() -> void:
	if _done: return
	_done = true
	var t := create_tween()
	t.tween_property(_sky, ^"modulate:a", 0.0, 0.24)
	t.parallel().tween_property(_art, ^"modulate:a", 0.0, 0.24)
	t.tween_callback(queue_free)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)             # the build hogs the frame; never let the islands jump
	(_sky.material as ShaderMaterial).set_shader_parameter(&"time", _t)
	(_sky.material as ShaderMaterial).set_shader_parameter(&"aspect", _art.size.x / maxf(_art.size.y, 1.0))
	_art.queue_redraw()


func _draw_art() -> void:
	var s := _art.size
	var sea := s.y * 0.70
	for id: StringName in SPREAD:
		var d: Dictionary = Db.ISLANDS[id]
		if not _rise.has(id): continue
		var k := 1.0 - pow(1.0 - clampf((_t - float(_rise[id])) / 0.9, 0.0, 1.0), 3.0)
		var r: float = float(d.radius) * 0.078
		var home := s.y * 0.40 - float(d.pos.y) * 0.26
		var at := Vector2(s.x * float(SPREAD[id]), lerpf(sea + 90.0, home, k) + sin(_t * 0.7 + r) * 3.0)
		_island(at, r, d, k)
	# the title line and tip sit on a dark band of cloud
	MenuKit.text(_art, Vector2(82, s.y - 148), _line.to_upper(), 40, UiKit.TEXT, &"title")
	MenuKit.text(_art, Vector2(76, s.y - 104), _tip, 22, UiKit.TEXT.lerp(UiKit.DIM, 0.25))
	var w := s.x - 150.0
	MenuKit.slab(_art, Rect2(70, s.y - 66, w, 12), Color(0, 0, 0, 0.45))
	MenuKit.slab(_art, Rect2(70, s.y - 66, maxf(w * _p, 18.0), 12), UiKit.HOT)


func _island(at: Vector2, r: float, d: Dictionary, k: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d.seed)
	var rock := PackedVector2Array([at + Vector2(-r, 0), at + Vector2(r, 0)])
	var n := 7
	for i in range(1, n):
		var u := 1.0 - 2.0 * i / n
		rock.append(at + Vector2(u * r * 0.94, r * (0.25 + 1.05 * (1.0 - u * u)) * rng.randf_range(0.7, 1.1)))
	var ink := Color(0.075, 0.03, 0.13)
	_art.draw_colored_polygon(rock, ink)
	MenuKit.edge(_art, rock, ink, 1.5)
	for i in 13:                         # a skyline
		var x := lerpf(-0.86, 0.80, i / 12.0) * r
		var h := rng.randf_range(0.08, 0.5) * r * (1.0 - absf(x) / r * 0.7)
		_art.draw_rect(Rect2(at + Vector2(x - r * 0.05, -h), Vector2(r * 0.11, h + 1.0)), ink)
		if h > r * 0.2:
			_art.draw_rect(Rect2(at + Vector2(x - r * 0.02, -h * 0.8), Vector2(2, h * 0.5)), Color(d.accent if i % 2 else d.key, 0.9))
	MenuKit.glow_line(_art, at + Vector2(-r, 0), at + Vector2(r, 0), Color(d.key, k), 2.0)
	MenuKit.text(_art, at + Vector2(-140, -r * 0.62 - 22), String(d.name).to_upper(), 18, Color(UiKit.TEXT, k), &"title", 280, HORIZONTAL_ALIGNMENT_CENTER)
	MenuKit.text(_art, at + Vector2(-140, -r * 0.62 - 3), "%+d m" % int(d.pos.y), 16, Color((d.key as Color).lerp(Color.WHITE, 0.3), k), &"mono", 280, HORIZONTAL_ALIGNMENT_CENTER)
