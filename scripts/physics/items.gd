extends RefCounted
const C = preload("res://scripts/player/controls.gd")


func release(p, throwing = false):
	if not p.held:
		return
	var item = p.held
	item.freeze = false
	item.collision_mask = 7
	item.linear_velocity = p.velocity
	if throwing:
		item.linear_velocity += Vector3.FORWARD.rotated(Vector3.UP, p.facing) * 10 + Vector3.UP * 4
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
			or p.grip.count()
			or p.get_world_3d().direct_space_state.intersect_ray(query)
		):
			release(p, p.pressed & C.THROW)
		else:
			p.held.position = dest
			p.held.rotation = Vector3(0, p.facing, 0)
	elif p.pressed & C.USE and not p.grip.count():
		var best = 1.92
		for item in course.props:
			var dist = item.position.distance_to(chest)
			if item.freeze or dist > best:
				continue
			if p.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(chest, item.position, 1)
			):
				continue
			best = dist
			p.held = item
		if p.held:
			p.held.freeze = true
			p.held.collision_mask = 1
	for i in p.get_slide_collision_count():
		var hit = p.get_slide_collision(i)
		var obj = hit.get_collider()
		if obj is RigidBody3D and not obj.freeze and abs(hit.get_normal().y) < 0.6:
			obj.apply_central_impulse(-hit.get_normal() * 0.38)
