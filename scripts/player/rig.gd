extends Node3D
const C = preload("res://scripts/player/controls.gd")
const G = preload("res://scripts/geo.gd")
var body = preload("res://scripts/player/skeleton.gd").new()
var suit = preload("res://scripts/player/outfit.gd").new()
var phase := 0.0
var lean := Vector3.ZERO
var angular := Vector3.ZERO
var last_velocity := Vector3.ZERO
var crouch := 0.0
var compression := 0.0
var built = false
var hips_yaw := 0.0
var planted = [null, null]
var pump := 0.0


func build(color):
	suit.build(self, color)
	built = true


func reset():
	body.fresh = true
	body.feedback = Vector3.ZERO
	lean = Vector3.ZERO
	last_velocity = Vector3.ZERO
	angular = Vector3.ZERO
	hips_yaw = 0
	planted = [null, null]
	pump = 0
	crouch = 0
	compression = 0


func align(node, a, b, back):
	var up = (b - a).normalized()
	var right = up.cross(back).normalized()
	if right.length_squared() < 0.5:
		return
	node.global_transform = Transform3D(Basis(right, up, right.cross(up)), (a + b) * 0.5)


func _physics_process(dt):
	if not built:
		return
	var p = get_parent()
	var speed = Vector2(p.velocity.x, p.velocity.z).length()
	var heading = Basis(Vector3.UP, p.facing)
	var dv = heading.inverse() * (p.velocity - last_velocity)
	var v = heading.inverse() * p.velocity
	if last_velocity.y < -3 and p.is_on_floor():
		compression = minf(0.35, -last_velocity.y * 0.024)
	last_velocity = p.velocity
	phase += dt * speed * 2.35
	var stride = minf(1, speed / 5.0) if p.state == "run" else 0.0
	var falling = p.state == "fall"
	var hanging = p.state == "hang"
	var bar = p.grip.on_bar
	pump = move_toward(pump, p.grip.pump if bar else 0.0, dt * 6.2)
	var target = Vector3(-stride * 0.19, 0, 0)
	target.x -= 0.11 if p.held or p.carrying else 0.0
	target.y = sin(phase) * stride * 0.17
	target.z = -v.x * 0.038
	if hanging:
		target.z = clampf(-v.x * 0.095, -0.48, 0.48)
		if p.grip.count() == 1:
			var side = -1 if p.grip.points[0] != null else 1
			target.z += 0.36 * side
			target.y += 0.27 * side
		if bar:
			var axis = heading.inverse() * p.grip.axis
			target.x = clampf(atan2(-axis.z, -axis.y), -1.42, 1.42)
			target.z += clampf(axis.x, -0.85, 0.85)
		else:
			target.x = -0.08 - p.grip.effort * 0.28
	if p.state == "pull":
		target.x = -0.83
	angular += Vector3(dv.z * 0.37, 0, -dv.x * 0.27).limit_length(2.6)
	angular += ((target - lean) * 104 - angular * 13) * dt
	lean = (lean + angular * dt).limit_length(1.7)
	hips_yaw = lerp_angle(hips_yaw, p.facing, dt * 11)
	compression = move_toward(compression, 0, dt * 0.91)
	crouch = move_toward(crouch, 0.63 if falling and p.is_on_floor() else compression, dt * 4.6)
	var center = p.position + Vector3.UP * (0.937 - crouch + absf(sin(phase)) * 0.042 * stride)
	var basis = heading * Basis.from_euler(Vector3(p.roll + lean.x, lean.y, lean.z))
	var lower = (
		Basis(Vector3.UP, hips_yaw)
		* Basis.from_euler(Vector3(p.roll + lean.x * 0.65, -lean.y * 0.48, lean.z * 0.6))
	)
	if bar:
		center += basis.y * (-0.08)
	var trunk = lerpf(0.49, 0.43, compression * 2)
	body.goals[0] = center
	body.goals[1] = center + basis.y * trunk
	body.goals[2] = body.goals[1] + basis * Vector3(0, 0.225, -0.028)
	for i in 4:
		var arm = i < 2
		var side = 1 if i % 2 else -1
		var swing = side * sin(phase) * stride
		var a = body.goals[1] + basis.x * side * 0.225 if arm else center + lower.x * side * 0.145
		var b = (
			center
			+ (
				lower
				* Vector3(
					side * 0.153, -0.84 + maxf(0, side * cos(phase)) * 0.27 * stride, -swing * 0.48
				)
			)
		)
		var pole = lower * Vector3(side * 0.13, 0, -1)
		if arm:
			b = center + basis * Vector3(side * 0.321, -0.286 + 0.29 * stride, swing * 0.50 - 0.155)
			pole = basis * Vector3(side * 0.53, -0.69, 1)
		elif p.is_on_floor() and not falling:
			b.y = p.position.y + 0.105 + maxf(0, side * cos(phase)) * 0.28 * stride
			# Pin the loaded boot in world space through the stance part of a stride.
			if stride > 0.18 and side * cos(phase) < -0.18:
				var foot = i - 2
				if planted[foot] == null or planted[foot].distance_to(b) > 0.42:
					planted[foot] = b
				planted[foot] += p.get_platform_velocity() * dt
				b = b.lerp(planted[foot], 0.84)
			else:
				planted[i - 2] = null
		elif not arm:
			planted[i - 2] = null
		if p.state == "air":
			b += (
				basis * Vector3(side * 0.31, 0.48, -0.16)
				if arm
				else lower * Vector3(0, 0.31 + side * 0.16, -side * 0.35)
			)
			if abs(p.roll) > 0.28 or p.previous & C.TUCK:
				b = (
					center
					+ (
						basis
						* Vector3(
							side * (0.24 if arm else 0.145),
							0.065 if arm else -0.31,
							-0.408 if arm else -0.19
						)
					)
				)
		if (hanging or p.state == "pull") and not arm:
			if bar:
				b = (
					center
					+ (
						lower
						* Vector3(
							side * 0.167,
							-0.77 + absf(pump) * 0.18,
							clampf(v.z * 0.067 - pump * 0.36, -0.68, 0.68)
						)
					)
				)
			else:
				b = (
					center
					+ (
						heading
						* Vector3(side * 0.21, -0.57 + side * 0.115 + 0.18 * p.grip.effort, -0.32)
					)
				)
				pole = heading * Vector3(side * 0.78, 0, -1)
		if arm:
			if p.grip.points[i] != null:
				b = p.grip.points[i]
			elif p.held or p.tied or p.carrying:
				b = center + basis * Vector3(side * 0.297, 0.21, -0.706)
			elif p.previous & (C.LEFT << i) and not p.previous & C.RELEASE:
				var angle = clampf(p.aim * 1.3 + 0.52, -0.8, 1.36)
				b = a + heading * Vector3(side * 0.028, sin(angle) * 0.875, -cos(angle) * 0.875)
		body.target(i, a, b, pole)
	body.step(p, dt)
	var x = body.pos
	align(suit.jacket, x[0], x[1], basis.z)
	suit.kit.rotation.x = clampf(angular.x * 0.046, -0.19, 0.19)
	suit.kit.rotation.z = clampf(angular.z * 0.045, -0.17, 0.17)
	suit.pelvis.global_transform = Transform3D(lower, x[0])
	suit.head.global_transform = Transform3D(
		basis * Basis(Vector3.RIGHT, clampf(p.aim * 0.52 - lean.x * 0.3, -0.56, 0.53)), x[2]
	)
	for i in 4:
		var k = body.ROOTS[i]
		if i < 2:
			suit.shoulders[i].global_position = x[k]
		G.span(suit.limbs[i][0], x[k], x[k + 1])
		G.span(suit.limbs[i][1], x[k + 1], x[k + 2])
		suit.joints[i].global_position = x[k + 1]
		suit.ends[i].global_transform = Transform3D(basis if i < 2 else lower, x[k + 2])
