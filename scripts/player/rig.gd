extends Node3D

const C = preload("res://scripts/player/controls.gd")
const G = preload("res://scripts/geo.gd")
const INK = "182e43"
const SNOW = "fff5df"
var limbs = []
var phase := 0.0
var loose = []
var old = []
var was_falling = false
var crouch := 0.0


func build(color):
	G.tube(self, Vector3.UP * 0.18, 0.245, 0.48, color, 0.30)
	G.ball(self, Vector3.UP * 0.41, Vector3(0.61, 0.28, 0.47), color)
	G.ball(self, Vector3.DOWN * 0.05, Vector3(0.51, 0.34, 0.45), INK)
	G.tube(self, Vector3.ZERO, 0.263, 0.10, INK)
	G.box(self, Vector3(0, 0.25, 0.234), Vector3(0.42, 0.47, 0.21), INK)
	G.box(self, Vector3(0, 0.25, 0.35), Vector3(0.36, 0.38, 0.06), color)
	for sign_x in [-1, 1]:
		G.box(self, Vector3(sign_x * 0.053, 0.27, 0.39), Vector3(0.046, 0.16, 0.015), SNOW).rotation.z = (
			sign_x * 0.65
		)
	G.tube(self, Vector3.UP * 0.49, 0.22, 0.10, INK)
	G.ball(self, Vector3.UP * 0.70, Vector3(0.55, 0.53, 0.55), SNOW)
	G.ball(self, Vector3(0, 0.69, -0.144), Vector3(0.53, 0.32, 0.36), INK)
	G.ball(self, Vector3(0, 0.71, -0.185), Vector3(0.46, 0.21, 0.31), "3b90a3")
	G.tube(self, Vector3.UP * 0.77, 0.29, 0.074, color)
	G.ball(self, Vector3.UP * 0.80, Vector3(0.57, 0.38, 0.56), color)
	for i in 4:
		var arm = i < 2
		limbs.append(
			[
				G.tube(self, Vector3.ZERO, 0.105, 1, color if arm else INK),
				G.tube(self, Vector3.ZERO, 0.086, 1, SNOW if arm else "344760"),
				G.ball(self, Vector3.ZERO, Vector3.ONE * 0.21, color if arm else INK),
				G.ball(
					self,
					Vector3.ZERO,
					Vector3(0.20, 0.21, 0.24) if arm else Vector3(0.22, 0.19, 0.34),
					INK
				)
			]
		)
		loose.append(Vector3.ZERO)
		old.append(Vector3.ZERO)


# Equal-length analytical two-link IK, pole projected onto the bend plane.
func solve(i, a, target, pole, length):
	var d = (target - a).limit_length(length * 2 - 0.001)
	if d.length() < 0.01:
		d = Vector3.DOWN * 0.02
	var bend = pole.slide(d.normalized()).normalized()
	if bend.length_squared() < 0.01:
		bend = Vector3.RIGHT.slide(d.normalized()).normalized()
	var joint = a + d * 0.5 + bend * sqrt(maxf(0, length * length - d.length_squared() * 0.25))
	var parts = limbs[i]
	G.span(parts[0], a, joint)
	G.span(parts[1], joint, a + d)
	parts[2].position = joint
	parts[3].position = a + d


# Four inertial masses simulated only during a fall, constrained by limb length.
func tumble(i, base, length, dt):
	var pos = loose[i]
	var end = pos + (pos - old[i]) * 0.964 + Vector3.DOWN * 21 * dt * dt
	old[i] = pos
	var root = to_global(base)
	end = root + (end - root).limit_length(2 * length - 0.01)
	var hit = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(root, end, 5)
	)
	if hit:
		end = hit.position + hit.normal * 0.09
	loose[i] = end
	return to_local(end)


func _physics_process(dt):
	if limbs.is_empty():
		return
	var p = get_parent()
	var speed = Vector2(p.velocity.x, p.velocity.z).length()
	phase += dt * speed * 2.35
	var stride = minf(1, speed / 5.0) if p.state == "run" else 0.0
	var falling = p.state == "fall"
	crouch = move_toward(crouch, 0.54 if falling and p.is_on_floor() else 0.0, dt * 4)
	position.y = 0.94 + abs(sin(phase)) * 0.048 * stride - crouch
	rotation = Vector3(p.roll - stride * 0.14, p.facing, 0)
	for i in 4:
		var arm = i < 2
		var side = 1 if i % 2 else -1
		var swing = side * sin(phase) * stride
		var a = Vector3(side * (0.265 if arm else 0.139), 0.38 if arm else -0.07, 0)
		var b = (
			Vector3(side * 0.39, -0.21, swing * 0.43 - 0.08)
			if arm
			else Vector3(
				side * 0.16, -0.84 + maxf(0, side * cos(phase)) * 0.23 * stride, -swing * 0.39
			)
		)
		if p.state == "air":
			b.y += 0.43 if arm else (0.32 if side > 0 else 0.15)
			b.x *= 1.68 if arm else 1.0
			b.z -= 0.27 * side
			if abs(p.roll) > 0.35:
				b = Vector3(side * 0.24, -0.25, -0.39)
		if p.state == "hang" and not arm:
			b += Vector3(0, 0.23 + side * 0.12, -0.31)
		if arm and p.grip.points[i] != null:
			b = to_local(p.grip.points[i])
		elif arm and (p.held or p.tied):
			b = Vector3(side * 0.27, 0.28, -0.70)
		elif arm and p.previous & (C.LEFT << i) and not p.previous & C.RELEASE:
			var angle = clampf(p.aim * 1.35 + 0.29, -1.13, 1.4)
			b = a + Vector3(side * 0.035, sin(angle) * 0.92, -cos(angle) * 0.92)
		var length = 0.47 if arm else 0.429
		if falling:
			if not was_falling:
				loose[i] = limbs[i][3].global_position
				old[i] = loose[i] - p.velocity * dt + Vector3(side * 0.045, -0.06, 0.025)
			b = tumble(i, a, length, dt)
		else:
			b = limbs[i][3].position.lerp(b, 1 - exp(-dt * 29))
		solve(i, a, b, Vector3(side * 0.6, -1, 1) if arm else Vector3(side * 0.12, 0, -1), length)
	was_falling = falling
