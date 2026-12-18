extends CharacterBody3D

const C = preload("res://scripts/player/controls.gd")
const cfg = preload("res://resources/balance.tres")
var grip = preload("res://scripts/player/grip.gd").new()
var motion = preload("res://scripts/player/motion.gd").new()
var facing := 0.0
var aim := 0.0
var roll := 0.0
var tumble := 0.0
var previous := 0
var pressed := 0
var force := Vector3.ZERO
var held: RigidBody3D
var tied := false
var carrying := false
var state := "idle"
signal landed(speed: float)
signal launched


func respawn(at):
	position = at
	$Rig.reset()
	facing = 0
	previous = 0
	state = "idle"
	velocity = Vector3.ZERO
	force = Vector3.ZERO
	grip.clear(0.18)
	grip.stamina = 1
	tumble = 0
	roll = 0
	motion = preload("res://scripts/player/motion.gd").new()
	reset_physics_interpolation()


func fall(duration):
	tumble = duration
	grip.clear(duration)


func step(dt, input):
	var buttons: int = input[2]
	aim = input[3] if input.size() > 3 else 0.0
	pressed = buttons & ~previous
	previous = buttons
	var forward = Vector3.FORWARD.rotated(Vector3.UP, input[1])
	if tumble > 0:
		tumble = maxf(0, tumble - dt)
		velocity += dt * (input[0] * 4 + Vector3.DOWN * cfg.gravity)
		if is_on_floor():
			velocity = velocity.move_toward(Vector3.ZERO, dt * 12)
		roll = lerp_angle(roll, 1.42 if tumble > 0.2 else 0.0, dt * 15)
	else:
		motion.update(self, dt, input[0], buttons, pressed, forward)
	if grip.count():
		grip.stamina = maxf(0, grip.stamina - force.length() * dt * 0.003)
		force *= 0.15
	# Reaction from displaced joint masses couples the articulated body back to the hull.
	var reaction = $Rig.body.feedback
	if is_on_floor():
		reaction.y = minf(0, reaction.y)
	velocity += (force + reaction * (0.7 if grip.count() or tumble > 0 else 0.22)) * dt
	force = Vector3.ZERO
	var impact = -velocity.y
	var airborne = not is_on_floor()
	move_and_slide()
	if airborne and is_on_floor():
		landed.emit(impact)
		if impact > cfg.impact or abs(roll) > 1.22:
			fall(0.78)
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
