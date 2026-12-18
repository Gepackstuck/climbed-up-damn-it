extends SceneTree

const C = preload("res://scripts/player/controls.gd")
var failed = false
var game
var p
var wish = Vector3.ZERO
var bits = 0


func _initialize():
	call_deferred("start")


func check(ok, label, value):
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
	game.diagnostics.visible = true
	p = game.players[0]
	var lab = game.course.campus
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_BRACKETRIGHT
	for a in lab.starts:
		await run(10)
		check(p.is_on_floor() and p.position.distance_to(a) < 0.12, "start", a)
		game._unhandled_input(key)
	var stops = []
	for j in 7:
		var at = lab.BASE + Vector3((j-3)*1.55,0.06,-13)
		p.respawn(at)
		await run(10)
		p.velocity = Vector3.FORWARD * 6
		await run(65)
		stops.append(at.z - p.position.z)
	check(stops[4] > stops[0] * 2 and stops[3] > stops[2], "braking by material", stops)
	game._unhandled_input(key)
	await run(12)
	wish = Vector3.FORWARD
	var seen = []
	for i in 550:
		await run(1)
		if p.vault.active and not seen.has(p.vault.kind):
			seen.append(p.vault.kind)
		if p.position.z < lab.BASE.z - 47:
			break
	check(seen == ["safety","speed","kong","lazy","dash"], "vault sequence", seen)
	check(p.position.z < lab.BASE.z - 47, "finish", p.position)
	wish = Vector3.ZERO
	p.respawn(lab.starts[1])
	await run(12)
	wish = Vector3.FORWARD
	for i in 160:
		await run(1)
		if p.vault.active:
			break
	check(p.vault.active, "vault before obstruction", p.position)
	game.course.block(lab.starts[1] + Vector3(0,4,-12.6),Vector3(6,4,0.3),"6688aa")
	await run(55)
	check(not p.vault.active and p.position.z > lab.BASE.z - 12.6, "blocked vault", p.position)
	wish = Vector3.ZERO
	var peaks = []
	for button in [C.JUMP, C.JUMP | C.WALK]:
		p.respawn(lab.starts[2])
		bits = 0
		await run(15)
		bits = button
		var peak = 0.0
		for i in 55:
			await run(1)
			peak = maxf(peak, p.position.y - lab.BASE.y)
		peaks.append(peak)
	check(peaks[0] - peaks[1] > 0.4, "precision jump", peaks)
	bits = 0
	p.respawn(lab.starts[3] + Vector3(1.22,0,-12))
	await run(14)
	wish = Vector3(0.48,0,-0.87)
	bits = C.PULL | C.JUMP
	var wall_ticks = 0
	for i in 50:
		await run(1)
		if p.motion.wall_running:
			wall_ticks += 1
	check(wall_ticks > 4 and wall_ticks <= 32, "wall run", wall_ticks)
	wish = Vector3.ZERO
	bits = 0
	p.respawn(lab.starts[5] + Vector3(0,0,-5.8))
	await run(18)
	bits = C.LEFT | C.RIGHT | C.TUCK
	await run(4)
	check(p.grip.on_bar, "low bar", p.grip.count())
	bits |= C.JUMP
	wish = Vector3.FORWARD
	await run(1)
	check(p.motion.launches == 1 and p.velocity.y <= 3.2, "underbar", p.velocity)
	bits = 0
	p.respawn(lab.starts[2] + Vector3.UP * 3)
	p.velocity = Vector3.FORWARD * 5
	for i in 50:
		if p.position.y < lab.BASE.y + 0.28:
			bits = C.TUCK
		await run(1)
		if p.motion.roll_time > 0:
			break
	check(p.motion.roll_time > 0 and p.tumble <= 0, "landing roll", p.motion.roll_time)
	quit(int(failed))
