class_name NetSmoother
extends RefCounted
## Interpolation buffer for remotely simulated bodies. push() on receive, sample() every physics tick.

var _buf: Array = [] # [time, pos, quat, vel]
var velocity := Vector3.ZERO


func push(pos: Vector3, quat: Quaternion, vel: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if not _buf.is_empty() and pos.distance_to(_buf[-1][1]) > 400.0:
		_buf.clear() # teleport: don't smear across the map
	_buf.append([now, pos, quat.normalized(), vel])
	if _buf.size() > 12:
		_buf.pop_front()


func has_data() -> bool: return not _buf.is_empty()


func sample(fallback: Transform3D) -> Transform3D:
	if _buf.is_empty():
		return fallback
	var t := Time.get_ticks_msec() / 1000.0 - Tuning.NET_DELAY
	var last: Array = _buf[-1]
	if t >= last[0]:
		var ahead := minf(t - float(last[0]), 0.25) # dead-reckon briefly, then hold
		velocity = last[3]
		return Transform3D(Basis(last[2]), last[1] + last[3] * ahead)
	for i in range(_buf.size() - 1, 0, -1):
		var a: Array = _buf[i - 1]; var b: Array = _buf[i]
		if t >= a[0]:
			var k := clampf((t - a[0]) / maxf(b[0] - a[0], 0.0001), 0.0, 1.0)
			velocity = (a[3] as Vector3).lerp(b[3], k)
			return Transform3D(Basis((a[2] as Quaternion).slerp(b[2], k)), (a[1] as Vector3).lerp(b[1], k))
	velocity = _buf[0][3]
	return Transform3D(Basis(_buf[0][2]), _buf[0][1])
