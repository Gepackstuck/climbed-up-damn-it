extends SceneTree
const C = preload("res://scripts/player/controls.gd")
var p
var failed = false
var course
var camera
var capture = false


func _initialize():
	call_deferred("start")


func check(ok, label, value):
	print("OK " if ok else "FAIL ", label, " ", value)
	failed = failed or not ok


func run(n, wish = Vector3.ZERO, buttons = 0):
	for i in n:
		await physics_frame
		p.step(1.0 / 60, [wish, 0.0, buttons])


func shot(label):
	if capture:
		camera.position = p.position + Vector3(3.4, 1.65, 1.3)
		camera.look_at(p.position + Vector3.UP)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/body-" + label + ".png")


func start():
	capture = OS.get_cmdline_user_args().has("capture")
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	course.deck(Vector3(20, 0, 0), 16, 50)
	camera = Camera3D.new()
	root.add_child(camera)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(20, 0.01, 12))
	await run(20)
	await run(8, Vector3.FORWARD)
	check(-p.velocity.z > 1 and -p.velocity.z < 3, "speed at 133 ms", -p.velocity.z)
	await shot("start")
	await run(30, Vector3.FORWARD)
	var z = p.position.z
	await run(7)
	await shot("brake")
	await run(30)
	check(z-p.position.z > 0.85 and z-p.position.z < 1.65, "stopping distance", z-p.position.z)
	await run(32, Vector3.FORWARD)
	await run(1, Vector3.FORWARD, C.JUMP)
	var takeoff = -p.velocity.z
	await run(25)
	check(absf(-p.velocity.z - takeoff) < 0.05, "coasting speed", -p.velocity.z)
	await shot("air")
	await run(34)
	check(p.balance.compression > 0.1, "landing compression", p.balance.compression)
	await shot("land")
	await run(32, Vector3.FORWARD)
	await run(12, Vector3.FORWARD, C.TUCK)
	await shot("slide")
	check(p.motion.slide_time > 0 and p.get_node("Hull").shape.height < 1.2 and -p.velocity.z > 4, "slide", -p.velocity.z)
	p.respawn(Vector3(0, 1.5, -3.48))
	p.grip.cooldown = 0
	await run(45, Vector3.ZERO, C.LEFT)
	await shot("hang")
	var one = p.grip.loads[0]
	check(one > 12 and p.grip.count() == 1, "one arm", one)
	await run(48, Vector3.ZERO, C.LEFT | C.RIGHT)
	check(p.grip.count() == 2, "regrip", p.grip.points)
	p.respawn(Vector3(0, 1.5, -3.48))
	p.grip.cooldown = 0
	await run(48, Vector3.ZERO, C.LEFT | C.RIGHT)
	check(p.grip.count() == 2 and p.grip.loads.min() > 0 and p.grip.loads.max() < one, "split", p.grip.loads)
	var items = preload("res://scripts/physics/items.gd").new()
	var speeds = []
	for i in [0, 2]:
		var box = course.props[i]
		box.position = Vector3(20, 0.41, i * 5)
		p.respawn(box.position + Vector3(0, -0.36, 1.15))
		await run(12)
		await run(1, Vector3.ZERO, C.USE)
		items.update(p, course)
		check(p.held == box and not box.freeze, "dynamic pickup", box.mass)
		for frame in 45:
			await run(1)
			items.update(p, course)
		check(p.held == box and box.position.y > 0.9, "sustained lift", box.position.y)
		items.release(p, true)
		await physics_frame
		speeds.append(-box.linear_velocity.z)
	check(speeds[0] > speeds[1] * 2, "throw speeds", speeds)
	quit(int(failed))
