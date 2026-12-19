extends Node3D
const C = preload("res://scripts/player/controls.gd")
const G = preload("res://scripts/geo.gd")
var body = preload("res://scripts/player/skeleton.gd").new()
var suit = preload("res://scripts/player/outfit.gd").new()
const Stance = preload("res://scripts/player/stance.gd")
var lean := Vector3.ZERO
var angular := Vector3.ZERO
var last_velocity := Vector3.ZERO
var crouch := 0.0
var compression := 0.0
var built = false
var hips_yaw := 0.0
var feet = Stance.new()
var pump := 0.0
var head_lag := Vector2.ZERO
var head_lag_velocity := Vector2.ZERO
var kit_swing := Vector2.ZERO
var kit_velocity := Vector2.ZERO
var release_left := [0.0, 0.0]
var release_from := [Vector3.ZERO, Vector3.ZERO]
var had_grip := [false, false]


func build(color):
	suit.build(self, color)
	built = true


func reset():
	body.fresh = true
	body.feedback = Vector3.ZERO
	body.torque = Vector3.ZERO
	lean = Vector3.ZERO
	last_velocity = Vector3.ZERO
	angular = Vector3.ZERO
	hips_yaw = 0
	feet = Stance.new()
	pump = 0
	crouch = 0
	compression = 0
	head_lag = Vector2.ZERO
	head_lag_velocity = Vector2.ZERO
	kit_swing = Vector2.ZERO
	kit_velocity = Vector2.ZERO
	release_left = [0.0, 0.0]
	release_from = [Vector3.ZERO, Vector3.ZERO]
	had_grip = [false, false]


func align(node, a, b, back):
	var up = (b - a).normalized()
	var right = up.cross(back).normalized()
	if right.length_squared() < 0.5:
		return
	node.global_transform = Transform3D(Basis(right, up, right.cross(up)), (a + b) * 0.5)


func physical_frame(right, up, fallback):
	var y = up.normalized()
	var x = right.slide(y).normalized()
	if x.length_squared() < 0.9 or y.length_squared() < 0.9:
		return fallback
	return Basis(x, y, x.cross(y))


func air_pose(p, v):
	var space = p.get_world_3d().direct_space_state
	var clearance = 3.4
	var ray = space.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			p.position + Vector3.UP * 0.1, p.position + Vector3.DOWN * 4.0, 5, [p.get_rid()]
		)
	)
	if ray:
		clearance = maxf(0.0, p.position.y - ray.position.y)
	var rise = clampf(p.velocity.y / 8.0, 0.0, 1.0)
	var fall = clampf(-p.velocity.y / 8.0, 0.0, 1.35)
	var apex = clampf(1.0 - absf(p.velocity.y) / 3.4, 0.0, 1.0)
	var speed = Vector2(p.velocity.x, p.velocity.z).length()
	var speed_ratio = clampf(speed / 6.0, 0.0, 1.4)
	var landing = clampf((1.0 - clearance / 2.2) * fall * 1.8, 0.0, 1.0)
	var spin = absf(p.motion.angular) / 8.65
	var tuck = 0.0
	if p.previous & C.TUCK or absf(p.roll) > 0.28:
		tuck = clampf(0.62 + 0.38 * maxf(spin, clampf(absf(p.roll) / 1.35, 0.0, 1.0)), 0.0, 1.0)
	else:
		tuck = apex * (
			0.58 + 0.22 * minf(speed_ratio, 1.0)
			+ (0.20 if p.leap == 2 else (0.10 if p.leap == 3 else 0.0))
		)
		if p.leap == 0:
			tuck *= 0.65
		tuck *= 1.0 - landing * 0.94
		tuck = clampf(tuck, 0.0, 0.92)
	var bias = sin(
		p.air_time * 2.1
		+ float(p.motion.flips) * 1.7
		+ float(p.motion.launches) * 2.3
		+ p.facing * 0.65
		+ p.roll * 0.35
	)
	return {
		"rise": rise,
		"fall": fall,
		"tuck": tuck,
		"trail": clampf(-v.z, -6.0, 9.0) * 0.032,
		"drag": -v.x * 0.028,
		"bias": bias,
		"landing": landing,
		"clearance": clearance,
	}


func _physics_process(dt):
	if not built or not is_inside_tree():
		return
	var p = get_parent()
	var speed = Vector2(p.velocity.x, p.velocity.z).length()
	var heading = Basis(Vector3.UP, p.facing)
	var dv = heading.inverse() * (p.velocity - last_velocity)
	var v = heading.inverse() * p.velocity
	compression = p.balance.compression
	last_velocity = p.velocity
	var local_accel = dv / maxf(dt, 0.001)
	var vertical_kick = clampf(local_accel.y, -45.0, 45.0)
	var side_kick = clampf(local_accel.x, -40.0, 40.0)
	var head_target = Vector2(
		clampf(-vertical_kick * 0.0030, -0.24, 0.24),
		clampf(side_kick * 0.0034 + p.motion.yaw_speed * 0.02, -0.22, 0.22)
	)
	head_lag_velocity += ((head_target - head_lag) * 70.0 - head_lag_velocity * 8.5) * dt
	head_lag += head_lag_velocity * dt
	head_lag = head_lag.limit_length(0.32)
	var kit_target = Vector2(
		clampf(-vertical_kick * 0.0055 - lean.x * 0.10, -0.34, 0.34),
		clampf(side_kick * 0.006 + lean.z * 0.22, -0.3, 0.3)
	)
	kit_velocity += ((kit_target - kit_swing) * 46.0 - kit_velocity * 5.2) * dt
	kit_swing += kit_velocity * dt
	kit_swing = kit_swing.limit_length(0.45)
	feet.update(p, heading, dt)
	body.soles = feet.anchors
	var stride = minf(1, speed / 5.0) if p.state == "run" else 0.0
	var falling = p.state == "fall"
	var hanging = p.state == "hang"
	var bar = p.grip.on_bar
	var vaulting = p.state == "vault" and p.vault.active
	pump = move_toward(pump, p.grip.pump if bar else 0.0, dt * 6.2)
	var speed_ratio = clampf(speed / 6.0, 0.0, 1.0)
	var shift = heading.inverse() * p.balance.transfer
	var braking = clampf(shift.z, 0.0, 1.0)
	var target = (
		Vector3(-speed_ratio * 0.38 * (1.0 - braking * 0.85), 0, 0)
		if p.state in ["run", "idle"]
		else Vector3(-stride * 0.19, 0, 0)
	)
	target.x += 0.14 if p.held or p.carrying else 0.0
	target.y = -feet.twist * 1.25 - p.motion.yaw_speed * 0.023
	target.z = -v.x * 0.045 + clampf(p.motion.yaw_speed * 0.045, -0.3, 0.3)
	target += Vector3(shift.z, -p.motion.yaw_speed * 0.018, -shift.x) * 0.55
	target.x = clampf(target.x, -0.66, 0.60)
	if p.state == "air":
		target.x = -clampf(-v.z, -4.0, 9.0) * 0.045
		target.x += -clampf(p.velocity.y * 0.01, -0.12, 0.08)
		target.x += 0.12 if p.held or p.carrying else 0.0
		target.z += clampf(v.x * 0.05, -0.35, 0.35)
	if p.motion.slide_time > 0:
		target.x = 0.67
	var sway = heading.inverse() * p.balance.sway
	target += Vector3(sway.z, 0, -sway.x) * 0.85
	if hanging:
		target.z = clampf(-v.x * 0.095, -0.48, 0.48)
		var imbalance = clampf((p.grip.loads[1] - p.grip.loads[0]) / p.cfg.gravity, -1, 1)
		target.z += imbalance * 0.21
		target.y += imbalance * 0.16
		if p.grip.count() == 1:
			var side = -1 if p.grip.points[0] != null else 1
			target.z += 0.19 * side
			target.y += 0.15 * side
		if bar:
			var axis = heading.inverse() * p.grip.axis
			target.x = clampf(atan2(-axis.z, -axis.y), -1.42, 1.42)
			target.z += clampf(axis.x, -0.85, 0.85)
		else:
			target.x = -0.08 - p.grip.effort * 0.28
	var climbing_pose = (hanging or p.state == "pull") and not bar
	var climb_weight = feet.climb_weight if climbing_pose else 0.0
	var mantle_progress = 0.0
	if climbing_pose and p.grip.mantle > 0 and p.grip.mantle_total > 0:
		mantle_progress = clampf(1.0 - p.grip.mantle / p.grip.mantle_total, 0.0, 1.0)
		climb_weight = lerpf(climb_weight, 1.0, smoothstep(0.06, 0.46, mantle_progress))
	if climbing_pose:
		target.z += -climb_weight * 0.15
		target.y += climb_weight * 0.075
	if p.state == "pull":
		if mantle_progress < 0.64:
			target.x = lerpf(-0.50, -0.72, smoothstep(0.0, 1.0, mantle_progress / 0.64))
		else:
			target.x = lerpf(-0.72, -0.14, smoothstep(0.0, 1.0, (mantle_progress - 0.64) / 0.36))
	if vaulting:
		target = Vector3(p.vault.pose_pitch, 0.0, p.vault.pose_roll)
	angular += heading.inverse() * body.torque.limit_length(1.8)
	angular += Vector3(dv.z * 0.46, 0, -dv.x * 0.27).limit_length(3.0)
	angular += ((target - lean) * 104 - angular * 13) * dt
	lean = (lean + angular * dt).limit_length(1.7)
	if lean.x < -0.64:
		lean.x = -0.64
		angular.x = maxf(angular.x, 0.0)
	elif lean.x > 0.88:
		lean.x = 0.88
		angular.x = minf(angular.x, 0.0)
	hips_yaw = lerp_angle(hips_yaw, p.facing, dt * 11)
	var preparing = p.is_on_floor() and p.buttons & C.WALK and speed < 3.5
	if preparing:
		compression += 0.11
	if p.posture:
		compression = [0,0.41,0.38,0.63][p.posture]
	if p.motion.slide_time > 0:
		compression = 0.53
	crouch = move_toward(crouch, 0.63 if falling and p.is_on_floor() else compression, dt * 4.6)
	var center = p.position + Vector3.UP * (0.937 - crouch + feet.height) + p.step_lag
	center += heading.x * feet.pressure * 0.055
	center += p.balance.transfer * 0.093 + p.balance.sway * 0.12
	var weight_shift = heading.inverse() * feet.weight_shift
	if weight_shift.z > 0.0:
		weight_shift.z *= 0.35
	center += heading * weight_shift * (0.10 + 0.18 * feet.pace)
	if feet.grounded and p.state == "run":
		center += heading * Vector3(0, 0, -0.06 * speed_ratio)
	if climbing_pose:
		center += heading.x * climb_weight * 0.05
	var vault_pitch = p.vault.pose_pitch if vaulting else 0.0
	var vault_roll = p.vault.pose_roll if vaulting else 0.0
	if vaulting:
		center.y -= p.vault.center_drop
	if p.posture>=2:
		center.y = p.position.y+(0.56 if p.posture==2 else 0.315)+0.024*sin(feet.clock*9)
	var shoulder_roll = smoothstep(0, 1, 1 - p.motion.roll_time / 0.46) if p.motion.roll_time > 0 else 0.0
	var body_pitch = vault_pitch if vaulting else lean.x
	var body_roll = vault_roll if vaulting else lean.z + p.motion.bank
	if p.posture:
		body_pitch = [0,-0.46,-1.23,-1.50][p.posture]
	var spin = p.vault.spin if vaulting else p.motion.twist
	var acro = 1-p.motion.handstand/0.72 if p.motion.handstand>0 else 0
	if acro>0:
		if p.motion.cart_side:
			body_roll = -p.motion.cart_side*TAU*acro
		else:
			body_pitch = -TAU*acro
		center.y += 0.29*sin(PI*acro)
	if climbing_pose and p.buttons & C.TUCK:
		body_pitch -= 0.32
		center -= p.grip.normal*0.065
	if p.state == "swim":
		body_pitch = -1.04
		body_roll = sin(feet.clock*6)*0.19
	body_pitch -= TAU * shoulder_roll
	body_roll += sin(PI * shoulder_roll) * 0.48
	var basis = heading * Basis.from_euler(Vector3(p.roll + body_pitch, lean.y+spin, body_roll))
	var lower = (
		Basis(Vector3.UP, hips_yaw+spin)
		* Basis.from_euler(Vector3(
			p.roll + body_pitch * (1.0 if acro>0 else 0.75) - TAU * shoulder_roll * 0.25,
			feet.twist + climb_weight * 0.12,
			body_roll * (1.0 if acro>0 else 0.7) + feet.pressure * 0.095 - climb_weight * 0.12
		))
	)
	var chest_twist = -feet.twist * 1.5 - p.motion.yaw_speed * 0.045 - vault_roll * 0.15
	var chest = basis * Basis(Vector3.UP, chest_twist)
	if bar:
		center += basis.y * (-0.08)
	elif feet.grounded and p.state == "idle":
		center += basis * Vector3(sin(feet.clock * 0.72) * 0.006, sin(feet.clock * 1.36) * 0.008, 0)
	var air = air_pose(p, v) if p.state == "air" else {}
	for i in 2:
		if p.grip.points[i] != null:
			release_from[i] = p.grip.visual[i]
			release_left[i] = 0.0
			had_grip[i] = true
		elif had_grip[i]:
			had_grip[i] = false
			release_left[i] = 0.16
	var trunk = lerpf(0.49, 0.43, compression * 2)
	body.goals[0] = center
	body.goals[1] = center + basis.y * trunk
	body.goals[2] = body.goals[1] + chest * Vector3(0, 0.225, -0.028)
	for i in 4:
		var arm = i < 2
		var side = 1 if i % 2 else -1
		var a = body.goals[1] + chest.x * side * 0.225 if arm else center + lower.x * side * 0.145
		var b = center + lower * Vector3(side * 0.153, -0.84, 0)
		var pole = lower * Vector3(side * 0.13, 0, -1)
		if arm:
			var arm_swing = feet.forward[1 - i] if feet.grounded else 0.0
			var lift = arm_swing * (0.10 + 0.30 * feet.pace) * (1.0 - braking * 0.6)
			b = center + chest * Vector3(
				side * (0.321 + feet.pressure * 0.018 * side * side),
				-0.292 + 0.27 * stride + absf(lift) * 0.15,
				-0.155 - lift * 1.15 + side * feet.twist * 0.22
			)
			pole = chest * Vector3(side * 0.53, -0.69, 1)
			if feet.grounded and stride > 0 and not p.held and not p.carrying and not p.tied:
				# Swing from the shoulder. The forearm folds as the elbow comes forward.
				var reach = clampf(arm_swing, -1.0, 1.0)
				var angle = 0.34 - reach * 0.57 + body_pitch * 0.87
				var bend = 1.42 + reach * 0.23
				var upper = Vector3(0, -cos(angle), sin(angle)) * 0.445
				var fore = Vector3(side * 0.065, -cos(angle - bend), sin(angle - bend)) * 0.45
				var effort = smoothstep(0.0, 1.0, stride) * (1.0 - braking * 0.58)
				b = b.lerp(a + chest * (upper + fore), effort)
				pole = pole.lerp(chest * (upper + Vector3.RIGHT * side * 0.06), effort)
			if not bar and (hanging or p.state == "pull" or p.grip.points[i] != null):
				pole = chest * Vector3(side * 0.62, -0.95, 0.18)
			if (
				p.state in ["run", "idle"]
				and not p.held
				and not p.tied
				and not p.carrying
				and not hanging
				and not p.grip.count()
			):
				if braking > 0.05:
					b = b.lerp(center + chest * Vector3(side * 0.36, -0.24, -0.05), braking * 0.55)
				var stabilize = clampf(p.balance.landing * 0.85 + compression * 1.6, 0.0, 1.0)
				if stabilize > 0.02:
					var brace_out = center + chest * Vector3(
						side * (0.46 + 0.10 * stabilize),
						-0.10 + 0.16 * (1.0 - stabilize),
						-0.20 + side * 0.04
					)
					b = b.lerp(brace_out, stabilize * 0.85)
		elif feet.grounded:
			b = feet.boots[i - 2]
		if not arm and p.motion.slide_time > 0:
			b = center + heading * Vector3(side * 0.21, -0.31, -0.69 + side * 0.13)
		if p.state == "air":
			var rise = air.rise
			var fall = air.fall
			var landing = air.landing
			var fall_fold = fall * (1.0 - landing * 0.72)
			var trail = air.trail
			var drag_x = air.drag
			var bias = air.bias
			if arm:
				b = center + chest * Vector3(
					side * (0.32 + fall * 0.24 + absf(v.x) * 0.015) + drag_x * 0.8 + bias * 0.035,
					-0.30 + fall * 0.46 - rise * 0.12 + side * bias * 0.055 + landing * 0.08,
					-0.155 + trail + rise * 0.22 - fall * 0.10 - landing * 0.14 - side * bias * 0.045
				)
			else:
				b = center + lower * Vector3(
					side * (0.153 + fall_fold * 0.085 + landing * 0.06) + drag_x * 0.6 + bias * side * 0.02,
					-0.84 + fall_fold * 0.34 + rise * 0.10 + side * bias * 0.05,
					trail * 0.8 + rise * 0.10 - fall_fold * 0.22 - landing * 0.08 - side * bias * 0.05
				)
			var tuck = air.tuck
			if tuck > 0.01:
				var fold = center + (chest if arm else lower) * Vector3(
					side * (0.22 if arm else 0.145) + bias * 0.02,
					(0.06 if arm else -0.31) + side * bias * 0.03,
					-0.40 if arm else -0.20
				)
				b = b.lerp(fold, clampf(tuck * 0.92, 0.0, 0.95))
		if vaulting:
			var vp = p.vault
			if arm:
				var free = vp.kind in ["speed","lazy","safety","palm","thief","rail","reverse"] and i != vp.arm_index
				var balance_arm = center + chest * Vector3(
					side * (0.54 if free else 0.33),
					0.10 if free else -0.02,
					0.06 if free else -0.22
				)
				if free:
					b = balance_arm
				else:
					b = balance_arm.lerp(vp.hand_points[i], clampf(vp.hand_weight, 0.0, 1.0))
				pole = chest * Vector3(side * 0.62, -0.95, 0.18)
			else:
				var down = center + lower * Vector3(side * 0.153, -0.80, 0.0)
				if vp.kind in ["safety","gate","pop"] and i - 2 != vp.arm_index:
					b = down.lerp(vp.hand_points[1 - vp.arm_index] + Vector3.UP * 0.085, vp.hand_weight)
				elif vp.kind in ["lazy","thief","rail","palm"]:
					b = down.lerp(center + lower * Vector3(-vp.roll_side * 0.38, -0.23, -0.55), vp.extend)
				elif vp.kind == "speed":
					var swing = center + lower * Vector3(-vp.roll_side * 0.36 + side * 0.08, -0.28, -0.12)
					b = down.lerp(swing, clampf(vp.tuck / 0.62, 0.0, 1.0))
				else:
					var folded = center + lower * Vector3(side * 0.15, 0.0, -0.22)
					var extended = center + lower * Vector3(side * 0.16, -0.36, -0.60)
					b = down.lerp(folded, clampf(vp.tuck, 0.0, 1.0))
					b = b.lerp(extended, clampf(vp.extend, 0.0, 1.0))
				pole = lower * Vector3(side * 0.22, 0, -1)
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
			elif p.grip.mantle > 0:
				if i == 3:
					var high = p.grip.mantle_rim - p.grip.normal * 0.18 + heading.x * 0.12
					high.y = p.grip.lip + 0.09
					var high_t = smoothstep(0.06, 0.50, mantle_progress)
					var high_from = feet.wall[1] if feet.wall[1] != null else high
					b = high_from.lerp(high, high_t)
					b += p.grip.normal * sin(PI * clampf(mantle_progress / 0.5, 0.0, 1.0)) * 0.10
				elif mantle_progress < 0.58:
					b = feet.foothold(p, 0, a, heading, dt)
				else:
					var low = p.grip.mantle_rim - p.grip.normal * 0.30 - heading.x * 0.13
					low.y = p.grip.lip + 0.09
					var low_t = smoothstep(0.58, 0.92, mantle_progress)
					var low_from = feet.wall[0] if feet.wall[0] != null else low
					b = low_from.lerp(low, low_t)
					b += p.grip.normal * sin(PI * clampf((mantle_progress - 0.58) / 0.34, 0.0, 1.0)) * 0.09
				pole = heading * Vector3(side * 0.78, 0, -1)
			else:
				b = feet.foothold(p, i - 2, a, heading, dt)
				pole = heading * Vector3(side * 0.78, 0, -1)
		if arm:
			if p.grip.points[i] != null or p.held or hanging or p.previous & (C.LEFT << i):
				feet.blend[i] = 0.0
			if sway.length() > 0.08 and p.state in ["run", "idle"]:
				b = b.lerp(a + basis * Vector3(side * 0.79, 0.17, -0.22), minf(1, sway.length() * 1.7))
			if p.grip.points[i] != null:
				b = p.grip.visual[i]
				b += heading.x * sin(feet.clock*47+i)*0.014*smoothstep(0.58,1,p.grip.fatigue[i].length())
			elif p.held:
				if p.hand_mode==0 or side==p.hand_mode:
					b = p.held.to_global(p.hold_offset)+heading*Vector3(side*0.27 if p.hand_mode==0 else 0,0,0.2)
			elif p.tied or p.carrying:
				b = center + basis * Vector3(side * 0.297, 0.21, -0.706)
			elif p.previous & (C.LEFT << i) and not p.previous & C.RELEASE:
				var angle = clampf(p.aim * 1.3 + 0.52, -0.8, 1.36)
				b = a + heading * Vector3(side * 0.028, sin(angle) * 0.875, -cos(angle) * 0.875)
			elif not hanging and p.state != "pull":
				b = feet.brace(p, a, b, i, dt)
		if arm:
			if release_left[i] > 0.0:
				release_left[i] = maxf(0.0, release_left[i] - dt)
				var release_t = 1.0 - release_left[i] / 0.16
				b = release_from[i].lerp(b, smoothstep(0.0, 1.0, release_t))
			if p.grip.points[i] != null and p.grip.loads[i] > 0.0:
				var loading = clampf(p.grip.loads[i] / p.cfg.gravity, 0.0, 2.4)
				a += (b - a).normalized() * loading * 0.024
			a += (b - a).limit_length(0.86) * 0.07
		if p.posture>=2 and not hanging:
			var phase = feet.clock*clampf(speed*5,0,9)+PI*(i%2+int(not arm))
			var gait = clampf(speed,0,1)
			var offset = -0.58 if arm else (0.29 if p.posture==2 else 0.75)
			b = p.position+heading*Vector3(side*0.255,0.095+maxf(0,sin(phase))*gait*0.13,offset+cos(phase)*gait*0.27)
			pole = heading*Vector3(side*0.64,-0.3,0.5 if arm else -0.6)
		if acro>0:
			var extension = basis*Vector3(side*0.34,0.78 if arm else -0.78,0)
			b = b.lerp(a+extension,smoothstep(0,0.18,acro)*(1-smoothstep(0.82,1,acro)))
			if arm and absf(acro-0.5+side*p.motion.cart_side*0.055)<0.1:
				b.y = p.position.y+0.07
		if p.state == "swim":
			var stroke = feet.clock*5.2+i*PI
			b = a+heading*Vector3(side*0.16,sin(stroke)*0.45,cos(stroke)*0.72) if arm else a+heading*Vector3(side*0.1,sin(stroke)*0.25,0.78)
		if preparing and arm and not p.held and not hanging:
			b += heading.z * 0.26
		if bar and p.buttons & C.TUCK and not arm:
			b = center + heading * Vector3(side * 0.16, -0.12, -0.68)
		if p.motion.wall_running:
			var contact_side = signf(p.get_wall_normal().dot(heading.x))
			if side * contact_side < 0:
				b += heading.x * side * 0.22 + Vector3.UP * (0.17 if arm else 0.32)
		if falling and arm:
			b = b.lerp(center + chest * Vector3(side * 0.25, 0.44, -0.32), clampf(p.tumble * 3, 0, 1))
		if shoulder_roll > 0:
			b = b.lerp(center + chest * Vector3(side * 0.19, 0.32 if arm else -0.23, -0.28), sin(PI * shoulder_roll))
		if arm and (p.grip.points[i]!=null or vaulting):
			a += (b-a).normalized()*smoothstep(0.63,0.96,a.distance_to(b))*0.065
		if not arm and feet.placement[i-2]==2 and hanging:
			pole += heading.x*side*0.58
		body.target(i, a, b, pole)
	body.step(p, dt)
	var x = body.pos
	basis = physical_frame(x[6] - x[3], x[1] - x[0], basis)
	lower = physical_frame(x[12] - x[9], lower.y, lower)
	var neck = physical_frame(basis.x, x[2] - x[1], basis)
	align(suit.jacket, x[0], x[1], basis.z)
	suit.animate(p,dt,body.spine)
	suit.kit.rotation.x = clampf(angular.x * 0.03 + kit_swing.x, -0.32, 0.32)
	suit.kit.rotation.z = clampf(angular.z * 0.03 + kit_swing.y, -0.28, 0.28)
	for strap in suit.straps:
		strap.rotation.x = lerpf(strap.rotation.x,clampf(v.z*0.095+kit_swing.x*2,-1.2,0.7),1-exp(-dt*12))
		strap.rotation.z = lerpf(strap.rotation.z,clampf(kit_swing.y*2+v.x*0.08,-0.72,0.72),1-exp(-dt*9))
	suit.pelvis.global_transform = Transform3D(lower, x[0])
	var head_pitch = clampf(p.aim * 0.52 - lean.x * 0.42, -0.66, 0.56)
	suit.head.global_transform = Transform3D(
		neck * Basis.from_euler(Vector3(head_pitch + head_lag.x, 0, head_lag.y)), x[2]
	)
	for i in 4:
		var k = body.ROOTS[i]
		if i < 2:
			suit.shoulders[i].global_position = x[k]
		G.span(suit.limbs[i][0], x[k], x[k + 1])
		G.span(suit.limbs[i][1], x[k + 1], x[k + 2])
		suit.joints[i].global_position = x[k + 1]
		var orientation = basis if i < 2 else lower
		if i < 2:
			orientation = physical_frame(basis.x, x[k + 1] - x[k + 2], basis)
		elif feet.wall[i - 2] != null:
			orientation = heading * Basis(Vector3.RIGHT, [0.55,-0.68,1.08][feet.placement[i-2]])
		if i >= 2 and feet.grounded:
			orientation = (
				physical_frame(heading.x, feet.normals[i - 2], heading)
				* Basis(Vector3.RIGHT, feet.rolls[i - 2])
			)
		var end = x[k + 2]
		if i >= 2 and feet.anchors[i - 2] != null:
			# Rotate around the loaded edge of the sole, keeping the toe above the deck.
			var roll_angle = feet.rolls[i - 2]
			var edge = 0.205 if roll_angle < 0 else 0.10
			var rise = edge * absf(sin(roll_angle)) - 0.087 * (1 - cos(roll_angle))
			end += feet.normals[i - 2] * maxf(0, rise - 0.015)
		if i<2:
			var clench = p.grip.points[i]!=null or (p.held and p.hand_mode in [0,i*2-1]) or vaulting
			for digit in suit.fingers[i]:
				digit.rotation.x = lerpf(digit.rotation.x,-1.62 if clench else -0.18,1-exp(-20*dt))
		else:
			suit.soles[i-2].rotation.x = -feet.rolls[i-2]*0.55
		suit.ends[i].global_transform = Transform3D(orientation, end)
