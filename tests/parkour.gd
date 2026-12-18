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
		course.advance(1.0 / 60.0)
		p.step(1.0 / 60.0, [wish, 0.0, buttons])


func start():
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	check(course.parkour_stage == course.spawns.size() - 1, "parkour stage exists", course.parkour_stage)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	var spawn = course.spawns[course.parkour_stage]
	p.respawn(spawn)
	await run(20)
	var kinds = []
	var last = ""
	var smooth = 0.0
	var last_y = p.position.y
	for i in 520:
		await run(1, Vector3.FORWARD)
		smooth = maxf(smooth, absf(p.position.y - last_y))
		last_y = p.position.y
		if p.state == "vault" and p.state != last:
			kinds.append(p.vault.kind)
		last = p.state
		if p.position.y < spawn.y - 3 or p.position.z < spawn.z - 33.0:
			break
	check("speed" in kinds and "kong" in kinds and "dash" in kinds, "parkour vault chain", kinds)
	check(p.position.y > spawn.y + 1.3 and p.position.z < spawn.z - 32.0, "parkour steps climb", [p.position.y, p.position.z - spawn.z])
	check(smooth < 0.18, "parkour steps smooth", smooth)
	check(p.tumble <= 0, "parkour landing clean", p.tumble)
	quit(int(failed))
