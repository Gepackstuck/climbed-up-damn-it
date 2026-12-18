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


func legs_down():
	var body = p.get_node("Rig").body
	return (body.pos[11].y + body.pos[14].y) * 0.5 - body.pos[0].y


func hands_in():
	var body = p.get_node("Rig").body
	return (body.pos[5].distance_to(body.pos[0]) + body.pos[8].distance_to(body.pos[0])) * 0.5


func hands_back():
	var body = p.get_node("Rig").body
	return (body.pos[5].z + body.pos[8].z) * 0.5 - body.pos[0].z


func start():
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	course.deck(Vector3(20, 0, 0), 16, 50)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(20, 0.01, 12))
	await run(20)
	await run(1, Vector3.ZERO, C.JUMP)
	await run(6)
	var rise_legs = legs_down()
	var rise_hands = hands_in()
	await run(18)
	var apex_legs = legs_down()
	var apex_hands = hands_in()
	var stand_back = hands_back()
	check(apex_legs > rise_legs + 0.04, "apex groups legs", [rise_legs, apex_legs])
	check(apex_hands < rise_hands - 0.04, "apex pulls arms in", [rise_hands, apex_hands])
	p.respawn(Vector3(20, 0.01, 12))
	await run(20)
	await run(50, Vector3.FORWARD)
	await run(1, Vector3.FORWARD, C.JUMP | C.TUCK)
	await run(14, Vector3.FORWARD, C.TUCK)
	var flip_legs = legs_down()
	check(flip_legs > apex_legs + 0.2, "flip tucks tight", [apex_legs, flip_legs])
	p.respawn(Vector3(20, 0.01, 12))
	await run(20)
	await run(50, Vector3.FORWARD)
	await run(1, Vector3.FORWARD, C.JUMP)
	await run(14, Vector3.FORWARD)
	var run_back = hands_back()
	check(run_back > stand_back + 0.12, "running jump trails limbs", [stand_back, run_back])
	quit(int(failed))
