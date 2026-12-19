extends SceneTree
var game
var failed = false


func _initialize():
	call_deferred("start")


func check(ok, label, value = 0.0):
	print("OK " if ok else "FAIL ", label, " ", value)
	failed = failed or not ok


func start():
	game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.select("free", "")
	var d = game.course.district
	var p = game.players[0]
	game.tools_ui.travel(game, 17)
	await physics_frame
	await physics_frame
	var lab = d.lab
	check(lab.origin != null and lab.damage.size() == 18, "lab built", lab.damage.size())
	game.course.clock = 10.0
	var ids = {}
	for id in lab.damage:
		var body = game.course.supports[id][0]
		ids[body.get_meta("material_id")] = id
	var steel = game.course.supports[ids[4]][0]
	var crate = d.spawn(steel.position+Vector3.UP*1.2,0)
	crate.gravity_scale = 0
	for frame in 6:
		await physics_frame
	check(lab.damage[ids[4]]==0,"no damage before contact")
	crate.gravity_scale = 1
	for frame in 45:
		await physics_frame
	check(lab.previous[ids[4]]>0,"resting crate loads steel")
	crate.position += Vector3.RIGHT*20
	for frame in 5:
		await physics_frame
	var dt = 1.0 / 60.0
	for frame in 30:
		game.course.clock += dt
		lab.advance(game.course, {ids[1]: 43.4, ids[0]: 43.4, ids[4]: 43.4}, dt)
	check(lab.damage[ids[1]] > lab.damage[ids[0]] and lab.damage[ids[0]] > lab.damage[ids[4]], "material strength", [
		lab.damage[ids[1]], lab.damage[ids[0]], lab.damage[ids[4]]
	])
	var id = ids[1]
	var before = game.course.get_child_count()
	for frame in 600:
		game.course.clock += dt
		lab.advance(game.course, {id: p.cfg.body_mass * 1.6}, dt)
		game.course.hazards()
		if game.course.break_times[id] >= 0:
			break
	check(game.course.break_times[id] >= 0, "ice breaks", lab.damage[id])
	var body = game.course.supports[id][0]
	for frame in 30:
		game.course.clock += dt
		lab.advance(game.course, {}, dt)
		game.course.hazards()
	check(body.collision_layer == 0 and not body.visible, "support falls", body.collision_layer)
	check(game.course.get_child_count() > before, "fragments", game.course.get_child_count() - before)
	check(lab.damage[id - 1] > 0.2, "chain damage", lab.damage[id - 1])
	check(lab.previous.size() > 0, "loads tracked", lab.previous.size())
	quit(int(failed))
