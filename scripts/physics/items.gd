extends RefCounted
const C = preload("res://scripts/player/controls.gd")


func release(p, throwing = false):
	if not p.held:
		return
	var item = p.held
	item.remove_collision_exception_with(p)
	p.remove_collision_exception_with(item)
	item.remove_from_group("carried")
	if throwing:
		var direction = Vector3.FORWARD.rotated(Vector3.UP, p.facing) + Vector3.UP * 0.4
		var impulse = direction * minf(10 * item.mass, 42)
		item.apply_central_impulse(impulse)
		p.velocity -= impulse / p.cfg.body_mass
	p.held = null


func update(p, course):
	var forward = Vector3.FORWARD.rotated(Vector3.UP, p.facing)
	var chest = p.position + Vector3.UP * 1.1
	if p.held:
		var dest = chest + forward * 1.08
		var query = PhysicsRayQueryParameters3D.create(
			chest, dest + forward * 0.52, 3, [p.get_rid()]
		)
		if (
			p.pressed & (C.USE | C.THROW)
			or p.tumble > 0
			or dest.distance_to(p.held.position) > 2.2
			or p.grip.count()
			or p.get_world_3d().direct_space_state.intersect_ray(query)
		):
			release(p, p.pressed & C.THROW)
		else:
			var item = p.held
			var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
			var lift = (dest - item.position) * 145 + (p.velocity - item.linear_velocity) * 22
			var force = ((lift + Vector3.UP * gravity) * item.mass).limit_length(p.cfg.carry_force)
			item.apply_central_force(force)
			item.apply_torque(-item.angular_velocity * item.mass * 0.6)
			p.force -= force / p.cfg.body_mass
	elif p.pressed & C.USE and not p.grip.count():
		var best = 1.92
		for item in course.props:
			var dist = item.position.distance_to(chest)
			if item.freeze or item.is_in_group("carried") or dist > best:
				continue
			if p.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(chest, item.position, 1)
			):
				continue
			best = dist
			p.held = item
		if p.held:
			p.held.add_to_group("carried")
			p.held.add_collision_exception_with(p)
			p.add_collision_exception_with(p.held)
	for i in p.get_slide_collision_count():
		var hit = p.get_slide_collision(i)
		var obj = hit.get_collider()
		if obj is RigidBody3D and not obj.freeze and abs(hit.get_normal().y) < 0.6:
			var axis = -hit.get_normal()
			var closing = maxf(0, (p.incoming - obj.linear_velocity).dot(axis))
			var reduced = 1.0 / (1.0 / obj.mass + 1.0 / p.cfg.body_mass)
			var impulse = axis * minf(12, closing * reduced)
			obj.apply_impulse(impulse, hit.get_position() - obj.global_position)
			p.velocity -= impulse / p.cfg.body_mass
