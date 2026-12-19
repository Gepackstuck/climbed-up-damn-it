extends RefCounted

const C = preload("res://scripts/player/controls.gd")
var palms = [Vector3.ZERO, Vector3.ZERO]
var blend = [0.0, 0.0]
var anchors = [null, null]
var surfaces = [null, null]
var normals = [Vector3.UP, Vector3.UP]
var rolls = [0.0, 0.0]
var forward = [0.0, 0.0]
var boots = [Vector3.ZERO, Vector3.ZERO]
var wall = [null, null]
var pressure := 0.0
var twist := 0.0
var height := 0.0
var cycle := 0.0
var grounded := false
var pace := 0.0
var clock := 0.0
var weight_shift := Vector3.ZERO
var climb_anchor = [null, null]
var climb_surfaces = [null, null]
var climb_offsets = [Vector3.ZERO, Vector3.ZERO]
var climb_from = [Vector3.ZERO, Vector3.ZERO]
var climb_to = [Vector3.ZERO, Vector3.ZERO]
var climb_next_surface = [null, null]
var climb_next_offset = [Vector3.ZERO, Vector3.ZERO]
var climb_timing = [0.0, 0.0]
var placement = [0,0]
var manual_time = [0.0,0.0]
var climb_weight := 0.0


func probe(p, start, end):
	return p.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, end, 5)
	)


func clear_planted():
	anchors = [null, null]
	surfaces = [null, null]


func reset_climb():
	for i in 2:
		climb_anchor[i] = null
		climb_surfaces[i] = null
		climb_offsets[i] = Vector3.ZERO
		climb_next_surface[i] = null
		climb_timing[i] = 0.0
		wall[i] = null
	climb_weight = 0.0


func update(p, heading, dt):
	clock += dt
	var v = p.velocity.slide(Vector3.UP)
	var speed = v.length()
	var active = (
		p.is_on_floor()
		and p.state in ["idle", "run"]
		and p.motion.slide_time <= 0
		and p.posture<2 and not p.step_active and p.motion.handstand<=0
	)
	var pivoting = active and speed <= 0.24 and absf(p.motion.yaw_speed) > 1.1
	var moving = active and (speed > 0.24 or pivoting)
	pace = clampf(speed / 6, 0, 1) if active else 0.0
	var stance = lerpf(0.56, 0.24, pace)
	var travel_goal = lerpf(0.58, 0.66, pace)
	var cadence = 1.05
	if moving:
		cadence = clampf(speed * stance / travel_goal, 1.05, 2.45)
	if moving:
		cycle = fposmod(cycle + dt * cadence, 1)
	elif not active:
		cycle = 0
	var weight = 0.0
	var lowest = 0.0
	var sway = p.balance.sway
	var recovery = clampf(sway.length(), 0, 1.3)
	var spread = 1.0 + p.balance.compression * 0.26 + p.balance.landing * 0.05
	var half_step = v * (0.5 * stance / cadence)
	if v.dot(p.motion.drive) < -6:
		half_step += v.normalized() * 0.08
	var step_half = half_step.length()
	var step_dir = half_step / step_half if step_half > 0.0001 else Vector3.ZERO
	var landing_reach = minf(step_half * 0.5, 0.20) if moving else 0.0
	var trailing_reach = maxf(0.0, 2.0 * step_half - landing_reach)
	var step_reach = maxf(0.56, trailing_reach + 0.17)
	var shift_sum = Vector3.ZERO
	var shift_count = 0
	if not p.grip.count() or p.grip.on_bar:
		if climb_anchor[0] != null or climb_anchor[1] != null or climb_timing[0] > 0.0 or climb_timing[1] > 0.0:
			reset_climb()
		climb_weight = lerpf(climb_weight, 0.0, 1 - exp(-dt * 10))
	for i in 2:
		var side = i * 2 - 1
		var base = p.position + heading.x * side * lerpf(0.155, 0.109, pace) * spread
		base += sway * (0.24 * recovery + (0.13 if sway.dot(heading.x) * side > 0 else 0.0))
		if pivoting:
			base -= heading.z * side * signf(p.motion.yaw_speed) * 0.11
		var t = fposmod(cycle + 0.5 * i, 1)
		var support = not moving or t < stance
		var planted = anchors[i] != null
		if planted and is_instance_valid(surfaces[i]) and surfaces[i].collision_layer:
			boots[i] = surfaces[i].to_global(anchors[i])
			if (
				boots[i].distance_to(base) > (step_reach if moving else 0.24)
				or absf(boots[i].y - p.position.y - 0.103) > 0.34
			):
				planted = false
		else:
			planted = false
		anchors[i] = null
		var target_roll = 0.0
		if not active:
			forward[i] = 0.0
			rolls[i] = lerpf(rolls[i], 0.0, 1 - exp(-dt * 16))
			continue
		if not support or not planted:
			var u = clampf((t - stance) / (1 - stance), 0, 1)
			var goal = base
			if moving:
				var offset = 0.0
				if support:
					offset = lerpf(landing_reach, -trailing_reach, clampf(t / stance, 0, 1))
				else:
					offset = lerpf(-trailing_reach, landing_reach, 0.5 - 0.5 * cos(PI * u))
				goal = base + step_dir * offset
				if not support:
					goal += (p.motion.drive * 0.007).limit_length(0.12) * sin(PI * u)
			var hit = probe(p, goal + Vector3.UP * 0.36, goal - Vector3.UP * 0.38)
			var valid = hit and hit.normal.y > 0.62
			var normal = hit.normal if valid else Vector3.UP
			normals[i] = normal
			boots[i] = hit.position + normal * 0.103 if valid else goal + Vector3.UP * 0.04
			if not support:
				boots[i].y += sin(PI * u) * (0.065 + pace * 0.25) * (1.3 - u * 0.6)
				if moving:
					target_roll = lerpf(-0.46, 0.18 - pace * 0.08, smoothstep(0.0, 0.82, u))
			elif valid:
				surfaces[i] = hit.collider
				if moving and grounded and t < dt * cadence:
					p.footstep.emit()
			else:
				support = false
		if support:
			if moving:
				var stance_u = clampf(t / stance, 0, 1)
				target_roll = (
					0.18 * (1 - pace * 0.55) * (1 - smoothstep(0.0, 0.26, stance_u))
					- 0.46 * smoothstep(0.52, 1.0, stance_u)
				)
			anchors[i] = surfaces[i].to_local(boots[i])
			weight += side
			lowest = minf(lowest, boots[i].y - base.y - 0.103)
			shift_sum += (boots[i] - p.position).slide(Vector3.UP)
			shift_count += 1
		# Lead the physical arm by its measured response time at the current cadence.
		var stride_forward = cos(TAU * (t + cadence * 0.105)) if moving else 0.0
		forward[i] = lerpf(forward[i], stride_forward, 1 - exp(-dt * 22))
		rolls[i] = lerpf(rolls[i], target_roll, 1 - exp(-dt * 20))
	grounded = active
	weight_shift = weight_shift.lerp(
		shift_sum / shift_count if shift_count > 0 else Vector3.ZERO, 1 - exp(-dt * 14)
	)
	pressure = lerpf(pressure, weight, 1 - exp(-dt * 17))
	var spread_z = (boots[0] - boots[1]).dot(heading.z) if active else 0.0
	twist = lerpf(twist, clampf(spread_z * 0.29, -0.22, 0.22), 1 - exp(-dt * 18))
	var dip = -0.042 - pace * 0.085 + lowest * 0.45 if active else 0.0
	if moving:
		dip -= cos((cycle - stance * 0.5) * TAU * 2) * pace * 0.042
	if active and not moving:
		dip += sin(clock * 1.15) * 0.006
	height = lerpf(height, dip, 1 - exp(-dt * 24))


func wall_probe(p, hip, heading, side, height, normal):
	var origin = hip + heading.x * side * 0.115 + normal * 0.62
	origin.y = hip.y + height
	var hit = probe(p, origin, origin - normal * 1.15)
	if not hit or hit.normal.dot(normal) < 0.72:
		return {}
	return hit


func foothold(p, i, hip, heading, dt):
	var n = p.grip.normal
	var side = i * 2 - 1
	manual_time[i] = maxf(0,manual_time[i]-dt)
	if manual_time[i]<=0:
		placement[i] = 0
	if p.pressed & (C.FOOT_L << i) and climb_timing[i]<=0:
		var y = clampf(p.aim*0.72-0.25,-0.68,0.35)
		if p.buttons & C.TUCK:
			y = 0.31
		var manual = wall_probe(p,hip,heading,side*1.75,y,n)
		if manual:
			placement[i] = 2 if p.buttons & C.TUCK else (1 if p.buttons & C.PUSH else 0)
			manual_time[i] = 1.65 if placement[i] else 1.15
			climb_from[i] = wall[i] if wall[i]!=null else hip-Vector3.UP*0.6
			climb_to[i] = manual.position+manual.normal*[0.125,0.09,0.19][placement[i]]
			climb_next_surface[i] = manual.collider
			climb_next_offset[i] = manual.collider.to_local(climb_to[i])
			climb_timing[i] = 0.26
	if climb_anchor[i] == null and climb_timing[i] <= 0.0:
		var first = wall_probe(p, hip, heading, side, -0.39 - i * 0.08, n)
		if first.is_empty():
			wall[i] = hip - Vector3.UP * 0.81
			return wall[i]
		var start = first.position + first.normal * 0.125
		climb_anchor[i] = start
		climb_surfaces[i] = first.collider
		climb_offsets[i] = first.collider.to_local(start)
		wall[i] = start
	if climb_timing[i] > 0.0:
		climb_timing[i] = maxf(0.0, climb_timing[i] - dt)
		var t = 1.0 - climb_timing[i] / 0.26
		var eased = smoothstep(0.0, 1.0, t)
		var pos = climb_from[i].lerp(climb_to[i], eased)
		pos += n * sin(PI * t) * 0.11 + Vector3.UP * sin(PI * t) * 0.03
		wall[i] = pos
		if climb_timing[i] <= 0.0:
			climb_anchor[i] = climb_to[i]
			climb_surfaces[i] = climb_next_surface[i]
			climb_offsets[i] = climb_next_offset[i]
			wall[i] = climb_anchor[i]
	else:
		if climb_anchor[i] != null:
			if not is_instance_valid(climb_surfaces[i]) or not climb_surfaces[i].collision_layer:
				climb_anchor[i] = null
			else:
				climb_anchor[i] = climb_surfaces[i].to_global(climb_offsets[i])
				wall[i] = climb_anchor[i]
				if climb_surfaces[i].is_in_group("slippery"):
					climb_offsets[i].y -= dt * (0.12 + p.grip.effort * 0.24)
				var distance = hip.distance_to(climb_anchor[i])
				var compressed = climb_anchor[i].y > hip.y - 0.04 or distance < 0.30
				var stretched = distance > 0.74
				if (stretched or compressed) and (manual_time[i]<=0 or distance>0.88) and climb_timing[1 - i] <= 0.0:
					var height = -0.49 if compressed else -0.35
					var next = wall_probe(p, hip, heading, side, height, n)
					if not next.is_empty():
						var target = next.position + next.normal * 0.125
						climb_from[i] = wall[i]
						climb_to[i] = target
						climb_next_surface[i] = next.collider
						climb_next_offset[i] = next.collider.to_local(target)
						climb_timing[i] = 0.26
						climb_anchor[i] = null
	if i == 1:
		var left = climb_anchor[0] != null and climb_timing[0] <= 0.0
		var right = climb_anchor[1] != null and climb_timing[1] <= 0.0
		var target_weight = 0.0
		if left and not right:
			target_weight = -1.0
		elif right and not left:
			target_weight = 1.0
		elif left and right:
			var center_hip = p.position + Vector3.UP * 0.93
			target_weight = (
				1.0
				if center_hip.distance_to(climb_anchor[1]) > center_hip.distance_to(climb_anchor[0])
				else -1.0
			)
		climb_weight = lerpf(climb_weight, target_weight, 1 - exp(-dt * 9))
	return wall[i]


func brace(p, shoulder, fallback, i, dt):
	# Predict the landing, but apply pressure only within actual arm reach.
	var velocity = p.incoming.slide(Vector3.UP)
	var falling = p.state == "fall" or p.velocity.y < -5.0
	var direction = velocity.normalized()
	if falling:
		direction = (direction * 0.47 + Vector3.DOWN).normalized()
	elif velocity.length() < 1:
		direction = p.balance.sway.normalized()
	var contact = {}
	if direction.length_squared() > 0.5:
		var reach = 0.94
		if falling and (p.velocity.y < -9 or p.state == "fall"):
			reach += clampf(-p.velocity.y * 0.16, 0, 1.95)
		contact = probe(p, shoulder, shoulder + direction * reach)
	if contact and contact.normal.dot(direction) < -0.42:
		palms[i] = contact.position + contact.normal * 0.085
		var distance = shoulder.distance_to(palms[i])
		var closing = maxf(0, -p.incoming.dot(contact.normal))
		if distance < 0.79 and closing > 0.6:
			var pressure_force = minf(16, closing * 2.5 + (0.79 - distance) * 26)
			p.force += contact.normal * pressure_force * 0.5
			if contact.collider is RigidBody3D and not contact.collider.freeze:
				contact.collider.apply_impulse(-contact.normal * pressure_force * 0.5 * dt * p.cfg.body_mass, contact.position - contact.collider.global_position)
	blend[i] = move_toward(blend[i], 1 if contact else 0, dt * (15 if contact else 7))
	return fallback.lerp(shoulder + (palms[i] - shoulder).limit_length(0.87), blend[i])
