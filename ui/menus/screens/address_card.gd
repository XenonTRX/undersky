class_name AddressCard
extends Control
## How friends reach this machine, in plain words. Used in the lobby and in the pause menu.

const NOTE := "Friends on the same network can type any of these. Friends elsewhere cannot reach you yet: either forward UDP port %d on your router to this machine and give them your public address, or put everyone on the same VPN (Tailscale, ZeroTier) and give them the address it assigns."


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.label(NOTE % port(), 18, UiKit.TEXT.lerp(UiKit.DIM, 0.45))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	l.position = Vector2(0, 26 + _list().size() * 46.0); l.anchor_right = 1.0; l.offset_right = 0.0; l.custom_minimum_size.y = 120


static func port() -> int: return int(Dev.opt("port", str(Net.PORT)))


## [[address, kind], ...] most likely to work first.
static func _list() -> Array:
	var out: Array = []
	for a in Net.lan_addresses():
		var vpn := a.begins_with("100.")
		out.append([a, "over VPN" if vpn else "same network"])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	if out.is_empty():
		out.append(["127.0.0.1", "no network found, this machine only"])
	return out.slice(0, 4)


func _draw() -> void:
	var y := 0.0
	for a: Array in _list():
		MenuKit.slab(self, Rect2(0, y, size.x, 40), MenuKit.SLAB_DEEP)
		MenuKit.text(self, Vector2(26, y + 28), a[0], 24, UiKit.COLD, &"mono")
		MenuKit.text(self, Vector2(size.x - 330, y + 26), a[1], 17, UiKit.DIM, &"body", 300, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 46.0
