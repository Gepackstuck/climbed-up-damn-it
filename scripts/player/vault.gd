extends RefCounted

const C = preload("res://scripts/player/controls.gd")
var active := false
var retrigger := 0.0
var kind := "kong"
var progress := 0.0
var duration := 0.6
var start = Vector3.ZERO
var finish = Vector3.ZERO
var direction = Vector3.ZERO
var speed := 4.5
var top_y := 0.0
var floor_y := 0.0
var edge_size := 0.4
var roll_side := 1
var arm_index := 1
var hand_points = [Vector3.ZERO, Vector3.ZERO]
var spin := 0.0
var contact = null
var pose_pitch := 0.0
var pose_roll := 0.0
var tuck := 0.0
var extend := 0.0
var hand_weight := 0.0
var center_drop := 0.0
var close_start := false
var takeoff := 0.3
var descent := 0.75
var previous_y := 0.0


func ray(p, from, to):
	return p.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, 1, [p.get_rid()])
	)


func try_start(p, buffered, wish, forward):
	if active or retrigger > 0.0 or p.tumble > 0.0 or p.grip.count() > 0 or p.held:
		return false
	if p.motion.slide_time > 0.0 or not p.is_on_floor():
		return false
	var horizontal = Vector3(p.velocity.x, 0.0, p.velocity.z)
	var hspeed = horizontal.length()
	var stalled = hspeed < 2.1 or (not buffered and hspeed < 3.2)
	if stalled:
		if not p.is_on_wall() or wish.length()<0.8 or wish.dot(p.get_wall_normal())>-0.76:
			return false
		horizontal = wish.normalized()*2.5
		hspeed = 2.5
	var dir = horizontal / hspeed
	if wish.length() > 0.35 and wish.normalized().dot(dir) < -0.05:
		return false
	var face = {}
	var reach = 1.45 if buffered else 1.2
	for height in [0.35, 0.58, 0.82, 1.05]:
		var from = p.position + dir * 0.12 + Vector3.UP * height
		var hit = ray(p, from, from + dir * reach)
		if hit.is_empty():
			continue
		var body = hit.collider
		if not body is StaticBody3D or body.is_in_group("sweeper") or body.is_in_group("bar"):
			continue
		if hit.normal.dot(-dir) < 0.62 or absf(hit.normal.y) > 0.4:
			continue
		face = hit
		break
	if face.is_empty():
		return false
	if stalled and not face.collider.has_meta("vault_kind"):
		return false
	var face_point = face.position
	var face_dist = (face_point - p.position).dot(dir)
	if face_dist < 0.2 or face_dist > reach:
		return false
	var top_probe = Vector3(face_point.x, p.position.y + 1.9, face_point.z) + dir * 0.17
	var top_hit = ray(p, top_probe, top_probe - Vector3.UP * 2.2)
	if top_hit.is_empty() or top_hit.collider != face.collider or top_hit.normal.y < 0.85:
		return false
	var top = top_hit.position.y
	var height = top - p.position.y
	if height < 0.46 or height > 1.22:
		return false
	var shin = ray(p, p.position + Vector3.UP * 0.16, face_point + Vector3.UP * (p.position.y + 0.16 - face_point.y) + dir * 0.04)
	if shin and shin.collider != face.collider:
		return false
	var sample_step = 0.14
	var last_on = 0.0
	var edge = -1.0
	var long_box = face.collider.get_meta("vault_kind","") in ["double","dive"] or p.buttons & C.FOOT_L
	for k in (16 if long_box else 7):
		var off = 0.18 + k * sample_step
		var sample = Vector3(face_point.x, top + 0.18, face_point.z) + dir * off
		var down = ray(p, sample, sample - Vector3.UP * 0.4)
		if (
			not down.is_empty()
			and down.collider == face.collider
			and down.normal.y > 0.85
			and absf(down.position.y - top) < 0.05
		):
			last_on = off
		else:
			edge = (last_on + off) * 0.5 if k > 0 else off * 0.5
			break
	if edge < 0.12 or edge > (2.18 if long_box else 1.05):
		return false
	var ahead = face_point + dir * (edge + 0.1)
	ahead.y = p.position.y + 0.38
	var tight = ray(p, ahead, ahead + dir * 1.55)
	var landing_forward = face_dist + edge + (0.60 if tight else 1.18)
	var end_a = p.position + dir * landing_forward
	var down_a = ray(
		p, Vector3(end_a.x, top + 0.35, end_a.z), Vector3(end_a.x, p.position.y - 1.55, end_a.z)
	)
	if down_a.is_empty() or down_a.normal.y < 0.82:
		return false
	var ground = down_a.position.y
	if ground > top - 0.25 or ground < p.position.y - 1.55:
		return false
	var end_b = end_a + dir * (0.32 if tight else 0.42)
	var down_b = ray(
		p, Vector3(end_b.x, top + 0.35, end_b.z), Vector3(end_b.x, ground - 0.5, end_b.z)
	)
	if down_b.is_empty() or absf(down_b.position.y - ground) > 0.25:
		return false
	var right = dir.cross(Vector3.UP).normalized()
	var chosen = "kong"
	if face.collider.has_meta("vault_kind"):
		chosen = str(face.collider.get_meta("vault_kind"))
	elif height >= 0.82 or edge >= 0.42:
		chosen = "kong"
	elif edge <= 0.32 and height <= 0.80:
		chosen = "speed"
	else:
		chosen = "dash"
	if buffered and p.previous & C.TUCK and not face.collider.has_meta("vault_kind"):
		chosen = "dash"
	if not face.collider.has_meta("vault_kind") and not (buffered and p.previous & C.TUCK):
		if hspeed < 3.6:
			chosen = "safety"
		elif absf(face.normal.dot(right)) > 0.42:
			chosen = "lazy"
	if not face.collider.has_meta("vault_kind"):
		if p.buttons & C.FOOT_L:
			chosen = "double" if edge>1.3 else ("pop" if height>1 else "reverse")
		elif p.buttons & C.FOOT_R:
			chosen = "turn" if p.buttons & C.PULL else ("thief" if absf(face.normal.dot(right))>0.3 else "palm")
	kind = "safety" if stalled else chosen
	contact = face.collider
	spin = 0
	direction = dir
	edge_size = edge
	top_y = top
	floor_y = ground
	start = p.position
	finish = Vector3(end_a.x, ground, end_a.z)
	speed = clampf(hspeed * 1.03, 3.0, 7.4)
	close_start = face_dist < 0.68
	takeoff = 0.3 if close_start else maxf(0.08, (face_dist - 0.31) / landing_forward)
	descent = minf(0.94, (face_dist + edge + 0.24) / landing_forward)
	if kind == "safety":
		speed *= 0.76

	duration = clampf(landing_forward / speed, 0.34, 0.92)
	progress = 0.0
	previous_y = start.y
	roll_side = 1
	var lateral = face.normal.dot(right)*hspeed + wish.dot(right)
	if absf(lateral) > 0.35:
		roll_side = 1 if lateral > 0.0 else -1
	arm_index = 1 if roll_side > 0 else 0
	var hand_center = Vector3(face_point.x, top + 0.035, face_point.z)
	if kind in ["kong","double","dive","pop","pass","gate","turn"]:
		hand_center += dir * minf(edge * 0.35, 0.22)
		hand_points[0] = hand_center - right * 0.20
		hand_points[1] = hand_center + right * 0.20
	elif kind == "dash":
		hand_center += dir * maxf(edge - 0.12, 0.08)
		hand_points[0] = hand_center - right * 0.18
		hand_points[1] = hand_center + right * 0.18
	else:
		hand_center += dir * minf(edge * 0.4, 0.2) + right * roll_side * 0.08
		hand_points[arm_index] = hand_center
		hand_points[1 - arm_index] = hand_center - right * roll_side * 0.35
	active = true
	retrigger = 0.05
	p.facing = atan2(-dir.x, -dir.z)
	p.velocity = dir * speed
	p.launched.emit()
	return true


var lateral_speed = 0.0
var drift = 0.0
var planted = false


func update(p, dt, wish = Vector3.ZERO):
	if not active:
		return
	if progress==0:
		drift = 0
		lateral_speed = 0
		planted = false
	var side = direction.cross(Vector3.UP)
	if p.pressed & C.RELEASE or not is_instance_valid(contact) or not contact.collision_layer:
		active = false
		retrigger = 0.34
		p.velocity += p.force*dt
		return
	lateral_speed = move_toward(lateral_speed,wish.dot(side)*1.6,dt*7)+p.force.dot(side)*dt
	drift = clampf(drift+lateral_speed*dt,-0.52,0.52)
	progress = minf(1.0, progress + dt / maxf(duration, 0.05))
	var t = progress
	var pulse = sin(PI * clampf(t, 0.0, 1.0))
	var travel = t
	if close_start and t < descent:
		travel = descent * maxf(0, t - takeoff) / (descent - takeoff)
	var pos = start.lerp(finish, travel)+side*drift
	var crest = top_y + 0.04
	if t < takeoff:
		pos.y = lerpf(start.y, crest, sin(PI * 0.5 * t / takeoff))
	elif t > descent:
		pos.y = lerpf(crest, finish.y, 1 - cos(PI * 0.5 * (t - descent) / (1 - descent)))
	else:
		pos.y = crest + 0.095 * sin(PI * (t - takeoff) / (descent - takeoff))
	var vertical = (pos.y - previous_y) / maxf(dt, 0.001)
	previous_y = pos.y
	if not p.traverse(pos, dt) or p.force.length() > 25:
		active = false
		retrigger = 0.32
		p.velocity += p.force * dt
		return
	p.velocity = direction * speed + Vector3.UP * clampf(vertical, -8.0, 8.0)+side*lateral_speed
	if not planted and t>=takeoff:
		planted = true
		var supports = 0
		for i in 2:
			var point = hand_points[i]+side*drift
			var hit = p.grip.ray(p,point+Vector3.UP*0.28,point-Vector3.UP*0.32)
			if hit and hit.normal.y>0.45:
				hand_points[i] = hit.position+hit.normal*0.035
				supports += 1
				if hit.collider is RigidBody3D:
					hit.collider.apply_impulse((direction*0.22+Vector3.DOWN)*p.cfg.body_mass*0.75,hit.position-hit.collider.global_position)
		if not supports:
			active = false
			retrigger = 0.35
			p.velocity *= 0.58
			p.balance.sink_speed += 1.2
			return
	if kind in ["kong","double","dive","pop","pass","gate","turn"]:
		pose_pitch = -1.15 * pulse
		pose_roll = 0.0
		tuck = smoothstep(0.10, 0.25, t) * (1.0 - smoothstep(0.62, 0.86, t))
		extend = 0.0
		hand_weight = smoothstep(0.05, 0.18, t) * (1.0 - smoothstep(0.54, 0.70, t))
		center_drop = 0.66 * pulse
	elif kind == "dash":
		pose_pitch = 0.78 * pulse
		pose_roll = 0.0
		tuck = 0.0
		extend = smoothstep(0.08, 0.24, t) * (1.0 - smoothstep(0.72, 0.94, t))
		hand_weight = smoothstep(0.14, 0.28, t) * (1.0 - smoothstep(0.62, 0.78, t))
		center_drop = 0.58 * pulse
	else:
		pose_pitch = -0.52 * pulse
		pose_roll = -roll_side * 1.05 * pulse
		tuck = 0.62 * smoothstep(0.10, 0.25, t) * (1.0 - smoothstep(0.64, 0.88, t))
		extend = 0.0
		hand_weight = smoothstep(0.05, 0.18, t) * (1.0 - smoothstep(0.54, 0.70, t))
		center_drop = 0.52 * pulse
	match kind:
		"double":
			var second = smoothstep(0.39,0.59,t)
			var center = start + direction * (start.distance_to(finish)*takeoff+0.36+edge_size*0.68*second)
			center.y = top_y + 0.035
			for i in 2:
				hand_points[i] = center + direction.cross(Vector3.UP)*(i*2-1)*0.20
			hand_weight = sin(PI*clampf((t-0.1)*1.25,0,1)*2)
			hand_weight = absf(hand_weight)
			pose_pitch *= 0.62+0.38*hand_weight
		"dive":
			pose_pitch = -1.42*pulse
			tuck = smoothstep(0.31,0.6,t)*(1-smoothstep(0.72,0.96,t))
		"reverse","palm","turn":
			spin = smoothstep(0.08,0.95,t)*roll_side*(PI if kind=="turn" else TAU)
			pose_roll *= 1.34 if kind=="palm" else 0.46
		"thief":
			arm_index = 0 if t < 0.5 else 1
			extend = pulse
			pose_pitch = 0.48*pulse
		"gate":
			pose_pitch *= 0.56
			pose_roll = pulse*0.76
		"pop","pass":
			center_drop *= 0.48 if kind=="pop" else 0.24
			pose_pitch *= 0.75
		"rail":
			extend = pulse
			pose_roll *= 0.6
	if kind == "safety":
		pose_roll *= 0.38
		center_drop *= 0.7
	elif kind == "lazy":
		pose_pitch = 0.32 * pulse
		extend = pulse
	if t >= 1.0:
		active = false
		pose_pitch = 0.0
		pose_roll = 0.0
		tuck = 0.0
		extend = 0.0
		hand_weight = 0.0
		center_drop = 0.0
		p.velocity = direction * speed + Vector3.DOWN * 0.8
		if kind == "turn":
			p.facing += PI
			p.velocity = -direction * 0.55
			if p.buttons & (C.LEFT | C.RIGHT):
				for i in 2:
					if p.buttons & (C.LEFT << i):
						var point = finish - direction * (finish.distance_to(start)*(1-descent)+0.24)
						point.y = top_y
						point += direction.cross(Vector3.UP)*(1-2*i)*0.21
						p.grip.attach(i,contact,point,direction,false)
		p.balance.sink_speed = maxf(p.balance.sink_speed, 0.55 + (top_y - finish.y) * 0.35)
		p.balance.landing = maxf(p.balance.landing, 0.3)
		p.landed.emit(4.8 + (top_y - finish.y))


func snapshot():
	if not active:
		return []
	return [kind,pose_pitch,pose_roll,tuck,extend,hand_weight,center_drop,arm_index,roll_side,hand_points,spin]


func restore(data):
	active = not data.is_empty()
	if active:
		kind = data[0]
		pose_pitch = data[1]
		pose_roll = data[2]
		tuck = data[3]
		extend = data[4]
		hand_weight = data[5]
		center_drop = data[6]
		arm_index = data[7]
		roll_side = data[8]
		hand_points = data[9]
		spin = data[10]
