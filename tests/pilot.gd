extends RefCounted
const C = preload("res://scripts/player/controls.gd")
var cycle = 0
var jumps = [-11.35, -17.06, -22.78, -28.36]
var hand = 0


func climb(p):
	var bits = C.LEFT | C.RIGHT | C.PULL
	if p.grip.count():
		cycle += 1
		if cycle % 32 == 27:
			hand = (
				0
				if (
					p.grip.points[0] != null
					and p.grip.points[1] != null
					and p.grip.points[0].y <= p.grip.points[1].y
				)
				else 1
			)
		if cycle % 32 >= 27:
			bits &= ~(C.LEFT << hand)
	else:
		cycle = 0
	return [Vector3.FORWARD, 0, bits, 0.61]


func opening(p):
	var z = p.position.z
	if (z < -2 and z > -5) or z < -30:
		return climb(p)
	var bits = 0
	if not jumps.is_empty() and z <= jumps[0]:
		bits = C.JUMP
		jumps.pop_front()
	return [Vector3.FORWARD, 0, bits, 0.0]
