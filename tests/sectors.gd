extends SceneTree
# Drive the real controller without moving it between obstacles within a sector.
const C = preload("res://scripts/player/controls.gd")
var p
var course
var pilot = preload("res://tests/pilot.gd").new()
var base
var failed = false
var ok = true
var ticks = 0
var id = 0


func _initialize():
	call_deferred("start")


func tick(wish = Vector3.ZERO, bits = 0, aim = 0.0):
	await physics_frame
	course.advance(1.0 / 60)
	p.step(1.0 / 60, [wish, 0.0, bits, aim])
	course.load_support(p)
	ticks += 1


func aim_at(d, x):
	return base + Vector3(x, 0, -d)


func go(d, x = 0.0, jump = false):
	if not ok:
		return
	var jumped = false
	var air = false
	for i in 200:
		var target = aim_at(d, x)
		for mover in course.ascent.movers:
			if absf(mover[1].z - target.z) < 0.1 and mover[2].x != 0:
				target.x = mover[0].position.x
		var delta = target - p.position
		delta.y = 0
		var distance = delta.length()
		var lateral = Vector3(p.velocity.x, 0, p.velocity.z)
		var heading = delta.normalized()
		if p.position.y < base.y - 4:
			break
		if not p.is_on_floor():
			air = true
		if p.is_on_floor() and distance < 0.24 and lateral.length() < 1.65:
			return
		var bits = 0
		if (
			jump
			and not jumped
			and p.is_on_floor()
			and distance < 5.0
			and (lateral.length() > 4.45 or distance < 2.8
				or (p.get_platform_velocity().length() > 0.1 and distance < 4.92))
		):
			bits = 1
			jumped = true
		var rate = 13 if p.is_on_floor() else 9.5
		var speed = minf(6, sqrt(2 * rate * maxf(0, distance - 0.05)))
		if jumped and not air:
			speed = 6
		await tick(heading * speed / 6, bits)
	ok = false
	print("miss ", id, " target ", d, " ", x, " actual ", p.position - base, " ", p.velocity)


func wall(d, h, x = 0.0):
	if not ok:
		return
	await go(d - 0.52, x)
	if not ok:
		return
	for i in 740:
		var input = pilot.climb(p)
		await tick(input[0], input[2], input[3])
		if p.position.y >= base.y + h - 0.1 and p.is_on_floor():
			return
	ok = false
	print("wall fail ", id, " ", p.position - base, " ", p.grip.points, " ", p.grip.stamina)


func bar(d, chain = false):
	if not ok:
		return
	await go(d - 4.9)
	if not ok:
		return
	for i in 80:
		var distance = p.position.z - base.z + d
		await tick(Vector3.FORWARD, 7 if distance < 3.1 and p.is_on_floor() else 6, 0.55)
		if p.grip.on_bar:
			break
	if not p.grip.on_bar:
		ok = false
		print("no catch ", id, " ", p.position - base)
		return
	for i in 160:
		if p.velocity.z < -3.6 and p.velocity.y > 0.15 and p.grip.axis.y < -0.79:
			await tick(Vector3.FORWARD, 7)
			break
		await tick(Vector3.FORWARD if p.velocity.z < 0 else Vector3.BACK, 6)
	if p.grip.on_bar:
		print("no launch ", id, " ", p.position - base)
		ok = false
		return
	if chain:
		for i in 72:
			await tick(Vector3.FORWARD, 6, 0.5)
			if p.grip.on_bar:
				break

		if not p.grip.on_bar:
			ok = false
			return
		print("caught second bar ", p.position - base)
		for i in 180:
			if p.velocity.z < -3 and p.velocity.y > 0.15 and p.grip.axis.y < -0.79:
				await tick(Vector3.FORWARD, 7)
				break
			await tick(Vector3.FORWARD if p.velocity.z < 0 else Vector3.BACK, 6)
		d = 13.45
	for i in 90:
		await tick(Vector3.FORWARD if p.position.z - base.z > -d - 5.0 else Vector3.BACK)
		if p.is_on_floor():
			break
	print("bar ", id, " ", d, " landed ", p.position - base)
	if not p.is_on_floor():
		ok = false


func start():
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	var filter = OS.get_cmdline_user_args()
	for j in range(3, 19):
		if filter.size() and not str(j) in filter:
			continue
		id = j
		ok = true
		base = course.spawns[j]
		p.respawn(base)
		for i in 18:
			await tick()
		var finish = base.z - course.spawns[j + 1].z
		match j:
			3:
				await go(9)
				await bar(15.6)
			4:
				for i in 7:
					await go(5.5 + 4 * i, [1.6, 3.4, 2.1, 0, 2.0, 3.1, 1.4][i], true)
			5:
				await wall(8, 3)
				await go(16, 0, true)
				await wall(18, 8)
				await go(26, 0, true)
			6:
				await bar(5.6)
				await go(16.55)
				await go(21, 1.8, true)
				await go(25.5, -1.2, true)
			7:
				for pt in [[2.85, 1.4], [10, 4], [17, 2], [24, 5], [31, 1.8]]:
					await go(pt[0], pt[1])
			8:
				for i in 6:
					await go(6 + 4.5 * i, [-1.6, -4, -1.2, 2.2, 3.4, 1.2][i], true)
			9:
				for i in 5:
					await go(6 + 5.25 * i, 0, true)
			10:
				await bar(5.5)
				await bar(22.5)
			11:
				for i in 8:
					await go(5 + 4.4 * i, [0, -2, -4, -4, -2, 1.2, 3.8, 2][i], true)
			12:
				await wall(7, 8)
			13:
				for i in 6:
					if not ok:
						break
					var x = sin((course.clock + 1.15) * 0.96 + i * 1.08) * (1.75 + 0.17 * i)
					await go(6.2 + 5.4 * i, x * 0.77, true)
			14:
				await bar(5.6, true)
			15:
				await wall(7, 4, -1)
				await go(10, -1.8)
				await go(17, -4)
				await go(21, -1.3, true)
				await go(25, 1.7, true)
			16:
				for i in 7:
					await go(6.0 + i * 4.8, sin(i * 1.53) * 2.1, true)
			17:
				# Time the approach so the crossing platform arrives under the jump.
				for frame in 150:
					if absf(sin((course.clock + 1.15) * 1.3)) < 0.1:
						break
					await tick()
				await go(6, 0, true)
				await go(11, 0, true)
				await wall(13, 4)
				await bar(20.7)
			18:
				for i in 3:
					await go(5 + 11 * i, 0, i > 0)
					await wall(7 + 11 * i, 3 + 3 * i)
		await go(finish, 0, j in [4, 5, 6, 8, 9, 11, 13, 15, 16, 18])
		if not ok or p.position.distance_to(course.spawns[j + 1]) > 1.0:
			print("FAIL ", j, " ", p.position - base)
			failed = true
		else:
			print("OK sector ", j, " ", ticks)
	quit(1 if failed else 0)
