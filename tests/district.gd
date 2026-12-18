extends SceneTree
var game
var failed = false
var wish = Vector3.ZERO
var bits = 0


func _initialize():
	call_deferred("start")


func check(ok,label):
	print("OK " if ok else "FAIL ",label)
	failed = failed or not ok


func run(n):
	for i in n:
		await physics_frame


func start():
	game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.steering = func(): return [wish,0,bits,0]
	game.select("free","")
	var d = game.course.district
	var p = game.players[0]
	for i in d.NAMES.size():
		game.tools_ui.travel(game,i)
		await run(10)
		check(p.is_on_floor() and p.position.distance_to(d.start(i))<0.15 and game.checkpoint == game.FIRST+i,d.NAMES[i])
	for side in [-5,5]:
		game.tools_ui.travel(game,18)
		p.respawn(d.start(18)+Vector3.RIGHT*side)
		await run(12)
		wish = Vector3.FORWARD
		var seen = []
		for i in 740:
			await run(1)
			if p.vault.active and not seen.has(p.vault.kind):
				seen.append(p.vault.kind)
			if p.position.z < d.start(18).z-67:
				break
		check(seen==d.TRICKS.slice(0 if side<0 else 5,5 if side<0 else 10),seen)
		wish = Vector3.ZERO
	game.tools_ui.travel(game,16)
	p.respawn(d.water+Vector3(10,-2,0))
	await run(6)
	check(p.swimming and p.velocity.y>0,"swim")
	game.tools_ui.travel(game,13)
	var weight = d.counterweight
	weight.position = d.plate.position+Vector3.UP
	var initial = d.door.position.y
	await run(50)
	check(d.door.position.y>initial+1,"gate")
	game.select("solo","")
	await run(8)
	check(game.checkpoint==0 and not game.practice,"ascent")
	quit(int(failed))
