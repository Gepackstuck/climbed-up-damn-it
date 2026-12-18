extends RefCounted

const C = preload("res://scripts/player/controls.gd")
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
		var tangent = p.velocity.slide(p.grip.axis) if holding else last_tangent
		release_grace = 0
		var heading = wish.normalized() if wish.length() > 0.16 else forward
		var carry = clampf(tangent.dot(heading) * 0.38, 0, 2.4)
		var horizontal = Vector3(tangent.x, 0, tangent.z)
		p.velocity = (horizontal + heading * (cfg.launch + carry)).limit_length(13.5)
		p.velocity.y = cfg.launch_lift + clampf(tangent.y * 0.7, -1.7, 3.8)
		flight = 0.66
		launches += 1
		p.launched.emit()
		p.grip.clear(0.30)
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
		p.velocity = wall * cfg.wall_push + Vector3.UP * cfg.jump
		last_wall = wall
		wall_delay = 0.32
		buffer = 0
		return
	if holding:
		return
	var v = Vector3(p.velocity.x, 0, p.velocity.z)
	var speed = cfg.walk if buttons & C.WALK else cfg.run
	var rate = cfg.accel if wish.length_squared() > 0 else cfg.brake
	if not p.is_on_floor():
		rate *= cfg.air_control if wish.length_squared() > 0 else 0.14
	if flight > 0 and wish.dot(v) > 0:
		v = v.move_toward(wish.normalized() * maxf(speed, v.length()), dt * rate)
	else:
		v = v.move_toward(wish * speed, dt * rate)
	if buttons & (C.LEFT | C.RIGHT):
		p.facing = lerp_angle(p.facing, atan2(-forward.x, -forward.z), minf(1, dt * 18))
	elif wish.length() > 0.12:
		p.facing = lerp_angle(p.facing, atan2(-wish.x, -wish.z), minf(1, dt * 13))
	p.velocity = v + Vector3.UP * maxf(-36, p.velocity.y - dt * cfg.gravity)
	if buffer > 0 and coyote > 0:
		p.velocity.y = cfg.jump + v.length() * 0.09
		buffer = 0
		coyote = 0
	if buttons & C.TUCK and not p.is_on_floor():
		angular = move_toward(angular, cfg.spin * (1 if wish.dot(forward) < -0.25 else -1), dt * 44)
		rotation_travel += angular * dt
		if absf(rotation_travel) >= TAU - 0.18:
			flips += 1
			rotation_travel -= signf(rotation_travel) * TAU
	else:
		angular += dt * clampf(-p.roll * 108 - angular * 15, -110, 110)
	p.roll = wrapf(p.roll + angular * dt, -PI, PI)
