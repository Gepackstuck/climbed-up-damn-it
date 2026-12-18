extends RefCounted
const C = preload("res://scripts/player/controls.gd")


func release(p, throwing = false):
	if not p.held:
		return
	var item = p.held
	item.remove_collision_exception_with(p)
	p.remove_collision_exception_with(item)
	var carriers = item.get_meta("carriers",[])
	carriers.erase(p.get_instance_id())
	item.set_meta("carriers",carriers)
	if carriers.is_empty():
		item.remove_from_group("carried")
	else:
		throwing = false
	p.hand_mode = 0
	p.hold_offset = Vector3.ZERO
	if throwing:
		var direction = Vector3.FORWARD.rotated(Vector3.UP, p.facing) + Vector3.UP * 0.4
		var impulse = direction * minf(10 * item.mass, 42) * (1.32 if p.buttons & C.PULL else 1.0)
		item.apply_central_impulse(impulse)
		p.velocity -= impulse / p.cfg.body_mass
	p.held = null


func update(p, course):
	var forward = Vector3.FORWARD.rotated(Vector3.UP, p.facing)
	var chest = p.position + Vector3.UP * 1.1
	if p.held:
		var dest = chest + forward * 1.08
		var right = forward.cross(Vector3.UP)
		if p.pressed & C.WALK:
			p.hand_mode = {-1:1,1:0,0:-1}[p.hand_mode]
		dest += right*p.hand_mode*0.36+Vector3.UP*clampf(p.aim*0.78,-0.72,0.88)
		var pivot = p.held.to_global(p.hold_offset)
		var query = PhysicsRayQueryParameters3D.create(
			chest, dest + forward * 0.52, 3, [p.get_rid()]
		)
		if (
			p.pressed & (C.USE | C.THROW)
			or p.tumble > 0
			or dest.distance_to(pivot) > 2.2
			or p.grip.count()
			or p.get_world_3d().direct_space_state.intersect_ray(query)
		):
			release(p, p.pressed & C.THROW)
		else:
			var item = p.held
			var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
			var offset = pivot-item.position
			var shared = item.get_meta("carriers",[]).size()>1
			var lift = (dest-pivot)*145+(p.velocity-item.linear_velocity-item.angular_velocity.cross(offset))*22
			var force = ((lift + Vector3.UP * gravity) * item.mass).limit_length(p.cfg.carry_force*(0.55 if p.hand_mode else 1.0))
			if shared:
				force *= 0.5
			item.apply_force(force,offset)
			var turn = int(bool(p.buttons & C.FOOT_L))-int(bool(p.buttons & C.FOOT_R))
			item.apply_torque((right if p.buttons & C.PULL else Vector3.UP)*turn*item.mass*5)
			item.apply_torque(-item.angular_velocity * item.mass * 0.6)
			p.force -= force / p.cfg.body_mass
	elif p.pressed & C.USE and not p.grip.count():
		var best = 1.92
		for item in course.props:
			var dist = item.position.distance_to(chest)
			var kind = item.get_meta("kind",-1)
			if kind in [2,3,4,7,10]:
				var handle = item.to_local(chest).clamp(-item.get_meta("extent")*0.4,item.get_meta("extent")*0.4)
				dist = item.to_global(handle).distance_to(chest)
			if item.freeze or (item.is_in_group("carried") and (kind<0 or item.get_meta("carriers",[]).size()>=2)) or dist > best:
				continue
			if p.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(chest, item.position, 1)
			):
				continue
			best = dist
			p.held = item
		if p.held:
			var carriers = p.held.get_meta("carriers",[])
			carriers.append(p.get_instance_id())
			p.held.set_meta("carriers",carriers)
			if p.held.get_meta("kind",-1) in [2,3,4,7,10]:
				var extent = p.held.get_meta("extent")
				p.hold_offset = p.held.to_local(chest).clamp(-extent*0.4,extent*0.4)
			if not p.held.is_in_group("carried"):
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
