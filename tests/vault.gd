extends SceneTree
const C = preload("res://scripts/player/controls.gd")
var p
var course
var failed = false
var kinds = ["kong", "dash", "speed"]
var heights = [0.84, 0.58, 0.72]
var depths = [0.62, 0.8, 0.24]
var colors = ["148a88", "b05a2e", "f56b30"]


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
	for k in 3:
		var box = course.block(
			Vector3(16 + k * 4, heights[k], 8),
			Vector3(2.6, heights[k], depths[k]),
			colors[k]
		)
		box.set_meta("vault_kind", kinds[k])
	course.block(Vector3(27, 1.45, 8), Vector3(1.8, 1.45, 0.6), "678393")
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	for k in 3:
		var lane = 16 + k * 4
		p.respawn(Vector3(lane, 0.01, 12))
		await run(20)
		var entered = false
		var seen = ""
		var peak = 0.0
		for i in 180:
			await run(1, Vector3.FORWARD)
			if p.vault.active:
				entered = true
				seen = p.vault.kind
				peak = maxf(peak, p.position.y)
				if p.state != "vault":
					check(false, "vault state")
			elif entered:
				break
		check(entered and seen == kinds[k], "vault kind " + kinds[k], seen)
		check(peak > heights[k] + 0.05, "vault clears " + kinds[k], peak)
		check(p.position.z < 8.0 - depths[k] * 0.5 - 0.3, "lands beyond " + kinds[k], p.position.z)
		check(p.position.y < 0.08 and p.tumble <= 0, "safe landing " + kinds[k], [p.position.y, p.tumble])
		check(p.velocity.z < -4.5, "keeps speed " + kinds[k], p.velocity.z)
	p.respawn(Vector3(27, 0.01, 12))
	await run(20)
	var tripped = false
	for i in 120:
		await run(1, Vector3.FORWARD)
		tripped = tripped or p.vault.active
	check(not tripped and p.position.z > 8.5, "tall wall is not vaulted", p.position.z)
	quit(int(failed))
