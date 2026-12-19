extends SceneTree
const C = preload("res://scripts/player/controls.gd")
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
	game.select("campus", "")
	var lab = game.course.campus
	var p = game.players[0]
	for hz in [30, 60, 120]:
		Engine.physics_ticks_per_second = hz
		wish = Vector3.ZERO
		bits = 0
		p.respawn(lab.starts[1])
		await run(hz / 2)
		wish = Vector3.FORWARD
		var seen = []
		for i in hz * 10:
			await run(1)
			if p.vault.active and not seen.has(p.vault.kind):
				seen.append(p.vault.kind)
			if p.position.z < lab.BASE.z - 47:
				break
		check(seen == ["safety", "speed", "kong", "lazy", "dash"], "%d Hz vaults" % hz, seen)
		check(p.position.z < lab.BASE.z - 47 and p.tumble <= 0, "%d Hz finish" % hz, p.position)
	wish = Vector3.ZERO
	Engine.physics_ticks_per_second = 60
	game.select("solo", "")
	var course = game.course
	p = game.players[0]
	var checkpoint = game.checkpoint
	await run(30)
	check(not course.district.built and checkpoint == 0, "ascent clean", game.checkpoint)
	game.select("free", "")
	await run(8)
	check(course.district.built and course.district.batched > 0, "district batches", course.district.batched)
	p.respawn(course.spawn_at(game.checkpoint))
	await run(8)
	var reset = game.elapsed
	var props = course.props.size()
	var counts = [0, 0, 0, 0]
	var start = Time.get_ticks_usec()
	for i in 180:
		await run(1)
		if game.elapsed < reset:
			break
	check(game.elapsed > reset, "simulation advances", game.elapsed - reset)
	check(course.props.size() == props and props > 20, "world stable", course.props.size())
	for obj in course.props:
		if not obj.global_transform.is_finite():
			failed = true
			print("FAIL prop transform")
			break
		if obj.sleeping or obj.freeze:
			counts[0] += 1
	check(counts[0] > 0, "sleeping props", counts[0])
	print("OK timing ", (Time.get_ticks_usec() - start) / 1000.0, " ms per 180 frames")
	quit(int(failed))
