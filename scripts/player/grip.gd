extends RefCounted

const C = preload("res://scripts/player/controls.gd")
signal grabbed(index: int)
signal released(index: int)
var points = [null, null]
var surfaces = [null, null]
var offsets = [Vector3.ZERO, Vector3.ZERO]
var normal := Vector3.ZERO
var stamina := 1.0
var cooldown := 0.0
var mantle := 0.0
var lip := 0.0
var on_bar := false
var tension := 0.0
var effort := 0.0
var blocked := 0
var axis := Vector3.DOWN
var pump := 0.0
var anchor_velocity := Vector3.ZERO


func count():
	return int(points[0] != null) + int(points[1] != null)


func drop(i):
	if points[i] != null:
		points[i] = null
		surfaces[i] = null
		released.emit(i)
	if not count():
		on_bar = false
		tension = 0
		axis = Vector3.DOWN


func clear(delay = 0.0):
	drop(0)
	drop(1)
	cooldown = delay
	mantle = 0
	effort = 0
	blocked = 0


func ray(p, a, b):
	return p.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, 5)
	)


func attach(i, obj, pos, n, bar):
	points[i] = pos
	surfaces[i] = obj
	offsets[i] = obj.to_local(pos)
	normal = n
	on_bar = bar
	grabbed.emit(i)


func probe(p, i, forward, wish):
	var dir = forward if not count() or on_bar else -normal
	var right = dir.cross(Vector3.UP)
	var sign_x = i * 2 - 1
	var start = p.position + Vector3.UP * 1.38 + right * sign_x * 0.215
	# Bars have a continuous grab axis. Find the closest unobstructed point.
	if not count() or on_bar:
		for bar in p.get_tree().get_nodes_in_group("bar"):
			if absf(bar.global_position.z - start.z) > 1.05:
				continue
			if count() and surfaces[1 - i] != bar:
				continue
			var target = bar.global_position
			target.x = clampf(start.x, target.x - bar.width / 2, target.x + bar.width / 2)
			if target.y < start.y - 0.18 or target.distance_to(start) > p.cfg.reach:
				continue
			if not ray(p, start, target).is_empty():
				continue
			attach(i, bar, target, Vector3.DOWN, true)
			return
	if on_bar:
		return
	var aim = clampf(p.aim * 1.3 + 0.52, -0.75, 1.35)
	if p.previous & C.PULL:
		aim = 1.15
	var lateral = clampf(forward.dot(right) + wish.dot(right) * 0.46, -0.72, 0.72)
	var best = {}
	var score = -INF
	for offset in [0.0, -0.18, 0.18, -0.38, -0.65, -0.96, -1.28]:
		var angle = clampf(aim + offset, -0.85, 1.42)
		var heading = (dir + right * lateral + Vector3.UP * tan(angle)).normalized()
		var hit = ray(p, start, start + heading * p.cfg.reach)
		if not hit or not hit.collider.is_in_group("grip") or hit.collider.is_in_group("smooth"):
			continue
		if hit.normal.dot(-dir) < 0.52 or absf(hit.normal.y) > 0.36:
			continue
		if count() and hit.normal.dot(normal) < 0.8:
			continue
		var quality = hit.normal.dot(-dir) - absf(offset)
		if quality > score:
			score = quality
			best = hit
	if not best:
		return
	# Keep the hand at the edge when the final few centimetres are within reach.
	var top = best.position + Vector3.UP * 0.32 - best.normal * 0.03
	var rim = ray(p, top, top - Vector3.UP * 0.34)
	if (
		rim
		and rim.collider == best.collider
		and rim.normal.y > 0.85
		and rim.position.distance_to(start) < p.cfg.reach
	):
		best.position.y = rim.position.y
	attach(i, best.collider, best.position, best.normal, false)


func midpoint():
	if count() == 2:
		return (points[0] + points[1]) * 0.5
	return points[0] if points[0] != null else points[1]


func update(p, dt, buttons, wish, forward):
	cooldown -= dt
	blocked &= buttons
	if buttons & C.RELEASE:
		clear(0.18)
		blocked = buttons & (C.LEFT | C.RIGHT)
	if mantle > 0:
		p.velocity -= p.velocity.slide(Vector3.UP).slide(normal) * minf(1, dt * 12)
		mantle -= dt
		# A final leg drive is possible only once the chest has reached the rim.
		if p.position.y < lip + 0.035:
			p.velocity += Vector3.UP * clampf((3.5 - p.velocity.y) * 15, -32, 45) * dt
			p.velocity -= normal * 6 * dt
		else:
			p.velocity = p.velocity.move_toward(-normal * 3.4, 32 * dt)
		if mantle <= 0:
			clear(0.22)
		return true
	anchor_velocity = Vector3.ZERO
	var existing = count()
	for i in 2:
		var bit = C.LEFT << i
		if not buttons & bit:
			drop(i)
			continue
		if points[i] != null:
			var at = surfaces[i].to_global(offsets[i])
			anchor_velocity += (at - points[i]) / dt / maxi(1, existing)
			points[i] = at
		elif cooldown <= 0 and not blocked & bit and stamina > 0.04:
			probe(p, i, forward, wish)
	if not count():
		effort = 0
		stamina = minf(1, stamina + dt * (0.62 if p.is_on_floor() else 0.045))
		return false
	var pull = 1.0 if buttons & C.PULL else clampf((-p.aim - 0.32) / 0.42, 0, 1)
	effort = move_toward(effort, pull, dt * (4.4 if pull > effort else 1.6))
	var load = 1.35 if count() == 1 else (-0.12 if effort < 0.08 and not on_bar else 0.19)
	load += effort * 0.51 + maxf(0, tension - 32) * 0.013
	if p.is_on_floor() and pull < 0.1:
		load = -1.9
	for obj in surfaces:
		if obj and obj.is_in_group("slippery"):
			load += 1.8
	stamina = clampf(stamina - dt * p.cfg.grip_cost * load, 0, 1)
	if stamina <= 0:
		p.fall(0.47)
		return false
	if on_bar:
		pendulum(p, dt, wish)
	else:
		climb(p, dt, wish)
	return true


func pendulum(p, dt, wish):
	var center = midpoint()
	pump = wish.dot(Vector3.FORWARD)
	var radius = 1.25 - effort * 0.32
	var delta = p.position + Vector3.UP * 0.93 - center
	axis = delta.normalized()
	var relative = p.velocity - anchor_velocity
	var tangential = relative.slide(axis)
	# Semi-implicit pendulum with a unilateral length constraint. Pumping does
	# work only along the tangent. Letting go preserves this actual velocity.
	var accel = Vector3.DOWN * p.cfg.gravity + wish.slide(axis) * p.cfg.pump - tangential * 0.48
	relative += dt * accel
	var predicted = delta + relative * dt
	var excess = maxf(0, predicted.length() - radius)
	var correction = predicted.normalized() * minf(13, excess / dt)
	tension = correction.length() / dt
	relative -= correction
	p.velocity = relative + anchor_velocity
	if absf(axis.x) > 0.08 or absf(axis.z) > 0.08:
		p.facing = lerp_angle(p.facing, 0.0, dt * 4)


func climb(p, dt, wish):
	var cfg = p.cfg
	var center = midpoint()
	var side = (-normal).cross(Vector3.UP)
	var diff = center - p.position
	var relative = p.velocity - anchor_velocity
	var hang = 1.99 - effort * (0.97 if count() == 2 else 0.83)
	# No hold ever advances until its own button is released. The lower arm
	# bounds compression, so the player must move that hand to gain height.
	var error = diff.y - hang
	if count() == 2:
		error = minf(error, minf(points[0].y, points[1].y) - p.position.y - 0.74)
	var force = clampf(
		cfg.gravity + error * cfg.arm_spring - relative.y * 17,
		0,
		cfg.pull_strength * (1.0 if count() == 2 else 0.86)
	)
	tension = force
	var sideways = diff.dot(side)
	var depth = diff.dot(normal) + 0.40 + 0.13 * (1 - effort)
	var accel = Vector3.UP * (force - cfg.gravity)
	accel += side * (sideways * 30 - relative.dot(side) * 2.65 + wish.dot(side) * 14)
	accel += normal * (depth * 100 - relative.dot(normal) * 13)
	relative += accel * dt
	relative.y = minf(cfg.climb, relative.y)
	# Project separating velocity out of a taut arm, retaining its tangent.
	for i in 2:
		if points[i] == null:
			continue
		var shoulder = p.position + Vector3.UP * 1.38 + side * (i * 2 - 1) * 0.215
		var d = shoulder + relative * dt - points[i]
		var stretch = d.length() - cfg.reach
		if stretch > 0:
			var impulse = minf(14, stretch / dt)
			relative -= d.normalized() * impulse
			tension += impulse / dt
	p.velocity = relative + anchor_velocity
	p.facing = lerp_angle(p.facing, atan2(normal.x, normal.z), minf(1, dt * 20))
	if effort > 0.55 and diff.y < 1.32:
		var top = p.position - normal * 0.66 + Vector3.UP * 1.45
		var hit = ray(p, top, top - Vector3.UP * 1.44)
		if (
			hit
			and hit.normal.y > 0.82
			and hit.position.y <= center.y + 0.2
			and not p.test_move(p.transform, Vector3.UP * 1.5)
		):
			lip = hit.position.y
			mantle = (lip - p.position.y) / 3.45 + 0.39
			drop(0)
			drop(1)
