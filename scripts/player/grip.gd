extends RefCounted

const C = preload("res://scripts/player/controls.gd")
signal grabbed(index: int)
signal released(index: int)
var loads = [0.0, 0.0]
var fatigue = [Vector3.ZERO,Vector3.ZERO]
var strain = [0.0, 0.0]
var velocities = [Vector3.ZERO, Vector3.ZERO]
var points = [null, null]
var surfaces = [null, null]
var offsets = [Vector3.ZERO, Vector3.ZERO]
var visual = [Vector3.ZERO, Vector3.ZERO]
var visual_from = [Vector3.ZERO, Vector3.ZERO]
var reach_timing = [0.0, 0.0]
var normals = [Vector3.UP, Vector3.UP]
var climb_drive := 0.0
var normal := Vector3.ZERO
var resting = false
var stamina := 1.0
var cooldown := 0.0
var mantle := 0.0
var mantle_total := 0.0
var mantle_from = Vector3.ZERO
var mantle_goal = Vector3.ZERO
var mantle_rim = Vector3.ZERO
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


func render_points():
	return [
		visual[0] if points[0] != null else null,
		visual[1] if points[1] != null else null,
	]


func refresh_normal():
	var sum = Vector3.ZERO
	for i in 2:
		if points[i] != null:
			sum += normals[i]
	if sum.length_squared() > 0.01:
		normal = sum.normalized()


func drop(i):
	if points[i] != null:
		loads[i] = 0.0
		velocities[i] = Vector3.ZERO
		points[i] = null
		surfaces[i] = null
		reach_timing[i] = 0.0
		released.emit(i)
		refresh_normal()
	if not count():
		on_bar = false
		tension = 0
		axis = Vector3.DOWN


func clear(delay = 0.0):
	resting = false
	drop(0)
	drop(1)
	cooldown = delay
	strain.fill(0.0)
	mantle = 0
	mantle_total = 0
	effort = 0
	blocked = 0
	climb_drive = 0.0


func ray(p, a, b):
	return p.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, 5)
	)


func attach(i, obj, pos, n, bar):
	points[i] = pos
	surfaces[i] = obj
	offsets[i] = obj.to_local(pos)
	normals[i] = n
	var gap = visual[i].distance_to(pos)
	if bar or gap > 0.88 or visual[i].length_squared() < 0.01:
		visual[i] = pos
		reach_timing[i] = 0.0
	else:
		visual_from[i] = visual[i]
		reach_timing[i] = 0.20 if gap > 0.04 else 0.0
	on_bar = bar
	if not bar:
		refresh_normal()
	else:
		normal = n.normalized() if n.length_squared() > 0.01 else normal
	grabbed.emit(i)


func probe(p, i, forward, wish):
	var dir = forward if not count() or on_bar else -normal
	if count() == 1 and not on_bar and absf(wish.dot(normal.cross(Vector3.UP))) > 0.62:
		dir = forward
	var right = dir.cross(Vector3.UP)
	if right.length_squared() < 0.01:
		return
	right = right.normalized()
	var sign_x = i * 2 - 1
	var start = p.position + Vector3.UP * 1.38 + right * sign_x * 0.215
	var rig = p.get_node("Rig")
	var skeleton = rig.body
	if skeleton.pos.size() > 0:
		var shoulder = skeleton.pos[skeleton.ROOTS[i]]
		if shoulder.length_squared() > 0.01 and not skeleton.fresh:
			start = shoulder
	if not count() or on_bar:
		var nearest
		var distance = p.cfg.reach
		var aim_at = start+Vector3.UP*clampf(p.aim+0.38,0,0.7)+forward*0.36
		for knot in p.get_tree().get_nodes_in_group("rope_grip"):
			var at = knot.global_position
			if at.distance_to(start)>p.cfg.reach or at.y<start.y-0.18 or at.distance_to(aim_at)>=distance:
				continue
			if count() and surfaces[1-i].get_parent()!=knot.get_parent():
				continue
			if not ray(p,start,at).is_empty():
				continue
			nearest = knot
			distance = at.distance_to(aim_at)
		if nearest:
			attach(i,nearest,nearest.global_position,Vector3.DOWN,true)
			return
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
	var lateral = clampf(forward.dot(right) + wish.dot(right) * 0.55, -0.78, 0.78)
	if p.buttons & C.WALK:
		lateral = clampf(lateral-sign_x*0.58,-0.94,0.94)
	var other = points[1 - i]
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
		if count() and hit.normal.dot(normal) < -0.05:
			continue
		if other != null and hit.position.distance_to(other) < 0.19:
			continue
		var quality = hit.normal.dot(-dir) - absf(offset) * 0.9 - absf(lateral) * 0.12
		if quality > score:
			score = quality
			best = hit
	if not best:
		return
	var anchor = best.position
	var top = anchor + Vector3.UP * 0.32 - best.normal * 0.03
	var rim = ray(p, top, top - Vector3.UP * 0.34)
	if (
		rim
		and rim.collider == best.collider
		and rim.normal.y > 0.85
		and rim.position.distance_to(start) < p.cfg.reach
	):
		anchor.y = rim.position.y
	if skeleton.pos.size() > 0:
		var hand = skeleton.pos[skeleton.ROOTS[i] + 2]
		if hand.length_squared() > 0.01 and (
			visual[i].length_squared() < 0.01 or hand.distance_to(anchor) < visual[i].distance_to(anchor)
		):
			visual[i] = hand
	attach(i, best.collider, anchor, best.normal, false)


func midpoint():
	if count() == 2:
		return (points[0] + points[1]) * 0.5
	return points[0] if points[0] != null else points[1]


func update(p, dt, buttons, wish, forward):
	resting = false
	cooldown -= dt
	blocked &= buttons
	if buttons & C.RELEASE:
		clear(0.18)
		blocked = buttons & (C.LEFT | C.RIGHT)
	for i in 2:
		if points[i] == null:
			var recovery = 1.2 if p.is_on_floor() else (0.9 if buttons & C.WALK else 0.55)
			fatigue[i] = fatigue[i].move_toward(Vector3.ZERO,dt*recovery)
			strain[i] = maxf(0, strain[i] - dt * 0.85)
		elif not is_instance_valid(surfaces[i]) or (surfaces[i] is PhysicsBody3D and not surfaces[i].collision_layer):
			drop(i)
			mantle = 0
	if mantle > 0:
		return mantle_step(p, dt, buttons)
	anchor_velocity = Vector3.ZERO
	var existing = count()
	for i in 2:
		var bit = C.LEFT << i
		if not buttons & bit:
			drop(i)
			continue
		if points[i] != null:
			var at = surfaces[i].to_global(offsets[i])
			velocities[i] = (at - points[i]) / dt
			anchor_velocity += velocities[i] / maxi(1, existing)
			points[i] = at
		elif cooldown <= 0 and not blocked & bit and stamina > 0.04:
			probe(p, i, forward, wish)
	update_visuals(dt)
	if not count():
		effort = 0
		climb_drive = 0.0
		stamina = minf(1, stamina + dt * (0.62 if p.is_on_floor() else 0.045))
		return false
	var pull = 1.0 if buttons & C.PULL else clampf((-p.aim - 0.32) / 0.42, 0, 1)
	effort = move_toward(effort, pull, dt * (4.4 if pull > effort else 1.6))
	var footholds = p.get_node("Rig").feet.wall
	var legs = int(footholds[0] != null) + int(footholds[1] != null)
	var load = 1.35 if count() == 1 else (-0.12 if effort < 0.08 and not on_bar else 0.19)
	load += effort * (0.72 - legs * 0.20) + maxf(0, tension - 32) * 0.013
	var stance = p.get_node("Rig").feet
	for i in 2:
		if not on_bar and stance.wall[i]!=null and stance.manual_time[i]>0 and stance.climb_timing[i]<=0:
			load -= effort*[0.02,0.065,0.10][stance.placement[i]]
	if p.is_on_floor() and pull < 0.1:
		load = -1.9
	for obj in surfaces:
		if obj and obj.is_in_group("slippery"):
			load += 1.8
	resting = count()==2 and not on_bar and pull<0.08 and tension<45 and not surfaces.any(func(s): return s and s.is_in_group("slippery"))
	if resting:
		stamina = minf(1,stamina+dt*p.cfg.hang_recovery)
	else:
		stamina = clampf(stamina - dt * p.cfg.grip_cost * load, 0, 1)
	if stamina <= 0:
		p.fall(0.47)
		return false
	if on_bar:
		pendulum(p, dt, wish)
	else:
		climb(p, dt, wish)
	for i in 2:
		if points[i] == null:
			continue
		if on_bar:
			loads[i] = tension / count()
		var quality = surfaces[i].get_meta("quality", 1.0)
		if not on_bar:
			var wrist = (points[i] - p.position - Vector3.UP * 1.38).normalized()
			quality *= 1 - 0.18 * absf(wrist.dot(normal.cross(Vector3.UP)))
		var intensity = clampf(loads[i]/p.cfg.gravity,0,2.4)
		var exertion = Vector3(intensity/quality, intensity*(0.6+effort),effort*(1.3-0.2*legs))
		var rest = p.cfg.arm_recovery if resting else 0.0
		fatigue[i] = (fatigue[i]+dt*(exertion*0.026-Vector3.ONE*rest)).clamp(Vector3.ZERO,Vector3.ONE)
		var exhausted = maxf(fatigue[i].x,maxf(fatigue[i].y,fatigue[i].z))
		quality *= 1.0-0.4*smoothstep(0.6,1,exhausted)
		var overload = maxf(0, loads[i] / (p.cfg.gravity * quality) - 1.65)
		strain[i] = clampf(strain[i] + dt * (minf(6, overload) - 0.24), 0, 1)
		if strain[i] >= 1 or exhausted>=1:
			p.stumbled.emit()
			drop(i)
			blocked |= C.LEFT << i
	return count() > 0 or mantle > 0


func update_visuals(dt):
	for i in 2:
		if points[i] == null:
			continue
		if reach_timing[i] > 0.0:
			reach_timing[i] = maxf(0.0, reach_timing[i] - dt)
			var t = 1.0 - reach_timing[i] / 0.20
			visual[i] = visual_from[i].lerp(points[i], smoothstep(0.0, 1.0, t))
			visual[i] += normals[i] * sin(PI * t) * 0.07
		else:
			visual[i] = visual[i].lerp(points[i], 1 - exp(-dt * 18))


func mantle_step(p, dt, buttons):
	mantle -= dt
	var elapsed = clampf(1.0 - mantle / maxf(0.001, mantle_total), 0, 1)
	var pull_phase = clampf(elapsed / 0.64, 0, 1)
	var vault_phase = clampf((elapsed - 0.64) / 0.36, 0, 1)
	var eased_pull = 1.0 - pow(1.0 - pull_phase, 3)
	var eased_vault = vault_phase * vault_phase * (3 - 2 * vault_phase)
	var mid = Vector3(
		lerpf(mantle_from.x, mantle_goal.x, 0.12 * eased_pull),
		lerpf(mantle_from.y, mantle_goal.y - 0.52, eased_pull),
		lerpf(mantle_from.z, mantle_goal.z, 0.12 * eased_pull)
	)
	var goal = mid.lerp(mantle_goal, eased_vault)
	var delta = goal - p.position
	var desired = delta / maxf(dt, 0.001)
	desired = desired.limit_length(3.0)
	if p.position.y < lip + 0.01:
		desired.y = maxf(desired.y, 1.6)
	p.velocity = p.velocity.lerp(desired, 1 - exp(-dt * 8))
	for i in 2:
		if points[i] != null and surfaces[i]:
			points[i] = surfaces[i].to_global(offsets[i])
	update_visuals(dt)
	anchor_velocity = Vector3.ZERO
	if mantle <= 0 or vault_phase >= 1:
		clear(0.22)
		return false
	return true


func pendulum(p, dt, wish):
	var center = midpoint()
	pump = wish.dot(Vector3.FORWARD)
	for obj in surfaces:
		if obj and obj.is_in_group("rope_grip"):
			var rope = obj.get_parent()
			var idx = rope.grips.find(obj)+1
			rope.points[idx] += Vector3.DOWN*minf(0.055,dt*dt*p.cfg.body_mass*1.6/count())
			for hook in rope.hooks:
				if hook[0] is RigidBody3D:
					hook[0].apply_central_force(Vector3.DOWN*p.cfg.body_mass*4.905/count())
	var radius = 1.25 - effort * 0.32
	if p.buttons & C.TUCK:
		radius = 0.84
	var delta = p.position + Vector3.UP * 0.93 - center
	axis = delta.normalized()
	var relative = p.velocity - anchor_velocity
	var tangential = relative.slide(axis)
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
	var rig = p.get_node("Rig")
	var chest = rig.body
	var arms = count()
	var center = midpoint()
	var side = (-normal).cross(Vector3.UP).normalized()
	var relative = p.velocity - anchor_velocity
	var feet = rig.feet
	var drive_target = 0.0
	var hip_center = p.position + Vector3.UP * 0.93
	for i in 2:
		if feet.climb_anchor[i] != null and feet.climb_timing[i] <= 0.0:
			var leg_len = hip_center.distance_to(feet.climb_anchor[i])
			var bend = clampf(0.82 - leg_len, 0.0, 0.5)
			drive_target += clampf(bend * 26.0, 0.0, 7.2) * effort
	drive_target = minf(drive_target, 12.5)
	climb_drive = lerpf(climb_drive, drive_target, 1 - exp(-dt * 7))
	var leg_drive = climb_drive
	var pull_rise = 0.74 if arms == 2 else 0.62
	if p.buttons & C.TUCK:
		leg_drive += 2.6*feet.climb_weight*feet.climb_weight
	if p.buttons & C.WALK and effort>0:
		var back = ray(p,hip_center,hip_center+normal*1.05)
		if back and back.normal.dot(normal)<-0.8:
			leg_drive += 5.5
			stamina = minf(1,stamina+dt*0.038)
	var hang = 2.12 - effort * pull_rise + (0.05 if arms == 1 else 0.0)
	var mean_y = 0.0
	for i in 2:
		if points[i] != null:
			mean_y += points[i].y
	mean_y /= arms
	var share = [0.0, 0.0]
	if arms == 2:
		var total_share = 0.0
		for i in 2:
			var diagonal = -feet.climb_weight * (i * 2 - 1)
			share[i] = (
				(1.0 + clampf((points[i].y - mean_y) * 2.8, -0.62, 0.62))
				* (1.0 + 0.30 * clampf(diagonal, -1.0, 1.0))
			)
			total_share += share[i]
		for i in 2:
			share[i] /= total_share
	else:
		share[0 if points[0] != null else 1] = 1.0
	var error = mean_y - hang - p.position.y
	var desired_rise = clampf(error * 3.4, -1.2, 1.25)
	var pull_accel = clampf((desired_rise - relative.y) * 8.0, -15.0, 8.5)
	var support = maxf(0.0, cfg.gravity + pull_accel - leg_drive)
	var limit = cfg.pull_strength * (0.80 if arms == 1 else 0.58)
	var total = 0.0
	for i in 2:
		if points[i] == null:
			continue
		loads[i] = clampf(support * share[i], 0, limit)
		total += loads[i]
	if arms == 1:
		var low = mean_y - p.position.y
		var ceiling = maxf(0, cfg.gravity + (low - 0.70) * cfg.arm_spring - relative.y * 17)
		var scale = minf(1, ceiling / maxf(total, 0.001))
		loads[0 if points[0] != null else 1] *= scale
		total *= scale
	else:
		var low = minf(points[0].y, points[1].y) - p.position.y
		var ceiling = maxf(0, cfg.gravity + (low - 0.78) * cfg.arm_spring - relative.y * 17)
		var scale = minf(1, ceiling / maxf(total, 0.001))
		loads[0] *= scale
		loads[1] *= scale
		total *= scale
	tension = total
	var diff = center - p.position
	var sideways = diff.dot(side)
	var depth = diff.dot(normal) + 0.40 + 0.13 * (1 - effort)
	var accel = Vector3.UP * (total + leg_drive - cfg.gravity)
	accel += side * (
		sideways * (20 if arms == 1 else 34)
		- relative.dot(side) * (1.45 if arms == 1 else 2.65)
		+ wish.dot(side) * 14
	)
	accel += normal * (depth * 100 - relative.dot(normal) * 13)
	relative += accel * dt
	relative.y = minf(cfg.climb, relative.y)
	for i in 2:
		if points[i] == null:
			continue
		var shoulder = p.position + Vector3.UP * 1.38 + side * (i * 2 - 1) * 0.215
		if chest.pos.size() > 0 and not chest.fresh:
			shoulder = chest.pos[chest.ROOTS[i]]
		var d = shoulder + (relative + anchor_velocity - velocities[i]) * dt - points[i]
		var stretch = d.length() - cfg.reach
		if stretch > 0:
			var impulse = minf(14, stretch / dt)
			relative -= d.normalized() * impulse
			loads[i] += impulse / dt
			tension += impulse / dt
	p.velocity = relative + anchor_velocity
	p.facing = lerp_angle(p.facing, atan2(normal.x, normal.z), 1 - exp(-dt * 9))
	if effort > 0.55 and diff.y < 1.54:
		var top = p.position - normal * 0.66 + Vector3.UP * 1.45
		var hit = ray(p, top, top - Vector3.UP * 1.44)
		if (
			hit
			and hit.normal.y > 0.82
			and hit.position.y <= center.y + 0.2
			and not p.test_move(p.transform, Vector3.UP * 1.5)
		):
			begin_mantle(p, hit, side)
	return


func begin_mantle(p, hit, side):
	lip = hit.position.y
	mantle_from = p.position
	mantle_goal = Vector3(
		hit.position.x - hit.normal.x * 0.52,
		lip + 0.02,
		hit.position.z - hit.normal.z * 0.52
	)
	mantle_total = clampf(0.72 + (lip - p.position.y) * 0.28, 0.86, 1.32)
	mantle = mantle_total
	var rim = hit.position + Vector3.UP * 0.015
	mantle_rim = rim
	var skeleton = p.get_node("Rig").body
	if skeleton.pos.size() > 0:
		for i in 2:
			var hand = skeleton.pos[skeleton.ROOTS[i] + 2]
			if hand.length_squared() > 0.01:
				visual[i] = hand
	for i in 2:
		var target = rim - hit.normal * 0.10 + side * (i * 2 - 1) * 0.20
		attach(i, hit.collider, target, hit.normal, false)
	normal = hit.normal
