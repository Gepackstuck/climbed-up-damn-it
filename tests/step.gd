extends SceneTree
const C = preload("res://scripts/player/controls.gd")
var p
var course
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
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	course.deck(Vector3(20, 0, 0), 16, 50)
	course.block(Vector3(20, 0.32, 9.8), Vector3(3, 0.32, 0.9), "678393")
	course.block(Vector3(20, 0.66, 9.0), Vector3(3, 0.66, 0.9), "678393")
	course.block(Vector3(20, 0.98, 8.2), Vector3(3, 0.98, 0.9), "678393")
	course.block(Vector3(25, 0.80, 10.0), Vector3(3, 0.80, 1.0), "678393")
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(20, 0.01, 12))
	await run(20)
	var peak = 0.0
	var last_y = p.position.y
	for i in 200:
		await run(1, Vector3.FORWARD, C.WALK)
		peak = maxf(peak, absf(p.position.y - last_y))
		last_y = p.position.y
		if p.position.z < 8.3 and p.is_on_floor():
			break
	check(p.position.y > 0.95 and p.position.z < 8.8, "steps climbed", [p.position.y, p.position.z])
	check(peak > 0.02 and peak < 0.18, "steps traversed smoothly", peak)
	p.respawn(Vector3(25, 0.01, 12))
	await run(20)
	await run(140, Vector3.FORWARD, C.WALK)
	check(p.position.y < 0.35 and p.position.z > 10.6, "tall wall blocks", [p.position.y, p.position.z])
	quit(int(failed))
