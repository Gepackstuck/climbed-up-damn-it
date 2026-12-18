extends SceneTree
var p
var course
var tick = 0
var jump_at = [-11.3, -16.98, -22.63, -28.18]


func _initialize():
	call_deferred("start")


func start():
	course = preload("res://scripts/levels/course.gd").new()
	root.add_child(course)
	p = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	p.get_node("Rig").build("ff652b")
	p.position = Vector3(0, 0.05, 4)


func _physics_process(dt):
	if not p:
		return false
	tick += 1
	course.advance(dt)
	var z = p.position.z
	var bits = 6 if (z < -2 and z > -5) or z < -30 else 0
	if not jump_at.is_empty() and z <= jump_at[0]:
		jump_at.pop_front()
		bits |= 1
	var pitch = 0.56 if p.grip.count() == 0 and p.grip.mantle <= 0 else -0.85
	p.step(dt, [Vector3.FORWARD, 0, bits, pitch])
	if tick % 30 == 0:
		print(tick, " ", p.position, " ", p.state)
	if p.position.z < -34 and p.is_on_floor() and p.position.y >= 6:
		print("SUMMIT ", tick)
		quit(0)
	elif tick > 660 or p.position.y < -5:
		quit(1)
	return false
