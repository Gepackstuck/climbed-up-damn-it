extends SceneTree
var game
var failed = false


func _initialize():
	call_deferred("start")


func check(ok, label, value = 0.0):
	print("OK " if ok else "FAIL ", label, " ", value)
	failed = failed or not ok


func press(key):
	var e = InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = true
	game._unhandled_input(e)


func run(n):
	for i in n:
		await physics_frame


func start():
	game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.select("free", "")
	var p = game.players[0]
	var director = game.director
	await run(14)
	check(game.course.district.batched > 0, "static batches", game.course.district.batched)
	press(KEY_V)
	await run(2)
	check(director.mode == 1 and not p.get_node("Rig").suit.head.visible, "first person", director.mode)
	var angles = Vector2(game.pitch,game.yaw)
	press(KEY_F9)
	check(game.camera.position.distance_to(p.position+Vector3.UP*1.35)>1,"photo clears head")
	game.yaw += 0.6
	press(KEY_ESCAPE)
	check(Vector2(game.pitch,game.yaw).is_equal_approx(angles) and not p.get_node("Rig").suit.head.visible,"restore first person")
	press(KEY_V)
	press(KEY_V)
	await run(2)
	check(director.mode == 3, "shoulder", director.mode)
	press(KEY_V)
	press(KEY_V)
	press(KEY_V)
	await run(2)
	check(director.mode == 0 and p.get_node("Rig").suit.head.visible, "view cycle", director.mode)
	var distance = director.distance
	press(KEY_MINUS)
	check(director.distance > distance, "distance out", director.distance)
	press(KEY_EQUAL)
	check(is_equal_approx(director.distance, distance), "distance in", director.distance)
	var elapsed = game.elapsed
	press(KEY_F9)
	check(director.photo, "photo start")
	await run(4)
	check(is_equal_approx(game.elapsed, elapsed), "photo pauses", game.elapsed)
	check(not game.ui.hud.get_child(game.ui.hud.get_child_count() - 1).visible, "photo hides hud")
	press(KEY_F9)
	check(not director.photo, "photo stop")
	await run(3)
	check(game.elapsed > elapsed and game.ui.hud.visible, "photo resumes", game.elapsed)
	press(KEY_F8)
	check(director.playback, "replay start")
	await run(4)
	press(KEY_ESCAPE)
	check(not director.playback, "replay stop")
	await run(3)
	check(game.elapsed > elapsed, "replay resumes", game.elapsed)
	var config = ConfigFile.new()
	for value in [[0, 0, true, true, 0], [2, 1, false, false, 1], [4, 2, true, false, 2]]:
		config.set_value("options", "dye", value[0])
		config.set_value("options", "cut", value[1])
		config.set_value("options", "helmet", value[2])
		config.set_value("options", "pack", value[3])
		config.set_value("options", "fps", value[4])
		config.set_value("options", "resolution", value[4])
		game.ui.config = config
		game.options()
		var suit = p.get_node("Rig").suit
		check(suit.kit.visible == value[3], "pack option", value[0])
		check(suit.gear[0].visible == value[2] and suit.hair[0].visible != value[2], "headgear option", value[0])
		check(suit.shell.get_shader_parameter("dye") == Color(["ff652b", "198272", "4266bd", "b93a56", "e3a72d"][value[0]]), "dye option", value[0])
		check(is_equal_approx(suit.shell.get_shader_parameter("width"), [1.0, 0.94, 1.08][value[1]]), "cut option", value[0])
		check(Engine.max_fps == [0, 60, 90, 120, 144][value[4]], "fps option", Engine.max_fps)
		check(is_equal_approx(game.get_viewport().scaling_3d_scale, [1.0, 0.85, 0.70][value[4]]), "scale option", game.get_viewport().scaling_3d_scale)
	check(p.get_node("Rig").suit.eyes.size() == 2, "eyes", p.get_node("Rig").suit.eyes.size())
	p.swimming = true
	p.posture = 3
	var suit = p.get_node("Rig").suit
	var dirt = suit.dirt
	suit.animate(p, 0.5, p.get_node("Rig").body.spine)
	check(suit.wetness == 1.0 and suit.dirt >= dirt, "suit weather", suit.wetness)
	quit(int(failed))
