extends Node
## GPU cost of sky features, measured by toggling them in place (other jobs share this GPU, so only the
## differences between interleaved rounds mean anything).
##   tools/run.sh --bot=res://tests/bots/sky_perf.gd --at=sky|choir|choir_out|maw
const SPOTS := {
	"sky": [Vector3(1500, 200, 2500), Vector3(-1000, -200, -2500)],
	"down": [Vector3(1500, 300, 2500), Vector3(500, -1000, 1000)],
	"choir_out": [Vector3(-1300, 160, -200), Vector3(-2300, 60, -1700)],
	"choir": [Vector3(-2300, 60, -1300), Vector3(-2300, 60, -1700)],
	"rust": [Vector3(-3400, -380, 4900), Vector3(-3400, -380, 5200)],
	"maw": [Vector3(2300, 220, 5200), Vector3(2300, 220, 5600)],
	"glass": [Vector3(6600, 330, -1300), Vector3(6600, 330, -900)],
}
const ROUNDS := 6
const FRAMES := 24
var cam: Camera3D
var plain_sky := ProceduralSkyMaterial.new()


func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	cam = Camera3D.new()
	cam.far = 30000.0; cam.near = 0.15; cam.fov = 75.0
	add_child(cam)
	cam.make_current()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var rig := SkyRig.current
	var clouds := get_tree().get_first_node_in_group(&"danger_clouds") as Node3D
	var cases := {
		"all": [func() -> void: pass, func() -> void: pass],
		"no sky shader": [func() -> void: rig.env.sky.sky_material = plain_sky, func() -> void: rig.env.sky.sky_material = rig.sky_mat],
		"no ssao": [func() -> void: rig.env.ssao_enabled = false, func() -> void: rig.env.ssao_enabled = true],
		"no ssr": [func() -> void: rig.env.ssr_enabled = false, func() -> void: rig.env.ssr_enabled = true],
		"no glow": [func() -> void: rig.env.glow_enabled = false, func() -> void: rig.env.glow_enabled = true],
	}
	if clouds:
		cases["no clouds"] = [func() -> void: clouds.set_visuals(false), func() -> void: clouds.set_visuals(true)]
	var motion := get_tree().get_first_node_in_group(&"speed_cues") as Node3D
	if motion:
		cases["no speed cues"] = [func() -> void: motion.hide(), func() -> void: motion.show()]
	for spot in Dev.opt("at", "sky,down").split(","):
		cam.look_at_from_position(SPOTS[spot][0], SPOTS[spot][1])
		cam.reset_physics_interpolation()
		await _frames(40)
		var got := {}
		for r in ROUNDS:
			for c: String in cases:
				(cases[c][0] as Callable).call()
				await _frames(6)
				var a := []
				for f in FRAMES:
					await get_tree().process_frame
					a.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
				a.sort()
				if not got.has(c): got[c] = []
				got[c].append(a[a.size() / 4])
				(cases[c][1] as Callable).call()
		var base := _median(got["all"])
		print("[perf] %s: frame %.2f ms GPU" % [spot, base])
		for c: String in cases:
			if c != "all":
				print("[perf]   %-14s saves %.2f ms" % [c, base - _median(got[c])])
	Dev.finish(true, "perf done")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _median(a: Array) -> float:
	var b := a.duplicate(); b.sort()
	return b[b.size() / 2]
