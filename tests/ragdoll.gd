extends SceneTree


func _initialize():
	call_deferred("start")


func start():
	var player = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	var rig = player.get_node("Rig")
	rig.build("ff652b")
	var body = rig.body
	for frame in 20:
		await physics_frame
	var elbow = body.pos[7]
	var chest = body.pos[1]
	var box = RigidBody3D.new()
	box.gravity_scale = 0
	box.collision_layer = 4
	box.collision_mask = 1
	var collider = CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(0.16, 0.18, 0.18)
	box.add_child(collider)
	box.position = elbow + Vector3.RIGHT * 0.22
	box.linear_velocity = Vector3.LEFT * 2
	root.add_child(box)
	var deflection = 0.0
	var response = 0.0
	for frame in 10:
		await physics_frame
		deflection = maxf(deflection, elbow.x - body.pos[7].x)
		response = maxf(response, chest.distance_to(body.pos[1]))
	print("Elbow ", deflection, " chest ", response, " box ", box.linear_velocity.x)
	if deflection < 0.02 or response < 0.0001 or box.linear_velocity.x <= -1.9:
		quit(1)
		return
	player.state = "fall"
	for frame in 30:
		await physics_frame
	player.state = "idle"
	for frame in 60:
		await physics_frame
	for i in 15:
		if not body.pos[i].is_finite() or body.pos[i].distance_to(body.goals[i]) > 0.15:
			quit(1)
			return
	print("OK recovery")
	quit()
