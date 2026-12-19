extends CharacterBody3D

const C = preload("res://scripts/player/controls.gd")
var cfg = preload("res://resources/balance.tres").duplicate()
var posture = 0
var swimming = false
var hand_mode = 0
var hold_offset = Vector3.ZERO
var grip = preload("res://scripts/player/grip.gd").new()
var motion = preload("res://scripts/player/motion.gd").new()
var vault = preload("res://scripts/player/vault.gd").new()
var facing := 0.0
var aim := 0.0
var roll := 0.0
var tumble := 0.0
var previous := 0
var pressed := 0
var incoming := Vector3.ZERO
var force := Vector3.ZERO
var held: RigidBody3D
var tied := false
var carrying := false
var state := "idle"
signal landed(speed: float)
signal launched
signal stumbled
signal footstep
var balance = preload("res://scripts/player/balance.gd").new()
var headroom = PhysicsShapeQueryParameters3D.new()
var step_lift := 0.0
var step_lag := Vector3.ZERO
var step_cooldown := 0.0
var step_active := false
var step_from := Vector3.ZERO
var step_to := Vector3.ZERO
var step_progress := 0.0
var step_duration := 0.1
var step_dir := Vector3.ZERO
var step_speed := 2.5
var air_time := 0.0
var leap := 0
var buttons := 0


func _ready():
	# Each player owns a capsule so crouching never changes another instance.
	headroom.shape = $Hull.shape.duplicate()
	headroom.collision_mask = collision_mask
	headroom.exclude = [get_rid()]
	$Hull.shape = $Hull.shape.duplicate()


func adjust_height(dt):
	var height = $Hull.shape.height
	var low = posture>0 or motion.slide_time > 0 or (tumble > 0.2 and is_on_floor())
	if not low and height >= 1.76 - 0.0001:
		headroom.shape.height = 1.76
		headroom.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.895)
		if get_world_3d().direct_space_state.intersect_shape(headroom, 1):
			motion.slide_time = dt * 2
			low = true
		else:
			return
	var target_height = [1.76,1.14,0.94,0.70][posture] if posture else (1.10 if low else 1.76)
	if target_height>height:
		var probe = headroom
		probe.shape.height = target_height
		probe.transform = Transform3D(Basis.IDENTITY,position+Vector3.UP*(target_height*0.5+0.012))
		probe.exclude = [get_rid()]
		probe.collision_mask = collision_mask
		if get_world_3d().direct_space_state.intersect_shape(probe,1):
			target_height = height
			posture = 3 if height<0.9 else (2 if height<1.06 else 1)
	height = move_toward(height,target_height,dt*5.2)
	$Hull.shape.height = height
	$Hull.position.y = height * 0.5


func respawn(at):
	posture = 0
	$Hull.shape.height = 1.76
	$Hull.position.y = 0.88
	position = at
	$Rig.reset()
	balance = preload("res://scripts/player/balance.gd").new()
	facing = 0
	previous = 0
	state = "idle"
	velocity = Vector3.ZERO
	force = Vector3.ZERO
	grip.clear(0.18)
	grip.fatigue.fill(Vector3.ZERO)
	grip.stamina = 1
	tumble = 0
	roll = 0
	step_lift = 0.0
	step_lag = Vector3.ZERO
	step_cooldown = 0.0
	step_active = false
	step_progress = 0.0
	air_time = 0.0
	leap = 0
	buttons = 0
	motion = preload("res://scripts/player/motion.gd").new()
	vault = preload("res://scripts/player/vault.gd").new()
	reset_physics_interpolation()


func try_step_up(dt):
	if not is_on_floor() or grip.count() or tumble > 0 or motion.slide_time > 0 or step_cooldown > 0:
		return
	var horizontal = Vector3(velocity.x, 0.0, velocity.z) * dt
	var distance = horizontal.length()
	if distance < 0.004:
		return
	var hit = KinematicCollision3D.new()
	if not test_move(global_transform, horizontal, hit):
		return
	if hit.get_normal().y > 0.7:
		return
	var max_step = 0.46
	var dir = horizontal / distance
	if test_move(global_transform, Vector3.UP * max_step):
		return
	var raised = global_transform.translated(Vector3.UP * max_step)
	var radius = $Hull.shape.radius
	var forward = dir * maxf(distance + 0.07, radius + 0.07)
	if test_move(raised, forward):
		return
	var ahead = raised.translated(forward)
	var down = Vector3.DOWN * (max_step + 0.12)
	var landing = KinematicCollision3D.new()
	if not test_move(ahead, down, landing):
		return
	if landing.get_normal().y < 0.72:
		return
	var target = ahead.origin + landing.get_travel()
	var rise = target.y - global_position.y
	if rise < 0.24 or rise > max_step:
		return
	var probe = target + dir * 0.22 + Vector3.UP * 0.12
	var ray = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			probe, probe + Vector3.DOWN * 0.45, collision_mask, [get_rid()]
		)
	)
	if ray.is_empty() or absf(ray.position.y - target.y) > 0.12:
		return
	step_active = true
	step_from = global_position
	step_to = target
	step_progress = 0.0
	step_dir = dir
	step_speed = maxf(Vector3(velocity.x, 0.0, velocity.z).length(), 2.4)
	var forward_length = Vector3(target.x - step_from.x, 0.0, target.z - step_from.z).length()
	step_duration = clampf(maxf(forward_length, 0.15) / step_speed, 0.06, 0.2)
	step_cooldown = 0.04
	$Rig.feet.clear_planted()


func advance_step(dt):
	step_progress = minf(1.0, step_progress + dt / maxf(step_duration, 0.01))
	var t = step_progress
	var eased = smoothstep(0.0, 1.0, t)
	var flat = Vector3(
		lerpf(step_from.x, step_to.x, t * t * t),
		0.0,
		lerpf(step_from.z, step_to.z, t * t * t)
	)
	var y = lerpf(step_from.y, step_to.y, eased) + sin(PI * t) * 0.025
	var next = flat
	next.y = y
	var delta = next - position
	if not traverse(next, dt):
		step_active = false
		step_cooldown = 0.22
		return
	velocity = step_dir * step_speed + Vector3.UP * clampf(delta.y / maxf(dt, 0.001), -4.0, 4.0)
	if step_progress >= 1.0:
		step_active = false
		velocity = step_dir * step_speed
		balance.sink_speed = maxf(balance.sink_speed, 0.55)
		$Rig.feet.clear_planted()


func traverse(target, dt):
	var displacement = target - position
	var hit = move_and_collide(displacement, false, 0.001)
	if hit and hit.get_remainder().length() > 0.008:
		velocity = (displacement / dt).slide(hit.get_normal()).limit_length(5)
		balance.sway += hit.get_normal().slide(Vector3.UP) * 0.38
		stumbled.emit()
		return false
	return true


func fall(duration):
	motion.fall_side = -1 if velocity.dot(Vector3.FORWARD.rotated(Vector3.UP, facing)) > 0 else 1
	tumble = duration
	grip.clear(minf(duration, 0.22))


func step(dt, input):
	buttons = input[2]
	posture = 0
	if is_on_floor() and not (grip.count() or held or vault.active or tumble>0):
		if buttons & C.CRAWL:
			posture = 2 if buttons & C.PULL else 3
		elif buttons & C.LOW:
			posture = 1
	aim = input[3] if input.size() > 3 else 0.0
	pressed = buttons & ~previous
	previous = buttons
	var forward = Vector3.FORWARD.rotated(Vector3.UP, input[1])
	vault.retrigger = maxf(0.0, vault.retrigger - dt)
	if step_active and force.length() > 25:
		step_active = false
		step_cooldown = 0.2
	if step_active:
		advance_step(dt)
		force = Vector3.ZERO
		step_cooldown = maxf(0.0, step_cooldown - dt)
		adjust_height(dt)
		incoming = velocity
		balance.update(self, dt, incoming)
		state = "run" if step_active else ("air" if not is_on_floor() else ("run" if velocity.length() > 0.25 else "idle"))
		air_time = 0.0
		leap = 0
		return
	if swimming and not grip.count() and not buttons & (C.LEFT | C.RIGHT):
		var vertical = float(bool(buttons & C.JUMP))-float(bool(buttons & C.TUCK))
		velocity = velocity.lerp(input[0]*3.6+Vector3.UP*(1.9+vertical*4.8),1-exp(-dt*5))
		velocity += force*dt
		force = Vector3.ZERO
		tumble = 0
		roll = lerp_angle(roll,0.0,dt*6)
		move_and_slide()
		state = "swim"
		return
	if tumble > 0 and not is_on_floor() and buttons & (C.LEFT | C.RIGHT):
		if grip.update(self, dt, buttons, input[0], forward):
			tumble = 0
	if tumble > 0:
		tumble = maxf(0, tumble - dt)
		velocity += dt * (input[0] * 4 + Vector3.DOWN * cfg.gravity)
		if is_on_floor():
			velocity = velocity.move_toward(Vector3.ZERO, dt * 12)
		if is_on_floor() and tumble > 0.22 and not $Rig.body.fresh:
			var spine = $Rig.body.pos[1] - $Rig.body.pos[0]
			var prone = spine.dot(Vector3.FORWARD.rotated(Vector3.UP, facing))
			if absf(prone) > 0.22:
				motion.fall_side = -signf(prone)
		roll = lerp_angle(roll, motion.fall_side * 1.42 if tumble > 0.2 else 0.0, 1 - exp(-dt * 15))
	else:
		if not vault.active:
			motion.update(self, dt, input[0], buttons, pressed, forward)
	if vault.active:
		vault.update(self, dt, input[0])
		force = Vector3.ZERO
		step_cooldown = maxf(0.0, step_cooldown - dt)
		step_lag = step_lag.lerp(Vector3.ZERO, 1 - exp(-dt * 13.0))
		step_lift = maxf(0.0, -step_lag.y)
		adjust_height(dt)
		incoming = velocity
		balance.update(self, dt, incoming)
		if vault.active:
			state = "vault"
		else:
			state = "air" if not is_on_floor() else ("run" if velocity.length() > 0.25 else "idle")
		air_time = 0.0
		leap = 0
		return
	if grip.count():
		grip.stamina = maxf(0, grip.stamina - force.length() * dt * 0.003)
		force *= 0.15
	# Reaction from displaced joint masses couples the articulated body back to the hull.
	adjust_height(dt)
	var reaction = $Rig.body.feedback
	if not is_on_floor() and not grip.count() and tumble <= 0:
		# Internal pose corrections cannot accelerate the centre of mass in flight.
		reaction = $Rig.body.reaction.limit_length(9)
	if is_on_floor():
		reaction.y = minf(0, reaction.y)
	velocity += (force + reaction * (0.85 if tumble > 0 else (0.7 if grip.count() else 0.32))) * dt
	force = Vector3.ZERO
	step_cooldown = maxf(0.0, step_cooldown - dt)
	step_lag = step_lag.lerp(Vector3.ZERO, 1 - exp(-dt * 13.0))
	step_lift = maxf(0.0, -step_lag.y)
	try_step_up(dt)
	if step_active:
		advance_step(dt)
		incoming = velocity
		balance.update(self, dt, incoming)
		state = "run"
		air_time = 0.0
		leap = 0
		return
	var airborne = not is_on_floor()
	incoming = velocity
	move_and_slide()
	balance.update(self, dt, incoming)
	if airborne and is_on_floor():
		for i in get_slide_collision_count():
			var contact = get_slide_collision(i)
			if contact.get_normal().y > 0.8 and contact.get_collider().has_meta("bounce"):
				velocity.y = contact.get_collider().get_meta("bounce")
				launched.emit()
				state = "air"
				return
		var relative = incoming - get_platform_velocity()
		var impact = maxf(0, -relative.dot(get_floor_normal()))
		balance.sink_speed = maxf(0, impact - 2) * 0.94
		balance.landing = clampf((impact - 3.0) / 9.0, 0.0, 1.0)
		var skid = relative.slide(Vector3.UP)
		if impact > 9:
			balance.sway += skid.limit_length(7) * minf(0.10, (impact - 9) * 0.021)
		if buttons & C.TUCK and absf(roll) < 0.85 and skid.length() > 3:
			motion.slide_time = 0.46
			if impact > 7 and impact < 17:
				motion.roll_time = 0.46
				impact *= 0.84
			impact *= 0.8
		landed.emit(impact)
		if impact > cfg.impact or abs(roll) > 1.22 or abs(motion.bank) > 1.22:
			fall(clampf(0.55 + (impact - 10) * 0.065, 0.58, 1.6))
	if tumble > 0:
		state = "fall"
	elif grip.mantle > 0:
		state = "pull"
	elif grip.count():
		state = "hang"
	elif not is_on_floor():
		state = "air"
	elif velocity.length() > 0.25:
		state = "run"
	else:
		state = "idle"
	if state == "air":
		air_time += dt
	else:
		air_time = 0.0
		leap = 0
