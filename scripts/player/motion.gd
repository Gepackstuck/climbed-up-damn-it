extends RefCounted

const C = preload("res://scripts/player/controls.gd")
const TRACTION = {"frost":0.69, "concrete":1.0, "wood":0.88, "metal":0.76, "wet":0.43, "ice":0.12, "snow":0.63, "gravel":0.72}
var surface = "concrete"
var fall_side = 1
var handstand = 0.0
var cart_side = 0.0
var bank = 0.0
var twist = 0.0
var roll_time = 0.0
var wall_time = 0.0
var wall_running = false
var slide_time := 0.0
var drive := Vector3.ZERO
var yaw_speed := 0.0
var coyote := 0.0
var buffer := 0.0
var wall_delay := 0.0
var angular := 0.0
var flight := 0.0
var rotation_travel := 0.0
var flips := 0
var launches := 0
var release_grace := 0.0
var last_tangent := Vector3.ZERO
var last_wall := Vector3.ZERO


func update(p, dt, wish, buttons, pressed, forward):
	var cfg = p.cfg
	wall_delay -= dt
	roll_time = maxf(0, roll_time - dt)
	wall_running = false
	if p.is_on_floor():
		wall_time = 0.52
		surface = "concrete"
		for i in p.get_slide_collision_count():
			var contact = p.get_slide_collision(i)
			if contact.get_normal().y > 0.65:
				var obj = contact.get_collider()
				surface = obj.get_meta("surface", "frost" if obj.is_in_group("slippery") else "concrete")
				break
	flight -= dt
	buffer = cfg.grace if pressed & C.JUMP else buffer - dt
	coyote = cfg.grace if p.is_on_floor() else coyote - dt
	if p.is_on_floor():
		last_wall = Vector3.ZERO
		flight = 0
		rotation_travel = 0
	var was_swinging = p.grip.on_bar
	if was_swinging:
		last_tangent = p.velocity.slide(p.grip.axis)
	release_grace -= dt
	var holding = p.grip.update(p, dt, buttons, wish, forward)
	var wall = (
		p.grip.normal if holding else (p.get_wall_normal() if p.is_on_wall() else Vector3.ZERO)
	)
	if was_swinging and not holding and p.tumble <= 0:
		release_grace = cfg.grace
	if p.is_on_floor():
		release_grace = 0
	if (p.grip.on_bar or (not holding and release_grace > 0)) and (buffer > 0 or pressed & C.PUSH):
		var underbar = holding and buttons & C.TUCK
		var tangent = p.velocity.slide(p.grip.axis) if holding else last_tangent
		release_grace = 0
		var heading = wish.normalized() if wish.length() > 0.16 else forward
		var carry = clampf(tangent.dot(heading) * 0.38, 0, 2.4)
		var horizontal = Vector3(tangent.x, 0, tangent.z)
		p.velocity = (horizontal + heading * (cfg.launch + carry)).limit_length(13.5)
		p.velocity.y = cfg.launch_lift + clampf(tangent.y * 0.7, -1.7, 3.8)
		if underbar:
			p.velocity.y = clampf(tangent.y + 1.2, 0.6, 3.2)
			slide_time = 0.3
		flight = 0.66
		launches += 1
		p.leap = 2
		p.launched.emit()
		p.grip.clear(0.30)
		buffer = 0
		coyote = 0
		return
	if holding and not p.grip.on_bar and buffer > 0 and buttons & C.PULL and not p.is_on_floor():
		var jump_dir = wish.slide(wall).limit_length(1)
		p.velocity = jump_dir * 4.4 + Vector3.UP * (5.4 + p.grip.climb_drive * 0.12) - wall * 0.45
		p.grip.clear(0.26)
		p.leap = 3
		buffer = 0
		coyote = 0
		return
	if holding and buffer > 0 and p.is_on_floor():
		# Jump up with raised arms, then catch the wall near the apex.
		p.grip.clear(0.30)
		p.velocity = Vector3.UP * cfg.jump + wish * 1.6
		buffer = 0
		coyote = 0
		return
	if holding:
		drive = Vector3.ZERO
		yaw_speed = 0
		release_grace = 0
		angular = 0
		p.roll = 0
		coyote = 0
	if (
		(buffer > 0 or pressed & C.PUSH)
		and wall.length_squared() > 0.5
		and wall_delay <= 0
		and (holding or not p.is_on_floor())
		and wall.dot(last_wall) < 0.95
	):
		p.grip.clear(0.32)
		p.velocity = p.velocity.slide(wall).slide(Vector3.UP) * 0.8 + wall * cfg.wall_push + Vector3.UP * cfg.jump
		p.leap = 3
		last_wall = wall
		wall_delay = 0.32
		buffer = 0
		return
	if holding:
		return
	if not p.posture and p.vault.try_start(p, buffer > 0, wish, forward):
		buffer = 0
		coyote = 0
		return
	handstand = maxf(0,handstand-dt)
	if p.is_on_floor() and pressed & C.TUCK and buttons & C.WALK and not p.held and wish.length()>0.55:
		handstand = 0.72
		cart_side = signf(wish.dot(forward.cross(Vector3.UP))) if absf(wish.dot(forward))<0.7 else 0.0
	if handstand>0 and p.is_on_floor():
		p.velocity = (wish*3.4 if wish.length()>0.3 else forward*2.7)+Vector3.DOWN*0.4
		p.facing = atan2(-forward.x,-forward.z)
		drive = Vector3.ZERO
		buffer = 0
		return
	var v = p.velocity.slide(Vector3.UP)
	var grounded = p.is_on_floor()
	var speed = cfg.walk if buttons & C.WALK else cfg.run
	if p.posture:
		speed = [0,2.1,1.8,1.05][p.posture]
		buffer = 0
		slide_time = 0
	elif grounded and buttons & C.PULL and not buttons & (C.LEFT | C.RIGHT | C.WALK) and not p.held:
		speed = cfg.sprint if wish.dot(forward)>0.55 else cfg.run
	var load_ratio = cfg.body_mass / (cfg.body_mass + (p.held.mass if p.held else 0.0))
	var traction = TRACTION.get(surface, 1.0)
	if grounded and surface in ["snow", "gravel"]:
		speed *= 0.76 if surface == "snow" else 0.9
	var target = wish * speed * load_ratio
	var rate = cfg.accel if wish.length_squared() > 0 else cfg.brake
	slide_time = maxf(0, slide_time - dt)
	if grounded and not holding and pressed & C.TUCK and v.length() > 3.8:
		slide_time = 0.52
	if grounded and slide_time > 0 and buffer <= 0 and v.length() > 0.8:
		drive = Vector3.ZERO
		v = v.move_toward(Vector3.ZERO, dt * 5.2 * traction)
		v += wish.slide(v.normalized()) * dt * 4
	elif grounded:
		var floor_normal = p.get_floor_normal()
		var downhill = Vector3.DOWN.slide(floor_normal) * cfg.gravity
		var grip_factor = clampf((floor_normal.y - 0.68) * 4, 0.24, 1)
		grip_factor *= traction
		var lateral = absf(v.normalized().cross(wish).y)
		rate *= 1 - 0.26 * lateral * smoothstep(3, 6, v.length())
		var grade = downhill.slide(Vector3.UP)
		if grade.length_squared() > 0.01:
			target += grade * 0.15
		var desired = ((target - v) / dt).limit_length(rate * grip_factor * load_ratio)
		# Build traction over the first part of a stride. Release it at target speed.
		drive = drive.move_toward(desired, cfg.traction_rise * dt * (3.0 if v.length() < 1.8 else 1.0))
		var change = drive * dt
		if change.dot(target - v) >= (target - v).length_squared():
			change = target - v
			drive = Vector3.ZERO
		v += change + downhill.slide(Vector3.UP) * dt * (1 - grip_factor)
	else:
		drive = Vector3.ZERO
		if wish.length_squared() > 0.0001:
			if flight > 0 and wish.dot(v) > 0:
				target = wish.normalized() * maxf(speed, v.length())
			var steering = cfg.air_control
			if wish.dot(v) < 0 or v.length() < 3.8:
				steering = 0.65 if flight > 0 or v.length() < 3.8 else 0.56
			v = v.move_toward(target, dt * rate * steering)
	var heading = forward if buttons & (C.LEFT | C.RIGHT) else wish
	if p.posture or buttons & C.WALK:
		heading = forward
	elif not buttons & (C.LEFT | C.RIGHT) and v.length() > 1:
		heading = v.normalized() + wish * 0.65
	if heading.length() > 0.1:
		var angle = angle_difference(p.facing, atan2(-heading.x, -heading.z))
		yaw_speed = move_toward(yaw_speed, clampf(angle * 11, -cfg.turn_rate, cfg.turn_rate), dt * 62)
		p.facing += yaw_speed * dt
	else:
		yaw_speed = 0
	p.velocity = v + Vector3.UP * maxf(-36, p.velocity.y - dt * cfg.gravity)
	if not grounded and not holding and wall.length_squared() > 0.5 and buttons & C.PULL and wall_time > 0 and wall_delay <= 0 and not p.held:
		var along = wish.slide(wall)
		if along.length() > 0.55 or wish.dot(wall) < -0.75:
			wall_running = true
			wall_time -= dt
			p.velocity = along.normalized() * minf(6, maxf(3.2, v.length())) - wall * 1.2
			p.velocity.y = wall_time * 7.5 if along.length() < 0.55 else -0.75
			if buttons & C.FOOT_L or buttons & C.FOOT_R:
				var push_side = wall.cross(Vector3.UP)*(1 if buttons & C.FOOT_R else -1)
				p.velocity += push_side*2.5
	if not grounded and wall.length_squared()>0.5 and buttons & C.WALK and p.velocity.y < -2:
		p.velocity.y = move_toward(p.velocity.y,-2,dt*36)
		p.velocity -= wall*dt*14
	if buffer > 0 and coyote > 0:
		slide_time = 0
		var footing = 1.0 - 0.16 * p.balance.sway.length() - 0.07 * absf(sin(p.roll))
		p.velocity.y = (cfg.jump + v.dot(wish.normalized()) * 0.09) * footing * sqrt(load_ratio)
		if buttons & C.WALK:
			p.velocity = p.velocity.slide(Vector3.UP).limit_length(3.2) + Vector3.UP * 6.7
		p.leap = 1
		buffer = 0
		coyote = 0
	var lateral = wish.dot(forward.cross(Vector3.UP))
	var tuck = buttons & C.TUCK and not grounded and slide_time <= 0
	if tuck and absf(lateral)>0.62 and absf(p.roll)<0.4 and not buttons & C.PULL:
		bank = wrapf(bank-signf(lateral)*cfg.spin*dt,-PI,PI)
		angular = 0
	elif tuck and buttons & C.PULL:
		twist = wrapf(twist + (1 if lateral>=0 else -1)*cfg.spin*dt,-PI,PI)
	else:
		bank = lerp_angle(bank,0,1-exp(-dt*12))
		twist = lerp_angle(twist,0,1-exp(-dt*12))
	if tuck and absf(lateral)<=0.62 and not buttons & C.PULL:
		angular = move_toward(angular, cfg.spin * (1 if wish.dot(forward) < -0.25 else -1), dt * 44)
		rotation_travel += angular * dt
		if absf(rotation_travel) >= TAU - 0.18:
			flips += 1
			rotation_travel -= signf(rotation_travel) * TAU
	else:
		angular += dt * clampf(-p.roll * 108 - angular * 15, -110, 110)
	p.roll = wrapf(p.roll + angular * dt, -PI, PI)
