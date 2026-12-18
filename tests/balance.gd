extends SceneTree
var p
var course
var failed = false
var dt = 1.0 / 60


func _initialize():
	call_deferred("start")


func check(ok, label):
	print("OK " if ok else "FAIL ", label)
	failed = failed or not ok


func start():
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	course.block(Vector3(0, 0.22, 0), Vector3(2, 0.22, 0.2), "ffffff")
	for buttons in [0, p.C.WALK]:
		p.respawn(Vector3(0, 0.02, 3))
		var peak = 0.0
		for i in 80:
			await physics_frame
			p.step(dt, [Vector3.FORWARD, 0.0, buttons])
			peak = maxf(peak, p.balance.sway.length())
		check(peak > 0.45 if buttons == 0 else peak < 0.1, "speed-dependent trip " + str(peak))
	p.respawn(Vector3(6.41, 0.02, 6))
	var lost = false
	for i in 95:
		await physics_frame
		p.step(dt, [Vector3.FORWARD, 0.0, 0])
		lost = lost or p.tumble > 0
	check(lost, "running along an unsupported edge")
	p.respawn(Vector3(0, 4.1, -15))
	var plank = course.supports[1][0]
	for i in 110:
		await physics_frame
		course.advance(dt)
		p.step(dt, [Vector3.ZERO, 0.0, 0])
		course.load_support(p)
	check(not plank.collision_layer and p.position.y < 3, "plank dropped")
	for i in 230:
		course.advance(dt)
	p.respawn(Vector3(0, 4.1, -15))
	for i in 15:
		await physics_frame
		p.step(dt, [Vector3.ZERO, 0.0, 0])
	check(plank.visible and p.is_on_floor(), "plank restored")
	quit(int(failed))
