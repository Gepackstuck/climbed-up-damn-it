extends Node3D
const G = preload("res://scripts/geo.gd")
const C = preload("res://scripts/player/controls.gd")
var segments = []
var tension := 0.0
var blend := 0.0
var rescue := -1


func _ready():
	for i in 12:
		segments.append(G.tube(self, Vector3.ZERO, 0.033, 1, "f7db62", 0.033, 6))


func solve(players, inputs, dt):
	var a = players[0]
	var b = players[1]
	var d = b.position - a.position
	var length = d.length()
	var axis = d.normalized()
	var cfg = a.cfg
	blend = minf(1, blend + dt * 3)
	var rest = cfg.slack
	rescue = -1
	a.tied = false
	b.tied = false
	for i in 2:
		var p = players[i]
		var buttons = inputs[i][2]
		if buttons & C.USE and (p.is_on_floor() or p.grip.count()) and not p.held:
			rescue = i
			p.tied = true
			rest = 1.1 if buttons & C.PULL else minf(rest, 2.1)
			var other = players[1 - i]
			if length < 1.85 and other.velocity.y < -2 and not other.is_on_floor():
				var catch_force = minf(75, -other.velocity.y * 12)
				other.force += Vector3.UP * catch_force
				p.force += (other.position - p.position).normalized() * catch_force * 0.28
			if buttons & C.PULL and other.position.y < p.position.y - 0.18 and length < 3.2:
				other.force += Vector3.UP * 33
			if buttons & C.PUSH and length < 2.1:
				players[1 - i].force += Vector3.UP * 40 + axis * (1 - 2 * i) * 24
			break
	var extension = maxf(0, length - rest)
	var relative = (b.velocity - a.velocity).dot(axis)
	var force = 0.0
	if extension > 0:
		force = (
			clampf(
				(
					cfg.stiffness * extension
					+ cfg.damping * relative
					+ maxf(0, length - cfg.limit) * 44
				),
				0,
				cfg.max_force
			)
			* blend
		)
	tension = force / cfg.max_force
	a.force += axis * force * (0.12 if rescue == 0 else 1.0)
	b.force -= axis * force * (0.12 if rescue == 1 else 1.0)


func draw_link(a, b):
	var start = a.position + Vector3.UP
	var end = b.position + Vector3.UP
	var sag = clampf((a.cfg.slack - start.distance_to(end)) * 0.25, 0, 0.88)
	var last = start
	for i in segments.size():
		var t = float(i + 1) / segments.size()
		var pt = start.lerp(end, t) - Vector3.UP * 4 * t * (1 - t) * sag
		G.span(segments[i], last, pt)
		segments[i].material_override = G.mat("ff4930" if tension > 0.42 else "ffda55")
		last = pt
