extends Control
## Test card for the comm window: the whole cast, every mood, and what a danger cloud does to the picture.
##   tools/run.sh --scene=res://ui/radio/radio_demo.tscn --shots=1,2.5 --out=/tmp/radio --quit=4
##   --from=N start at line N     --density=0.8 fake a cloud     --grid lay the whole cast out at HUD size

const LINES := [
	["juno", "Lovely work. Terrible parking. Come home before somebody notices the hole.", "happy"],
	["bram", "You scratched the sill. I can hear it from here.", "angry"],
	["sable", "Their cameras now believe you are a pigeon. You have ninety seconds.", "neutral"],
	["pip", "Two on your tail! No, three! Is that one waving?", "worried"],
	["isolde", "Oh, it's humming! Don't touch it. All right, touch it a little.", "happy"],
	["vesper", "Nice line through the hairpin. Shame about the other eleven.", "neutral"],
	["thorne", "Pull over. We are both too tired for this.", "neutral"],
	["rook", "Nothing personal, friend. They simply paid in larger notes.", "happy"],
	["dispatch", "All units, suspect vehicle northbound on Quay. Boxing in at the lift.", "neutral"],
	["thorne", "You took the Keystone. Do you have any idea what it is holding up?", "angry"],
	["pip", "I can't see you! Say something! Say anything!", "worried"],
]
var _i := 0


func _ready() -> void:
	_i = int(Dev.opt("from", "0"))
	if Dev.has("grid"):
		_grid()
		return
	if Dev.has("density"):
		($RadioPanel as RadioPanel).density_override = float(Dev.opt("density"))
	Events.radio_finished.connect(_next)
	_next()


func _next() -> void:
	var l: Array = LINES[_i % LINES.size()]
	_i += 1
	Radio.say(StringName(l[0]), l[1], StringName(l[2]), 3 if l[2] == "angry" else 1)


func _grid() -> void:
	$RadioPanel.queue_free()
	for i in 9:
		var l: Array = LINES[i]
		var p: RadioPanel = (load("res://ui/radio/radio_panel.tscn") as PackedScene).instantiate()
		p.position = Vector2(-60 + (i % 3) * 560, 60 + (i / 3) * 280)
		p.scale = Vector2(0.86, 0.86)
		p.position.x += 80
		add_child(p)
		if i == 5: p.density_override = 0.45
		p._on_started({who = StringName(l[0]), text = l[1], mood = l[2], prio = 1, duration = 5.0})


func _draw() -> void:
	# a stand-in for the Long Dusk with some neon in it, so the panel is judged against the real thing's contrast
	var s := size
	for i in 60:
		var v := i / 60.0
		var c := Color("1a1038").lerp(Color("c2387a"), smoothstep(0.25, 0.75, v)).lerp(Color("ffb060"), smoothstep(0.68, 0.80, v)).lerp(Color("2a1c4c"), smoothstep(0.80, 0.86, v))
		draw_rect(Rect2(0, s.y * v, s.x, s.y / 60.0 + 1), c)
	var r := RandomNumberGenerator.new(); r.seed = 4
	for i in 26:
		var x := r.randf_range(0, s.x); var w := r.randf_range(40, 130); var h := r.randf_range(60, 330)
		draw_rect(Rect2(x, s.y * 0.86 - h, w, h + 200), Color(0.05, 0.035, 0.10))
		for k in 10:
			draw_rect(Rect2(x + 8 + r.randf() * (w - 20), s.y * 0.86 - h + r.randf() * h, 8, 4), [Color("ff3d9a"), Color("29e0ff"), Color("ffd08a")][k % 3])
