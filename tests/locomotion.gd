extends SceneTree
const C = preload("res://scripts/player/controls.gd")
var p
var failed = false


func _initialize():
	call_deferred("start")


func check(ok, label, value = 0.0):
	print("OK " if ok else "FAIL ", label, " ", value)
	failed = failed or not ok


func run(n, wish = Vector3.ZERO, buttons = 0):
	for i in n:
		await physics_frame
		p.step(1.0 / 60, [wish, 0.0, buttons])


func start():
	var course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	course.deck(Vector3(20, 0, 0), 16, 90)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(20, 0.01, 30))
	await run(12)
	await run(50, Vector3.FORWARD)
	check(absf(p.velocity.length() - 6.0) < 0.5, "run speed", p.velocity.length())
	p.respawn(Vector3(20, 0.01, 30))
	await run(12)
	await run(60, Vector3.FORWARD, C.PULL)
	check(p.velocity.length() > 7.8, "sprint speed", p.velocity.length())
	await run(30, Vector3.FORWARD)
	check(p.velocity.length() < 6.2, "sprint release", p.velocity.length())
	p.respawn(Vector3(20, 0.01, 30))
	await run(12)
	await run(50, Vector3.FORWARD, C.WALK)
	check(absf(p.velocity.length() - 3.0) < 0.5, "walk speed", p.velocity.length())
	p.respawn(Vector3(20, 0.01, 30))
	await run(12)
	await run(28, Vector3.FORWARD, C.LOW)
	check(p.posture == 1 and p.get_node("Hull").shape.height < 1.25, "crouch height", p.get_node("Hull").shape.height)
	check(absf(p.velocity.length() - 2.1) < 0.45, "crouch speed", p.velocity.length())
	await run(25)
	check(p.posture == 0 and p.get_node("Hull").shape.height > 1.7, "stand up", p.get_node("Hull").shape.height)
	p.respawn(Vector3(20, 0.01, 30))
	await run(12)
	await run(32, Vector3.FORWARD, C.CRAWL | C.PULL)
	check(p.posture == 2 and p.get_node("Hull").shape.height < 1.02, "all fours", p.get_node("Hull").shape.height)
	check(absf(p.velocity.length() - 1.8) < 0.45, "all fours speed", p.velocity.length())
	await run(25)
	check(p.posture == 0 and p.get_node("Hull").shape.height > 1.7, "stand from all fours", p.get_node("Hull").shape.height)
	p.respawn(Vector3(20, 0.01, 30))
	await run(12)
	await run(32, Vector3.FORWARD, C.CRAWL)
	check(p.posture == 3 and p.get_node("Hull").shape.height < 0.8, "prone crawl", p.get_node("Hull").shape.height)
	check(absf(p.velocity.length() - 1.05) < 0.35, "prone speed", p.velocity.length())
	await run(25)
	check(p.posture == 0 and p.get_node("Hull").shape.height > 1.7, "stand from prone", p.get_node("Hull").shape.height)
	var roof = course.block(Vector3(20, 1.34, -10), Vector3(6, 0.3, 4), "6688aa")
	p.respawn(Vector3(20, 0.01, -10))
	await run(12)
	await run(24, Vector3.ZERO, C.LOW)
	check(p.posture == 1 and p.get_node("Hull").shape.height < 1.2, "crouch under roof", p.get_node("Hull").shape.height)
	await run(30)
	check(p.posture == 1 and p.get_node("Hull").shape.height < 1.3, "stay under roof", p.get_node("Hull").shape.height)
	roof.collision_layer = 0
	await run(50)
	check(p.motion.slide_time <= 0 and p.get_node("Hull").shape.height > 1.7, "ceiling release", p.get_node("Hull").shape.height)
	quit(int(failed))
