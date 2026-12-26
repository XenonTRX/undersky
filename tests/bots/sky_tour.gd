extends Node
## Flies a free camera round fixed postcards and photographs them.
##   tools/run.sh --bot=res://tests/bots/sky_tour.gd --out=/tmp/sky --views=home,moon,low
## Views are name -> [position, look-at point, seconds to settle].
const VIEWS := {
	"home": [Vector3(0, 140, 1300), Vector3(-1500, 160, -2600), 1.0],
	"sunset": [Vector3(300, 420, 700), Vector3(-3600, 330, -4600), 1.0],
	"moon": [Vector3(-600, 300, 200), Vector3(5200, 1500, 3400), 1.0],
	"up": [Vector3(200, 500, 1500), Vector3(1500, 2600, -1500), 1.0],
	"low": [Vector3(1500, -640, 2500), Vector3(-1000, -700, -2500), 1.0],
	"down": [Vector3(1500, 900, 2500), Vector3(-500, -1100, 0), 1.0],
	"vantage6k": [Vector3(1200, 420, 450), Vector3(4300, 460, -4600), 1.0],
	"tumble6k": [Vector3(300, -150, 700), Vector3(-900, -470, 6700), 1.0],
}
var cam: Camera3D


func _ready() -> void:
	cam = Camera3D.new()
	cam.far = 30000.0; cam.near = 0.15; cam.fov = 70.0
	add_child(cam)
	cam.make_current()
	var want := Dev.opt("views").split(",", false)
	for v: String in VIEWS:
		if want.is_empty() or v in want:
			cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
			cam.reset_physics_interpolation()
			await get_tree().create_timer(VIEWS[v][2]).timeout
			await Dev.shot(v)
	Dev.finish(true, "tour done")
