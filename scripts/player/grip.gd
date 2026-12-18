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
var step_timer := 0.0
var next := 0
var mantle := 0.0
var lip := 0.0
var swing := 0.0


func count():
	return int(points[0] != null) + int(points[1] != null)


func drop(i):
	if points[i] != null:
		points[i] = null
		surfaces[i] = null
		released.emit(i)


func clear(delay = 0.0):
	drop(0)
	drop(1)
	cooldown = delay
	mantle = 0.0
	swing = 0.0


func ray(p, a, b):
	return p.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, 5)
	)


func probe(p, i, dir):
	var side = dir.cross(Vector3.UP)
	var start = p.position + Vector3.UP * 1.35 + side * (i * 2 - 1) * 0.23
	var best = {}
	var score = -INF
	var angle = clampf(p.aim * 1.35 + 0.29, -1.13, 1.4)
	if count() and (p.previous & C.PULL or p.aim < -0.40):
		angle = 0.93
	for offset in [0.0, 0.23, -0.23, 0.48, -0.48]:
		var rise = tan(clampf(angle + offset, -1.2, 1.4))
		var hit = ray(p, start, start + (dir + Vector3.UP * rise).normalized() * p.cfg.reach)
		if (
			hit.is_empty()
			or hit.collider.is_in_group("smooth")
			or not hit.collider.is_in_group("grip")
		):
			continue
		var alignment = hit.normal.dot(-dir)
		if abs(hit.normal.y) > 0.42 or alignment < 0.44:
			continue
		var quality = alignment - absf(offset) * 0.7 - start.distance_to(hit.position) * 0.3
		if quality > score:
			score = quality
			best = hit
	if best.is_empty():
		return false
	normal = best.normal
	surfaces[i] = best.collider
	offsets[i] = best.collider.to_local(best.position)
	points[i] = best.position
	grabbed.emit(i)
	return true


func update(p, dt, buttons, wish, forward):
	cooldown -= dt
	step_timer -= dt
	if buttons & C.RELEASE:
		clear(0.24)
	if mantle > 0:
		mantle -= dt
		p.velocity = (
			Vector3.UP * 3.6 - normal * 0.65
			if p.position.y < lip + 0.07
			else -normal * 3.9 + Vector3.UP * 0.12
		)
		if mantle <= 0:
			clear(0.22)
		return true
	# Point the camera down to draw the body towards the hands.
	var pull = clampf((-p.aim - 0.36) / 0.42, 0, 1)
	if buttons & C.PULL:
		pull = 1.0
	var climbing = pull > 0.08
	for i in 2:
		if not (buttons & (C.LEFT << i)):
			drop(i)
			continue
		if points[i] != null:
			points[i] = surfaces[i].to_global(offsets[i])
			if points[i].distance_to(p.position + Vector3.UP * 1.35) > 1.15:
				drop(i)
		if cooldown <= 0 and stamina > 0.04 and points[i] == null:
			probe(p, i, -normal if count() else forward)
	if not count():
		stamina = minf(1, stamina + dt * (0.62 if p.is_on_floor() else 0.045))
		return false
	var side = (-normal).cross(Vector3.UP)
	var lateral = wish.dot(side)
	var vert = pull if climbing else minf(0, wish.dot(-normal))
	var moving = abs(vert) + abs(lateral) > 0.12
	var load = 1.75 if count() == 1 else (1.0 if moving else -0.15)
	if p.is_on_floor() and not moving:
		load = -1.8
	for surface in surfaces:
		if surface and surface.is_in_group("slippery"):
			load += 2.0
	stamina = clampf(stamina - dt * p.cfg.grip_cost * load, 0, 1)
	if stamina <= 0:
		clear(0.85)
		p.fall(0.42)
		return false
	# Alternate planted hands while traversing. A single hand only allows a short swing.
	if count() == 2 and moving and step_timer <= 0:
		probe(p, next, -normal)
		next = 1 - next
		step_timer = 0.105
	var center = points[0] if points[0] != null else points[1]
	if count() == 2:
		center = (points[0] + points[1]) * 0.5
	var delta = center - p.position
	var speed = p.cfg.climb
	if count() == 1:
		speed *= 0.56
		var horizontal = delta.dot(side) - (0.23 if points[1] != null else -0.23)
		swing += dt * (lateral * 13.0 + horizontal * 32.0 - swing * 3.1)
		swing = clampf(swing, -2.8, 2.8)
		lateral = swing / speed
		vert = clampf(vert + (delta.y - 1.55) * 2, -1, 1)
	else:
		swing = 0.0
	p.velocity = (
		side * lateral * speed
		+ Vector3.UP * vert * speed
		+ normal * clampf((delta.dot(normal) + 0.43) * 12, -3, 3)
	)
	p.facing = atan2(normal.x, normal.z)
	if climbing:
		var top = p.position - normal * 0.68 + Vector3.UP * 1.99
		var hit = ray(p, top, top - Vector3.UP * 1.96)
		if hit and hit.normal.y > 0.8 and not p.test_move(p.transform, Vector3.UP * 2.0):
			lip = hit.position.y
			mantle = (lip - p.position.y + 0.1) / 3.6 + 0.24
			drop(0)
			drop(1)
	return true
