extends Node
## Two peers, one ram: the joiner drives into the host's parked car. The host's own car must be thrown, and the joiner must
## neither stop dead nor pass through (crewmates bump, but neither loses armour). With --same the joiner is put exactly where the host stands and the
## two must slide apart.  Start both with --mode=car:
##   HEADLESS=1 tools/run.sh --mode=car --host --port=P --bot=...   and   ... --join=127.0.0.1 --port=P --bot=...
const HOME := Vector3(-300, 340.05, 300)
var c: Car
var t := 0.0
var since := -1.0
var thrown := 0.0
var kept := 99.0
var peak := 0.0
var seen := 0.0           ## how far the other car was seen to move on this screen
var other: Car
var other_at := Vector3.INF
var alone := 0.0


func _physics_process(d: float) -> void:
	t += d
	if Game.player == null or t > 45.0:
		set_physics_process(false)
		Dev.finish(false, "no meeting: car %s, other %s" % [c != null, other != null])
		return
	if Game.player.car == null or Game.player.mode != PlayerController.Mode.DRIVING: return
	if c == null:
		c = Game.player.car
		var b := StaticBody3D.new(); b.collision_layer = Tuning.LAYER_WORLD
		var s := BoxShape3D.new(); s.size = Vector3(300, 2, 900)
		var cs := CollisionShape3D.new(); cs.shape = s; b.add_child(cs)
		Game.world.add_child(b); b.position = HOME + Vector3(0, -1.05, -200)
		c.place(Transform3D(Basis(Vector3.UP, PI * 0.5) if Net.is_host() else Basis.IDENTITY, HOME + (Vector3(0, 0, -110) if Net.is_host() or Dev.has("same") else Vector3.ZERO)))
	other = null
	for o: Car in Entities.all_of(&"car"):
		if o != c and o.owner_peer != 0: other = o
	if other == null or absf(other.global_position.y - HOME.y) > 4.0: return
	alone += d
	if alone < 1.5 and not Dev.has("same"): return
	if other_at == Vector3.INF: other_at = other.global_position
	if Dev.has("same"):
		thrown = maxf(thrown, c.speed())
		if alone > 5.0:
			set_physics_process(false)
			var gap_now := c.global_position.distance_to(other.global_position)
			await get_tree().create_timer(3.0 if Net.is_host() else 1.0).timeout
			Dev.finish(gap_now > 1.7 and thrown < 6.0 and c.armor >= c.stats.armor and c.global_position.y < HOME.y + 0.5, "%s: %.1f m apart, never faster than %.1f m/s, armour %.0f/%.0f" % ["host" if Net.is_host() else "joiner", gap_now, thrown, c.armor, c.stats.armor])
		return
	if not Net.is_host():
		c.input.throttle = 1.0
		seen = maxf(seen, other.global_position.distance_to(other_at))
		peak = maxf(peak, c.speed())
	var gap := c.global_position.distance_to(other.global_position)
	if gap < 5.2 and since < 0.0: since = 0.0
	if since >= 0.0:
		since += d
		thrown = maxf(thrown, c.speed()); kept = minf(kept, c.speed())
	if since > (1.5 if Net.is_host() else 3.0):     # the host must judge before the joiner leaves
		set_physics_process(false)
		if Net.is_host():
			await get_tree().create_timer(3.0).timeout
			Dev.finish(thrown > 5.0 and c.armor >= c.stats.armor, "parked host was thrown at %.0f m/s, armour %.0f/%.0f" % [thrown, c.armor, c.stats.armor])
		else: Dev.finish(kept > 5.0 and seen > 3.0 and c.armor >= c.stats.armor, "joiner arrived at %.0f m/s, never below %.0f, saw the other move %.0f m, armour %.0f/%.0f" % [peak, kept, seen, c.armor, c.stats.armor])
