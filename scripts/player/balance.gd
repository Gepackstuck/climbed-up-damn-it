extends RefCounted

var supports = 0
var mass_offset = Vector3.ZERO
var sway := Vector3.ZERO
var cooldown := 0.0
var transfer := Vector3.ZERO
var compression := 0.0
var sink_speed := 0.0
var landing := 0.0


func update(p, dt, incoming):
	cooldown -= dt
	var acceleration = p.motion.drive if p.is_on_floor() and not p.grip.count() else Vector3.ZERO
	transfer = transfer.lerp(acceleration / p.cfg.gravity, 1 - exp(-10 * dt))
	landing = maxf(0.0, landing - dt * 1.75)
	var hardness = clampf(landing, 0.0, 1.0)
	sink_speed -= (compression * (175.0 - hardness * 70.0) + sink_speed * (18.0 - hardness * 5.0)) * dt
	compression = clampf(compression + sink_speed * dt, 0, 0.46)
	if p.tumble > 0 or p.grip.count() or not p.is_on_floor() or p.vault.active or p.step_active:
		supports = 0
		mass_offset = Vector3.ZERO
		sway = sway.move_toward(Vector3.ZERO, dt * 3)
		return
	var speed = incoming.slide(Vector3.UP).length()
	var right = Vector3.RIGHT.rotated(Vector3.UP, p.facing)
	var space = p.get_world_3d().direct_space_state
	var unsupported = Vector3.ZERO
	var rig = p.get_node("Rig")
	var center = p.position + Vector3.UP * 0.95
	if not rig.body.fresh:
		var body = rig.body
		center = Vector3.ZERO
		var mass = 0.0
		for i in body.pos.size():
			var weight = 1.0 / body.WEIGHTS[i]
			center += body.pos[i] * weight
			mass += weight
		center /= mass
	if p.held:
		center = center.lerp(p.held.global_position, p.held.mass / (p.cfg.body_mass + p.held.mass))
	mass_offset = (center - p.position).slide(Vector3.UP).limit_length(0.48)
	supports = 0
	for side in [-1, 1]:
		var origin = p.position + right * side * 0.21 + Vector3.UP * 0.16
		var foot = 0 if side < 0 else 1
		if rig.feet.anchors[foot] != null:
			origin += (rig.feet.boots[foot] - p.position).slide(Vector3.UP).limit_length(0.28) * 0.18
		origin += mass_offset * 0.22
		var floor_hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 0.42, 5))
		if floor_hit.is_empty():
			unsupported += right * side
		else:
			supports += 1
	if supports == 1:
		unsupported *= clampf(1 + mass_offset.dot(unsupported) * 2, 0.5, 1.6)
	var previous = sway.length()
	var load = unsupported * clampf((speed - 2.8) * 0.55, 0, 1.7)
	sway = sway.move_toward(Vector3.ZERO, dt * (0.48 if load.length() > 0 else 1.9))
	sway += load * dt
	for i in p.get_slide_collision_count():
		var hit = p.get_slide_collision(i)
		var normal = hit.get_normal()
		if normal.y > 0.65 or cooldown > 0:
			continue
		var closing = (hit.get_collider_velocity() - incoming).dot(normal)
		var low = hit.get_position().y - p.position.y < 0.32
		if closing > 3 and not low and not hit.get_collider().is_in_group("sweeper"):
			sway -= normal.slide(Vector3.UP) * minf(0.9, (closing - 3) * 0.105)
			cooldown = 0.25
		if closing > 4 and (low or hit.get_collider().is_in_group("sweeper")):
			sway += normal.slide(Vector3.UP).normalized() * (1 if not low else -1) * minf(1.3, closing * 0.14)
			cooldown = 0.48
	if previous < 0.45 and sway.length() >= 0.45:
		p.stumbled.emit()
	p.velocity += sway * dt * 9
	if sway.length() >= 1.0:
		p.velocity += sway * 2.4
		p.fall(0.82)
		sway = Vector3.ZERO
