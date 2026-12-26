class_name ShipSmoother
extends NetSmoother
## NetSmoother that trusts the sender's clock instead of arrival times, and curves between packets.
## At 300 m/s one frame of arrival jitter is 5 m of stutter, so ships carry the tick each state was taken on.

const TICK := 1.0 / 60.0
var _offset := INF ## sender's clock minus ours


func push_at(tick: int, pos: Vector3, quat: Quaternion, vel: Vector3) -> void:
	var t := tick * TICK
	var o := t - Engine.get_physics_frames() * TICK
	if not _buf.is_empty():
		if t <= _buf[-1][0]:
			return
		if pos.distance_to(_buf[-1][1]) > 400.0:
			_buf.clear()
	# Early packets are the honest ones; late ones only drag the estimate a little.
	_offset = o if absf(o - _offset) > 0.5 else lerpf(_offset, o, 0.2 if o > _offset else 0.03)
	_buf.append([t, pos, quat.normalized(), vel])
	if _buf.size() > 12:
		_buf.pop_front()


func sample(fallback: Transform3D) -> Transform3D:
	if _buf.is_empty():
		return fallback
	var t := Engine.get_physics_frames() * TICK + _offset - Tuning.NET_DELAY
	var last: Array = _buf[-1]
	if t >= last[0]:
		velocity = last[3]
		return Transform3D(Basis(last[2]), last[1] + velocity * minf(t - last[0], 0.25))
	for i in range(_buf.size() - 1, 0, -1):
		var a: Array = _buf[i - 1]
		if t >= a[0]:
			var b: Array = _buf[i]
			var h: float = b[0] - a[0]
			var k: float = (t - a[0]) / h
			velocity = (a[3] as Vector3).lerp(b[3], k)
			var p := (a[1] as Vector3).bezier_interpolate(a[1] + a[3] * (h / 3.0), b[1] - b[3] * (h / 3.0), b[1], k)
			return Transform3D(Basis((a[2] as Quaternion).slerp(b[2], k)), p)
	velocity = _buf[0][3]
	return Transform3D(Basis(_buf[0][2]), _buf[0][1])
