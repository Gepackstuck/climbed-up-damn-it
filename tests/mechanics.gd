extends SceneTree
const C = preload("res://scripts/player/controls.gd")
var p
var course
var items = preload("res://scripts/physics/items.gd").new()
var failed = false


func check(ok, title):
	if not ok:
		printerr("FAIL ", title)
		failed = true
	else:
		print("OK ", title)


func _initialize():
	call_deferred("start")


func advance(n, bits = 0, wish = Vector3.ZERO):
	for i in n:
		await physics_frame
		p.step(1.0 / 60, [wish, 0.0, bits])
		items.update(p, course)


func start():
	C.setup(ConfigFile.new())
	var pad = InputEventJoypadMotion.new()
	pad.axis = JOY_AXIS_TRIGGER_LEFT
	pad.axis_value = 1
	Input.parse_input_event(pad)
	var key = InputEventMouseButton.new()
	key.button_index = MOUSE_BUTTON_RIGHT
	key.pressed = true
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	check(C.read(0, 0)[2] == (C.LEFT | C.RIGHT), "LT + RMB")
	pad.axis_value = 0
	Input.parse_input_event(pad)
	var mouse = InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	Input.parse_input_event(mouse)
	key.pressed = false
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	check(C.read(0, 0)[2] == C.LEFT, "LMB independent of RMB")
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(0, 0.03, -3.48))
	await advance(15)
	await advance(5, C.LEFT)
	check(p.grip.count() == 1 and p.grip.points[0] != null, "left grip")
	await advance(5, C.LEFT | C.RIGHT)
	check(p.grip.count() == 2, "double grip")
	await advance(5, C.RIGHT)
	check(p.grip.count() == 1 and p.grip.points[1] != null, "release left")
	await advance(1, C.RIGHT | C.PUSH)
	check(p.velocity.z > 4 and p.velocity.y > 6 and p.grip.count() == 0, "wall impulse")
	await advance(19, C.TUCK, Vector3.FORWARD)
	check(absf(p.roll) > 1.4, "flip")
	p.respawn(Vector3(0, 6, 3))
	await advance(51)
	check(p.tumble > 0, "hard landing")
	await advance(60)
	check(p.state == "idle", "recovery")
	p.respawn(Vector3(-2.3, 0.03, 3.2))
	await advance(15)
	await advance(2, C.USE)
	check(p.held == course.props[0], "pickup")
	await advance(1, C.THROW)
	await physics_frame  # Godot integrates apply_central_impulse on the next step.
	check(p.held == null and course.props[0].linear_velocity.z < -7, "throw")
	p.respawn(Vector3(0, 1.3, -3.48))
	await advance(12)
	await advance(2, C.LEFT)
	p.grip.stamina = 0.001
	await advance(2, C.LEFT)
	check(p.tumble > 0 and p.grip.count() == 0, "exhaustion")
	quit(1 if failed else 0)
