extends SceneTree
var game
var failed = false
var bits = 0
var wish = Vector3.ZERO
const C = preload("res://scripts/player/controls.gd")


func _initialize():
	call_deferred("start")


func press(code):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = true
	game._unhandled_input(e)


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
	await run(15)
	press(KEY_M)
	check(game.tools_ui.panel.visible,"map")
	game.tools_ui.sliders[0][0].value = 12.0
	check(p.cfg.gravity==12.0,"gravity")
	press(KEY_M)
	press(KEY_F7)
	await run(2)
	check(game.tools_ui.preview,"bones")
	press(KEY_F7)
	press(KEY_P)
	await run(2)
	var elapsed = game.elapsed
	await run(3)
	check(elapsed == game.elapsed,"pause")
	press(KEY_N)
	await run(3)
	check(is_equal_approx(game.elapsed-elapsed,1.0/60),"single step")
	press(KEY_P)
	press(KEY_K)
	wish = Vector3.RIGHT
	await run(35)
	wish = Vector3.ZERO
	bits = C.RESET
	await run(1)
	check(p.position.distance_to(game.tools_ui.marker)<0.15,"return")
	bits = 0
	await run(14)
	press(KEY_F6)
	check(game.course.props.size()==d.dynamic_start+1,"spawn")
	var item = game.course.props.back()
	item.position = p.position+Vector3(0,0.7,-1.2)
	item.sleeping = false
	await run(3)
	bits = C.USE
	await run(1)
	check(p.held==item,"pickup")
	bits = C.WALK|C.FOOT_R
	await run(5)
	check(p.hand_mode==-1 and absf(item.angular_velocity.y)>0.05,"one hand and rotation")
	bits = C.THROW|C.PULL
	await run(1)
	check(not p.held and item.linear_velocity.z < -2,"throw")
	bits = 0
	game.tools_ui.travel(game,0)
	await run(15)
	wish = Vector3.RIGHT
	bits = C.WALK|C.TUCK
	await run(9)
	check(p.motion.handstand>0 and p.motion.cart_side!=0,"cartwheel")
	bits = 0
	wish = Vector3.ZERO
	game.tools_ui.travel(game,11)
	bits = 0
	wish = Vector3.ZERO
	await run(10)
	p.position = d.start(11)+Vector3.FORWARD*2.7
	await run(8)
	p.position = d.start(11)+Vector3.FORWARD*74.2
	await run(2)
	check(game.tools_ui.best.size()>0,"record")
	game.tools_ui.travel(game,11)
	await run(4)
	p.position = d.start(11)+Vector3.FORWARD*2.7
	await run(3)
	check(game.tools_ui.ghost.visible,"ghost playback")
	game.tools_ui.travel(game,12)
	await run(12)
	var spare = game.Player.instantiate()
	root.add_child(spare)
	spare.get_node("Rig").build("16c9b0")
	var board = game.course.props[d.base_props+2]
	p.respawn(board.position+Vector3.BACK*2.95)
	spare.respawn(board.position+Vector3.FORWARD*2.95)
	p.pressed = C.USE
	spare.pressed = C.USE
	game.items.update(p,game.course)
	game.items.update(spare,game.course)
	check(p.held==board and spare.held==board,"shared board")
	game.items.release(spare)
	check(board.is_in_group("carried"),"one carrier left")
	game.items.release(p)
	spare.queue_free()
	game.select("solo","")
	await run(8)
	check(p.cfg.gravity==19.0 and game.course.props.size()==d.dynamic_start,"restore")
	quit(int(failed))
