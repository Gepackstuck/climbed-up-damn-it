extends SceneTree
var p
var course


func _initialize():
	call_deferred("start")


func step(n, bits, wish = Vector3.ZERO, angle = 0.62):
	for i in n:
		await physics_frame
		p.step(1.0 / 60, [wish, 0, bits, angle])


func start():
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(0, 0.05, -3.56))
	await step(20, 0)
	await step(12, 14)
	var fixed = p.grip.points.duplicate()
	await step(78, 14)
	if fixed != p.grip.points:
		printerr("Hands moved without release")
		quit(1)
		return
	print(p.position, p.grip.points, p.grip.stamina)
	if p.position.y > 1.3 or p.grip.count() != 2:
		quit(1)
		return
	for i in 12:
		await step(5, 10 if i % 2 == 0 else 12)
		await step(26, 14)
		print(p.position, p.grip.points, p.grip.stamina)
		if p.position.y > 4:
			break
	await step(40, 0)
	if p.position.y < 3.99:
		quit(1)
		return
	var bar = preload("res://scripts/levels/bar.gd").new()
	course.add_child(bar)
	bar.position = Vector3(0, 6, 2)
	p.respawn(Vector3(0, 4.2, 2))
	p.grip.cooldown = 0
	await step(36, 6)
	print("hang ", p.position, p.grip.count())
	await step(23, 6, Vector3.BACK)
	await step(32, 6, Vector3.FORWARD)
	print("swing ", p.position, p.velocity)
	await step(2, 0, Vector3.FORWARD)
	await step(1, 1, Vector3.FORWARD)
	print("launch ", p.velocity)
	if p.velocity.z > -7 or p.velocity.y < 4 or p.grip.count() != 0:
		quit(1)
		return
	await step(50, 32, Vector3.FORWARD)
	print("flips ", p.motion.flips)
	quit(0 if p.motion.flips > 0 else 1)
