extends Node
## Draws the lettering for number plates into one texture. A window flashes up; run it again after changing the alphabet
## or the captions in game/car/car_plate.gd:
##   tools/run.sh --scene=res://tests/bots/empty.tscn --bot="$PWD/tools/bake_plates.gd"

const OUT := "res://assets/textures/cars/plates.png"


func _ready() -> void:
	var cell := CarPlate.CELL
	var view := SubViewport.new()
	view.size = CarPlate.SHEET; view.transparent_bg = false; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var back := ColorRect.new(); back.color = Color.BLACK; back.size = view.size
	view.add_child(back)
	var letters := FontVariation.new()
	letters.base_font = ThemeDB.fallback_font; letters.variation_embolden = 0.9
	var small := FontVariation.new()
	small.base_font = ThemeDB.fallback_font; small.variation_embolden = 0.7; small.spacing_glyph = 5
	var alphabet := CarPlate.ALPHABET
	for i in alphabet.length():
		var wide := 1.25 if alphabet[i] in "1I.!'" else 1.0
		_write(view, letters, 118, alphabet[i], Rect2(Vector2(i % int(CarPlate.COLUMNS), i / int(CarPlate.COLUMNS)) * Vector2(cell), cell), wide)
	var rows: Array = CarPlate.ISSUES.keys()
	for i in rows.size():
		_write(view, small, 30, CarPlate.ISSUES[rows[i]].caption, Rect2(0, int(CarPlate.CAPTIONS_AT) + i * int(CarPlate.CAPTION), view.size.x, CarPlate.CAPTION), 1.0)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.convert(Image.FORMAT_L8)
	img.save_png(ProjectSettings.globalize_path(OUT))
	print("[plates] %s %s, %d signs, %d captions" % [OUT, img.get_size(), alphabet.length(), rows.size()])
	Dev.finish(true, "plates baked")


## Centred on its capital height, and squeezed to fit rather than cut off.
func _write(to: Node, font: Font, size: int, text: String, box: Rect2, wide: float) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font); l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", Color.WHITE)
	to.add_child(l)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var squeeze := minf(wide, (box.size.x - 10.0) / maxf(w.x, 1.0))
	var low := 0.78 if text.length() == 1 and text.unicode_at(0) > 127 else 1.0 # room for its accent
	l.scale = Vector2(squeeze, low)
	var caps := size * 0.714 # height of a capital in the built-in face
	l.position = Vector2(box.get_center().x - w.x * squeeze * 0.5, box.get_center().y + caps * 0.5 - font.get_ascent(size) * low)
