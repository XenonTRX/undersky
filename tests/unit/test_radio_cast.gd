extends Node
## The radio cast: every portrait the panel can ask for is there and framed alike, and a line plays start to finish.

const PANEL := "res://ui/radio/radio_panel.tscn"


func test_every_portrait_frame() -> Array:
	var bad := []
	var db: Node = get_node("/root/Db")
	for id: StringName in db.CHARACTERS:
		var idle: Image = null
		for f: String in RadioPanel.FRAMES:
			var img := Image.load_from_file(ProjectSettings.globalize_path(RadioPanel.PORTRAITS % [id, f]))
			if img == null:
				bad.append("%s_%s missing" % [id, f]); continue
			if img.get_size() != Vector2i(512, 512) or img.detect_alpha() == Image.ALPHA_NONE:
				bad.append("%s_%s is %s, alpha %d" % [id, f, img.get_size(), img.detect_alpha()]); continue
			if img.get_pixel(3, 3).a > 0.02 or img.get_pixel(508, 3).a > 0.02 or img.get_pixel(256, 300).a < 0.98 or img.get_pixel(230, 508).a < 0.98:
				bad.append("%s_%s is not a bust on a clear background" % [id, f])
			if idle == null:
				idle = img
			else:       # the shoulders must not move between frames, or flipping them looks like a jump cut
				var moved := 0
				for x in range(0, 512, 8):
					if absf(img.get_pixel(x, 500).a - idle.get_pixel(x, 500).a) > 0.2: moved += 1
				if moved > 1: bad.append("%s_%s shoulders shift" % [id, f])
	return bad


func test_reveal_fits_the_line() -> Array:
	var bad := []
	for text: String in ["", "Go.", "Two on your tail! No, three! Is that one waving?", "word ".repeat(40)]:
		var d := clampf(1.1 + text.length() * 0.055, 1.8, 8.0)     # as Radio does
		var t := RadioPanel.reveal_times(text, d)
		if t.size() != text.length(): bad.append("one time per character")
		for i in range(1, t.size()):
			if t[i] < t[i - 1]: bad.append("time runs backwards")
		if t.size() > 0 and t[t.size() - 1] > d - 0.5: bad.append("'%s' is still typing at the end" % text.left(12))
	return bad


func test_line_plays_and_closes() -> Array:
	var bad := []
	var p: RadioPanel = (load(PANEL) as PackedScene).instantiate()
	add_child(p)
	if p.visible: bad.append("open before anyone spoke")
	p._on_started({who = &"juno", text = "Smile, you're on camera.", mood = &"happy", prio = 1, duration = 2.4})
	var talked := false; var shut := false
	for i in 24:
		p._process(0.05)
		if p._mouth > 0.0: talked = true
		elif talked: shut = true
	if not (p.visible and p.is_open()): bad.append("did not open")
	if not (talked and shut): bad.append("the mouth does not flap")
	if p._words.visible_characters < 10: bad.append("text is not typed out")
	p._on_finished()
	for i in 20: p._process(0.05)
	if p.visible: bad.append("did not close")
	p._on_started({who = &"nobody", text = "?", mood = &"odd", prio = 3})     # an unknown caller must not break the HUD
	p._process(0.1)
	p.free()
	return bad


func test_frames_by_mood() -> String:
	for m: String in ["neutral", "happy", "angry", "worried", "nonsense"]:
		for talking: bool in [true, false]:
			for blinking: bool in [true, false]:
				if RadioPanel.frame_for(m, talking, blinking) not in RadioPanel.FRAMES: return "no frame for " + m
	return ""
