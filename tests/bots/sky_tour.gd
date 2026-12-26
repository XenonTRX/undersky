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
	"choir_5k": [Vector3(1200, 260, 1900), Vector3(-2300, 60, -1700), 1.0],
	"choir_2k": [Vector3(-900, 160, 0), Vector3(-2300, 60, -1700), 1.0],
	"choir_edge": [Vector3(-1850, 110, -1150), Vector3(-2300, 60, -1700), 1.0],
	"choir_in": [Vector3(-2300, 60, -1450), Vector3(-2300, 60, -1700), 1.0],
	"rust_5k": [Vector3(-500, -100, 900), Vector3(-3400, -380, 5200), 1.0],
	"rust_2k": [Vector3(-2600, -200, 3300), Vector3(-3400, -380, 5200), 1.0],
	"rust_in": [Vector3(-3400, -380, 4900), Vector3(-3400, -380, 5200), 1.0],
	"maw_5k": [Vector3(700, 260, 1200), Vector3(2300, 220, 5600), 1.0],
	"maw_2k": [Vector3(1700, 260, 3500), Vector3(2300, 220, 5600), 1.0],
	"maw_in": [Vector3(2250, 220, 5350), Vector3(2300, 220, 5600), 1.0],
	"glass_5k": [Vector3(1800, 420, 300), Vector3(6600, 330, -900), 1.0],
	"glass_2k": [Vector3(4600, 420, -300), Vector3(6600, 330, -900), 1.0],
	"glass_in": [Vector3(6600, 330, -1150), Vector3(6600, 330, -900), 1.0],
	"lane": [Vector3(-520, 145, -780), Vector3(-3600, 340, -5400), 1.0],
	"lane_side": [Vector3(-1500, 260, -1500), Vector3(-900, 170, -1700), 1.0],
	"rubble": [Vector3(300, -120, 1500), Vector3(0, -260, 0), 1.0],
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
	if "cruise" in want:
		await _run("cruise", 300.0)
	if "throttle" in want:
		await _run("throttle", 80.0)
	Dev.finish(true, "tour done")


## Moving shots: down the Mirrorlake lane at ship speeds.
func _run(shot_name: String, speed: float) -> void:
	var e := SkyLanes.ends(2)
	var dir := e[0].direction_to(e[1])
	var p := e[0] + Vector3(0, 12, 0)
	var t := 0.0
	while t < 1.6:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		p += dir * speed * d
		cam.look_at_from_position(p, p + dir * 100.0)
	await Dev.shot(shot_name)
