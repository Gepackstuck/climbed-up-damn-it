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
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	var rig = p.get_node("Rig")
	rig.build("ff652b")
	p.respawn(Vector3(20, 0.01, 12))
	await run(20)
	await run(48, Vector3.FORWARD)
	var feet = rig.feet
	var last_boots = feet.boots.duplicate()
	var last_anchors = feet.anchors.duplicate()
	var slide = 0.0
	var min_roll = 0.0
	var max_roll = 0.0
	var max_leg = 0.0
	var max_gap = 0.0
	var opposite = false
	var wrist_min = INF
	var wrist_max = -INF
	var cross_frames = 0
	for frame in 90:
		await run(1, Vector3.FORWARD)
		for i in 2:
			if feet.anchors[i] != null:
				max_leg = maxf(max_leg, rig.body.pos[9 + i * 3].distance_to(rig.body.pos[11 + i * 3]))
				max_gap = maxf(max_gap, rig.body.pos[11 + i * 3].distance_to(feet.boots[i]))
			if feet.anchors[i] != null and last_anchors[i] != null:
				slide = maxf(slide, feet.boots[i].distance_to(last_boots[i]))
			min_roll = minf(min_roll, feet.rolls[i])
			max_roll = maxf(max_roll, feet.rolls[i])
		var x = rig.body.pos
		var forward = Vector3.FORWARD.rotated(Vector3.UP, p.facing)
		var wrist = (x[5] - x[1]).dot(forward)
		wrist_min = minf(wrist_min, wrist)
		wrist_max = maxf(wrist_max, wrist)
		if (x[5] - x[8]).dot(forward) * (x[11] - x[14]).dot(forward) < -0.02:
			cross_frames += 1
		if feet.forward[0] * feet.forward[1] < -0.12:
			var body = rig.body
			var heading = Basis(Vector3.UP, p.facing)
			var right_arm = body.goals[8]
			var left_arm = body.goals[5]
			var center = body.goals[0]
			var right_back = (right_arm - center).dot(heading.z)
			var left_back = (left_arm - center).dot(heading.z)
			if (feet.forward[0] > 0.12 and right_back < left_back) or (
				feet.forward[0] < -0.12 and right_back > left_back
			):
				opposite = true
		last_boots = feet.boots.duplicate()
		last_anchors = feet.anchors.duplicate()
	check(slide < 0.012, "planted foot does not slide", slide)
	check(max_gap < 0.02 and max_leg < 0.86, "planted foot stays reachable", [max_gap, max_leg])
	check(min_roll < -0.12 and max_roll > 0.08, "foot rolls heel to toe", [min_roll, max_roll])
	check(wrist_max - wrist_min > 0.4 and cross_frames > 45, "physical wrist travel and opposition", [wrist_max - wrist_min, cross_frames])
	check(opposite, "arms counter-swing with legs")
	await run(30)
	await run(1, Vector3.FORWARD, C.JUMP)
	var peak = 0.0
	for frame in 85:
		await run(1, Vector3.FORWARD)
		peak = maxf(peak, p.balance.compression)
	check(peak > 0.08, "landing compression", peak)
	check(p.state == "idle" or p.state == "run", "landing recovery", p.state)
	p.respawn(Vector3(0, 0.02, -1.35))
	await run(15)
	var brace = 0.0
	for frame in 44:
		await run(1, Vector3.FORWARD)
		brace = maxf(brace, rig.feet.blend.max())
	check(brace > 0.45 and p.grip.count() == 0, "wall brace without automatic grab", brace)
	p.respawn(Vector3(20, 6, 0))
	var prepared = false
	for frame in 55:
		await run(1)
		if p.velocity.y < -9 and rig.feet.blend.min() > 0.1:
			prepared = true
	check(prepared, "hands prepare before a hard landing")
	quit(int(failed))
