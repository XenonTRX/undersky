class_name MainMenu
extends Node
## Title screen: the backdrop and a stack of menu screens. Also where every broken connection ends up, with a reason.

static var notice := ""                 ## shown when the title next opens: why the last session ended
var stack: MenuStack


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if String(Settings.get_v(&"callsign")) != "" and String(Profile.data.callsign) == "Rookie":
		Profile.data.callsign = Settings.get_v(&"callsign")     # a new save keeps your name
	add_child(MenuBackdrop.new())
	var layer := CanvasLayer.new()
	add_child(layer)
	var shade := ColorRect.new()        # keeps type readable over a bright horizon
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.05, 0.015, 0.09, 0.86)); g.gradient.set_color(1, Color(0.05, 0.015, 0.09, 0.0))
	g.fill_to = Vector2(1, 0)
	var tr := TextureRect.new()
	tr.texture = g; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.anchor_right = 0.62
	stack = MenuStack.new()
	layer.add_child(stack)
	stack.push(HomeScreen.new())
	Events.world_loading.connect(func(_p: float, _t: String) -> void: LoadingScreen.ensure(get_tree()))
	Net.disconnected.connect(func(reason: String) -> void: notice = reason)
	if notice != "":
		stack.push(AskScreen.make("Signal lost", notice + ".", [["Back to the title", Callable()]]))
		notice = ""
