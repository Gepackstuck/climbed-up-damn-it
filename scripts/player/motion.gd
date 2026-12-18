extends RefCounted

const C = preload("res://scripts/player/controls.gd")
var coyote := 0.0
var buffer := 0.0
var wall_delay := 0.0
var angular := 0.0
var last_wall := Vector3.ZERO


func update(p, dt, wish, buttons, pressed, forward):
	var cfg = p.cfg
	wall_delay -= dt
	buffer = cfg.grace if pressed & C.JUMP else buffer - dt
	coyote = cfg.grace if p.is_on_floor() else coyote - dt
	if p.is_on_floor():
		last_wall = Vector3.ZERO
	var holding = p.grip.update(p, dt, buttons, wish, forward)
	var wall = (
		p.grip.normal if holding else (p.get_wall_normal() if p.is_on_wall() else Vector3.ZERO)
	)
	if holding and buffer > 0 and p.is_on_floor():
		# Jump up with raised arms, then catch the wall near the apex.
		p.grip.clear(0.30)
		p.velocity = Vector3.UP * cfg.jump + wish * 1.6
		buffer = 0
		coyote = 0
		return
	if holding:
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
		angular = move_toward(angular, cfg.spin * (1 if wish.dot(forward) < -0.25 else -1), dt * 38)
		p.roll = wrapf(p.roll + angular * dt, -PI, PI)
	else:
		angular = move_toward(angular, 0, dt * 35)
		p.roll = move_toward(p.roll, 0, dt * 11)
