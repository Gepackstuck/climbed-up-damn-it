extends SceneTree
var failed = false


func _initialize():
	call_deferred("start")


func check(ok, label, value = 0.0):
	print("OK " if ok else "FAIL ", label, " ", value)
	failed = failed or not ok


func anchor(pos):
	var body = StaticBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 0.4, 0.4)
	body.add_child(shape)
	body.position = pos
	root.add_child(body)
	return body


func start():
	var course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	var a = anchor(Vector3(0, 5, -10))
	var b = anchor(Vector3(4, 5, -10))
	var rope = preload("res://scripts/physics/rope.gd").new()
	root.add_child(rope)
	await physics_frame
	rope.bind(a, a.position, b, b.position)
	rope.rest = 5.0
	for i in 60:
		rope.tick(1.0 / 60.0)
	check(rope.points.size() == 19 and rope.points[9].y < 4.6, "rope sag", rope.points[9].y)
	check(rope.grips.size() == 17 and rope.grips[0].is_in_group("rope_grip"), "rope grips", rope.grips.size())
	check(not rope.broken and rope.tension < rope.strength, "slack tension", rope.tension)
	var guide = anchor(Vector3(2,7,-10))
	rope.bends.append([guide,Vector3.ZERO,guide.position,true])
	a.position.x -= 6
	rope.rest = 12
	rope.tick(1.0/60)
	check(rope.route.has(guide.position) and not rope.broken,"guide survives reattachment")
	a.position.x += 6
	rope.bind(a,a.position,b,b.position)
	rope.tick(1.0/60)
	var x = anchor(Vector3(0, 5, -20))
	var y = anchor(Vector3(10, 5, -20))
	var taut = preload("res://scripts/physics/rope.gd").new()
	root.add_child(taut)
	taut.bind(x, x.position, y, y.position)
	taut.rest = 2.0
	taut.tick(1.0 / 60.0)
	check(taut.broken, "overload break")
	var left = anchor(Vector3(-3, 3, -30))
	var right = anchor(Vector3(3, 3, -30))
	course.block(Vector3(0, 5, -30), Vector3(1, 4, 4), "6688aa")
	var wrapped = preload("res://scripts/physics/rope.gd").new()
	root.add_child(wrapped)
	wrapped.bind(left, left.position, right, right.position)
	wrapped.rest = 7.0
	await physics_frame
	var straight = left.position.distance_to(right.position)
	var length = wrapped.integrate(left.position, right.position, 1.0 / 60.0)
	check(wrapped.route.size() > 2 and length > straight and wrapped.bends.size() > 0, "rope wrap", length)
	var p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	var knot = rope.grips[0]
	p.position = knot.global_position - Vector3.UP * 1.38 + Vector3.RIGHT * 0.215
	p.grip.probe(p, 0, Vector3.FORWARD, Vector3.ZERO)
	check(p.grip.count() == 1 and p.grip.on_bar and p.grip.surfaces[0] == knot, "rope grab", p.grip.count())
	p.grip.clear()
	var link = preload("res://scripts/physics/elastic_link.gd").new()
	root.add_child(link)
	var one = preload("res://scenes/player/player.tscn").instantiate()
	var two = preload("res://scenes/player/player.tscn").instantiate()
	for actor in [one, two]:
		root.add_child(actor)
		actor.get_node("Rig").build("ff652b")
	one.respawn(Vector3(0, 2, 30))
	two.respawn(Vector3(0, 2, -4))
	link.solve([one, two], [[Vector3.ZERO, 0, 0, 0], [Vector3.ZERO, 0, 0, 0]], 1.0 / 60.0)
	check(link.cable.route.size() >= 2 and link.cable.points.size() == 19, "link cable", link.cable.points.size())
	for node in [p, one, two, link, guide, rope, taut, wrapped, x, y, left, right, a, b, course]:
		node.free()
	var rigging = preload("res://scripts/physics/rigging.gd").new()
	var game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.select("free", "")
	await physics_frame
	var actor = game.players[0]
	var wall = game.course.block(actor.position + Vector3(0, 1.6, -3), Vector3(2, 2, 1), "6688aa")
	await physics_frame
	game.camera.global_transform = Transform3D(Basis.IDENTITY, actor.position + Vector3.UP * 1.3)
	var key = InputEventKey.new()
	key.physical_keycode = KEY_L
	key.pressed = true
	check(game.rigging.handle(game, key), "cable input")
	game.rigging.tick(game, actor, 1.0 / 60.0)
	check(game.rigging.cables.size() == 1 and game.rigging.cables[0].hooks[1][0] == wall, "cable attach", game.rigging.cables.size())
	var rest = game.rigging.cables[0].rest
	var hold = InputEventKey.new()
	hold.physical_keycode = KEY_I
	hold.keycode = KEY_I
	hold.pressed = true
	Input.parse_input_event(hold)
	await physics_frame
	game.rigging.tick(game, actor, 0.1)
	check(game.rigging.cables[0].rest > rest, "cable lengthen", game.rigging.cables[0].rest)
	var release = InputEventKey.new()
	release.physical_keycode = KEY_I
	release.keycode = KEY_I
	release.pressed = false
	Input.parse_input_event(release)
	await physics_frame
	key.physical_keycode = KEY_BACKSPACE
	game.rigging.handle(game, key)
	game.rigging.tick(game, actor, 1.0 / 60.0)
	check(game.rigging.cables.is_empty(), "cable remove", game.rigging.cables.size())
	rigging.clear()
	quit(int(failed))
