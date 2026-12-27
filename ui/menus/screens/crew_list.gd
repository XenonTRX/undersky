class_name CrewList
extends Control
## Who is here, one slab per seat.

const ROW := 58.0
var empty_text := "Open seat"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = ROW * Tuning.MAX_PLAYERS
	Events.roster_changed.connect(queue_redraw)


func _draw() -> void:
	var ids: Array = Net.roster.keys()
	ids.sort()
	for i in Tuning.MAX_PLAYERS if Net.online else ids.size() + 1:
		var r := Rect2(0, i * ROW, size.x, ROW - 8)
		var here := i < ids.size()
		MenuKit.slab(self, r, MenuKit.SLAB if here else Color(MenuKit.SLAB, 0.35))
		if not here:
			MenuKit.text(self, r.position + Vector2(34, 32), empty_text, 19, Color(UiKit.DIM, 0.7))
			continue
		var p: Dictionary = Net.roster[ids[i]]
		var c: Color = p.get("color", UiKit.COLD)
		MenuKit.glow_line(self, r.position + Vector2(r.size.y * MenuKit.LEAN, 0), r.position + Vector2(0, r.size.y), c, 3.0)
		MenuKit.text(self, r.position + Vector2(34, 33), String(p.get("callsign", "Crew")), 23, UiKit.TEXT, &"title")
		var tag := "HOST" if ids[i] == 1 else "CREW"
		if ids[i] == Net.my_id(): tag += ", YOU"
		MenuKit.text(self, r.position + Vector2(r.size.x - 230, 32), tag, 16, c.lerp(Color.WHITE, 0.3), &"mono", 206, HORIZONTAL_ALIGNMENT_RIGHT)
