extends Node
## Turns the car so the low sun only just skims its back panel, where self-shadowing shows as fine stripes,
## and photographs it with several shadow settings.  tools/run.sh --mode=car --bot=res://tests/bots/paint_shadow.gd --out=/tmp/x
const TRY := [[2.0, 0.1], [4.0, 0.1], [6.0, 0.1], [2.0, 0.3], [4.0, 0.2]]


func _ready() -> void:
	await get_tree().create_timer(2.5).timeout
	var car := Game.player.car
	var sun: DirectionalLight3D = null
	for l: DirectionalLight3D in get_tree().root.find_children("Sun", "DirectionalLight3D", true, false): sun = l
	if car == null or sun == null: Dev.finish(false, "no car or no sun"); return
	var to_sun := sun.global_basis.z
	to_sun = Vector3(to_sun.x, 0, to_sun.z).normalized()
	car.freeze = true
	for deg: float in [84.0, 76.0]:
		# The back panel looks along +Z of the car; put it nearly edge-on to the sun.
		car.global_basis = Basis.looking_at(-to_sun.rotated(Vector3.UP, deg_to_rad(deg)))
		car.reset_physics_interpolation()
		await get_tree().create_timer(1.2).timeout
		for v: Array in TRY:
			sun.shadow_normal_bias = v[0]; sun.shadow_bias = v[1]
			await get_tree().create_timer(0.25).timeout
			await Dev.shot("%d_n%d_b%d" % [deg, v[0] * 10, v[1] * 100])
	Dev.finish(true, "done")
