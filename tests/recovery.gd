extends SceneTree
const C = preload("res://scripts/player/controls.gd")
var p
var failed = false

func _initialize():
	call_deferred("start")

func run(n,bits):
	for i in n:
		await physics_frame
		p.step(1.0/60,[Vector3.ZERO,0,bits,0])

func check(ok,label):
	failed = failed or not ok
	print("OK " if ok else "FAIL ",label," stamina=",p.grip.stamina)

func start():
	var course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.respawn(Vector3(0,1.5,-3.48))
	p.grip.cooldown = 0
	var both = C.LEFT | C.RIGHT
	await run(40,both)
	p.grip.stamina = 0.2
	p.grip.fatigue.fill(Vector3.ONE*0.7)
	await run(60,both)
	check(p.grip.stamina>0.44 and p.grip.count()==2,"one second")
	await run(120,both)
	check(p.grip.stamina>=0.99 and p.grip.fatigue[0].length()<0.1,"three seconds")
	p.grip.stamina = 0.6
	await run(15,both | C.PULL)
	check(p.grip.stamina<0.6,"pull")
	await run(36,both)
	check(p.grip.stamina>0.64,"released pull")
	p.grip.stamina = 0.6
	p.grip.surfaces[0].add_to_group("slippery")
	await run(30,both)
	check(p.grip.stamina<0.6,"ice")
	p.grip.surfaces[0].remove_from_group("slippery")
	await run(12,C.LEFT)
	check(p.grip.stamina<0.56,"one hand")
	quit(int(failed))
