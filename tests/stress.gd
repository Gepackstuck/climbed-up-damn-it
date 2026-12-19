extends SceneTree
var game
var failed = false
var wish = Vector3.ZERO
var bits = 0


func _initialize():
	call_deferred("start")


func check(ok, label, value = 0.0):
	print("OK " if ok else "FAIL ", label, " ", value)
	failed = failed or not ok


func run(n):
	for i in n:
		await physics_frame


func start():
	game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.steering = func(): return [wish, 0, bits, 0]
	game.select("free", "")
	var d = game.course.district
	var p = game.players[0]
	var course = game.course
	await run(8)
	var base = course.props.size()
	check(base == d.dynamic_start, "base props", base)
	for i in 40:
		var offset = Vector3.RIGHT.rotated(Vector3.UP, i * 0.7) * (2.5 + i * 0.14)
		d.spawn(p.position + offset + Vector3.UP * (1.2 + i * 0.04), i % d.KINDS.size())
	check(course.props.size() == base + 40, "forty dynamic props", course.props.size() - base)
	var elapsed = game.elapsed
	for i in 120:
		await run(1)
	check(game.elapsed > elapsed, "stress simulation", game.elapsed - elapsed)
	var finite = true
	for obj in course.props:
		if not obj.global_transform.is_finite() or not obj.linear_velocity.is_finite():
			finite = false
			break
	check(finite, "finite bodies")
	var moving = 0
	for i in range(base, course.props.size()):
		if not course.props[i].sleeping:
			moving += 1
	check(moving < 40, "bodies settle", moving)
	check(d.in_water(p.position) == false, "plaza dry")
	quit(int(failed))
