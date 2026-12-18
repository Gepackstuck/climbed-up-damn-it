extends Node3D
const Player = preload("res://scenes/player/player.tscn")
const C = preload("res://scripts/player/controls.gd")
const Link = preload("res://scripts/physics/elastic_link.gd")
const NEUTRAL = [Vector3.ZERO, 0.0, 0]
@onready var course = $Course
@onready var camera = $Camera
var ui = preload("res://scripts/ui/interface.gd").new()
var audio = preload("res://scripts/ui/sound.gd").new()
var session = preload("res://scripts/networking/session.gd").new()
var items = preload("res://scripts/physics/items.gd").new()
var players = []
var mode = ""
var local = 0
var link
var checkpoint = 0
var won = false
var yaw := 0.0
var pitch := -0.26
var target := []
var correction := Vector3.ZERO
var host_info = ""
var save_data = ConfigFile.new()
var tick = 0
var test_mode = false
var steering: Callable


func _ready():
	add_child(audio)
	add_child(session)
	add_child(ui)
	ui.selected.connect(select)
	ui.changed.connect(options)
	session.joined.connect(add_partner)
	session.lost.connect(disconnected)
	session.received.connect(receive)
	save_data.load("user://ascent.cfg")
	if save_data.get_value("solo", "flag", 0) > 0:
		ui.resume.visible = true
		ui.resume.text = "Продолжить с флага"
		ui.resume.grab_focus()
	options()
	add_player()
	camera.position = Vector3(7, 5.1, 10)
	camera.look_at(Vector3(-2, 1.58, -3))


func options():
	for node in course.get_children():
		if node is DirectionalLight3D:
			node.shadow_enabled = ui.config.get_value("options", "shadows", true)
	get_viewport().msaa_3d = (
		Viewport.MSAA_2X if ui.config.get_value("options", "msaa", true) else Viewport.MSAA_DISABLED
	)
	audio.enabled = ui.config.get_value("options", "sound", true)


func add_player():
	var p = Player.instantiate()
	add_child(p)
	p.get_node("Rig").build("ff652b" if players.is_empty() else "16c9b0")
	players.append(p)
	p.grip.grabbed.connect(func(_i): audio.play("grip"))
	p.landed.connect(
		func(speed):
			if speed > 3:
				audio.play("land")
	)
	p.respawn(course.SPAWNS[checkpoint] + Vector3.RIGHT * (players.size() - 1) * 1.12)


func add_partner():
	if players.size() > 1:
		return
	add_player()
	link = Link.new()
	add_child(link)
	if mode == "host":
		var anchor = players[0]
		var offset = Vector3.RIGHT * 1.05
		if anchor.test_move(anchor.transform, offset):
			offset = -offset
		players[1].respawn(anchor.position + offset)
		ui.notify("Напарник подключился")
		print("HOST connected")


func remove_partner():
	if link:
		link.queue_free()
		link = null
		var p = players.pop_back()
		items.release(p)
		p.queue_free()
		players[0].tied = false
	target = []
	correction = Vector3.ZERO


func disconnected(reason):
	remove_partner()
	if mode == "host":
		ui.notify(reason)
	else:
		session.stop()
		mode = ""
		local = 0
		ui.show_menu(false, reason)


func select(kind, address):
	var continuing = kind == "resume"
	if continuing and mode != "":
		ui.play()
		return
	if continuing:
		kind = "solo"
	session.stop()
	remove_partner()
	mode = kind
	local = 0
	host_info = ""
	players[0].collision_mask = 7
	players[0].grip.clear()
	ui.timer = 0
	items.release(players[0])
	checkpoint = (
		clampi(save_data.get_value(kind, "flag", 0), 0, 2)
		if continuing or (kind == "host" and not test_mode)
		else 0
	)
	won = false
	for i in course.props.size():
		var obj = course.props[i]
		obj.freeze = kind == "client"
		obj.transform = course.homes[i]
		obj.linear_velocity = Vector3.ZERO
		obj.angular_velocity = Vector3.ZERO
	if kind != "solo" and not session.start(address if kind == "client" else ""):
		mode = ""
		ui.show_menu(false, "Не удалось открыть соединение • UDP 28480")
		return
	players[0].respawn(course.SPAWNS[checkpoint])
	yaw = 0
	pitch = -0.26
	ui.resume.text = "Продолжить"
	if kind == "client":
		local = 1
		add_partner()
		players[0].collision_mask = 0
		ui.show_menu(false, "Подключение к " + address + "…   Esc — отмена")
		return
	ui.play()
	if kind == "host":
		var addresses = []
		for ip in IP.get_local_addresses():
			if (
				"." in ip
				and not ":" in ip
				and not ip.begins_with("127.")
				and not ip.begins_with("169.254.")
			):
				addresses.append(ip)
		host_info = "UDP 28480  •  Локальный IP\n" + ", ".join(addresses)
		ui.notify("Ждём напарника   /   " + host_info, 8)
	if not continuing:
		persist()


func persist():
	if test_mode or mode == "client":
		return
	save_data.set_value(mode, "flag", 0 if won else checkpoint)
	save_data.set_value(mode, "summit", won)
	save_data.save("user://ascent.cfg")


func _unhandled_input(e):
	if e.is_action_pressed("menu"):
		if session.pending:
			disconnected("Подключение отменено")
		elif mode != "":
			if ui.menu.visible:
				ui.play()
			else:
				ui.show_menu(
					true,
					(
						host_info
						if mode == "host"
						else ("Онлайн • игра продолжается" if mode == "client" else "Пауза")
					)
				)
		return
	if ui.hud.visible and e is InputEventMouseMotion:
		yaw = wrapf(yaw - e.relative.x * 0.003, -PI, PI)
		pitch = clampf(pitch - e.relative.y * 0.003, -1.23, 0.96)


func _process(dt):
	if not ui.hud.visible:
		return
	var p = players[local]
	var look = Input.get_vector("look_l", "look_r", "look_u", "look_d")
	yaw = wrapf(yaw - look.x * dt * 2.7, -PI, PI)
	pitch = clampf(pitch - look.y * dt * 2.1, -1.23, 0.96)
	var pivot = p.position + Vector3.UP * 1.35
	var offset = Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.BACK * 4.85
	var hit = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(pivot, pivot + offset, 1)
	)
	if hit:
		offset = offset.normalized() * maxf(0.16, pivot.distance_to(hit.position) - 0.2)
	camera.position = pivot + offset
	camera.rotation = Vector3(pitch, yaw, 0)
	ui.update(p, checkpoint, mode, link != null, won, dt)


func receive(frame):
	var first = target.is_empty()
	target = frame
	var mine = frame[1][1]
	var p = players[1]
	var error = mine[0] - session.history.get(frame[0], p.position)
	if not first and p.velocity.y < 0 and mine[1].y > 2 and error.y > 0.2:
		p.velocity.y = mine[1].y
	if first or error.length() > 1.6:
		p.respawn(mine[0])
		p.velocity = mine[1]
		correction = Vector3.ZERO
	else:
		correction = error
	p.grip.stamina = mine[6]
	p.tumble = mine[7]
	p.tied = mine[8]
	p.carrying = mine[9]
	if first:
		ui.play()
		print("CLIENT received world")
		players[0].position = frame[1][0][0]
		course.clock = frame[3]
	if frame[6] and not won:
		audio.play("win")
	if frame[5] != checkpoint:
		ui.notify("Контрольная точка %02d" % frame[5])
	checkpoint = frame[5]
	won = frame[6]
	link.tension = frame[4]


func predict(dt, input):
	if target.is_empty():
		return
	var other = players[0]
	var state = target[1][0]
	other.position = other.position.lerp(state[0], 0.35)
	other.velocity = state[1]
	other.facing = lerp_angle(other.facing, state[2], 0.35)
	other.roll = state[3]
	other.state = state[4]
	other.grip.points = state[5]
	other.tied = state[8]
	other.previous = state[10]
	other.aim = state[11]
	course.clock = lerpf(course.clock, target[3], 0.12)
	for i in course.props.size():
		var obj = course.props[i]
		obj.transform = obj.transform.interpolate_with(target[2][i], 0.38)
	var p = players[1]
	p.force = p.position.direction_to(other.position) * link.tension * p.cfg.max_force
	p.position += correction * 0.28
	correction *= 0.72
	p.step(dt, input)
	session.send_input(input, p.position)


func simulate(dt, input):
	var inputs = [input]
	if link:
		inputs.append(session.consume(dt))
		link.solve(players, inputs, dt)
	for i in players.size():
		var p = players[i]
		var grounded = p.is_on_floor()
		p.step(dt, inputs[i])
		if grounded and p.velocity.y > 5:
			audio.play("jump")
		items.update(p, course)
		if p.position.y < -6 or p.pressed & C.RESET:
			items.release(p)
			var at = course.SPAWNS[checkpoint] + Vector3.RIGHT * i
			if link and at.distance_to(players[1 - i].position) > p.cfg.limit:
				var buddy = players[1 - i]
				if buddy.is_on_floor():
					at = buddy.position + Vector3.RIGHT * (2 * i - 1)
				else:
					items.release(buddy)
					buddy.respawn(course.SPAWNS[checkpoint] + Vector3.RIGHT * (1 - i))
			p.respawn(at)
			if i == local:
				yaw = 0
				pitch = -0.26
		if p.is_on_floor() and p.position.y >= 3.9:
			for j in range(checkpoint + 1, course.SPAWNS.size()):
				if p.position.distance_to(course.SPAWNS[j]) < 2.48:
					checkpoint = j
					persist()
					ui.notify("Контрольная точка %02d" % j)
					audio.play("flag")
	for i in course.props.size():
		var box = course.props[i]
		if box.position.y < -10:
			box.transform = course.homes[i]
			box.linear_velocity = Vector3.ZERO
			box.angular_velocity = Vector3.ZERO
	if (
		not won
		and players.all(
			func(p): return p.position.z < -33.5 and p.position.y > 5.9 and p.is_on_floor()
		)
	):
		won = true
		audio.play("win")
		persist()
	if link and tick % 3 == 0:
		session.publish(players, course, link, checkpoint, won)


func _physics_process(dt):
	tick += 1
	if mode == "" or (mode == "solo" and not ui.hud.visible):
		return
	if session.pending:
		session.age += dt
		if session.age > 10:
			disconnected("Таймаут • проверьте IP и UDP 28480")
		return
	course.advance(dt)
	var input = (
		C.read(yaw, pitch)
		if ui.hud.visible and (get_window().has_focus() or test_mode)
		else NEUTRAL
	)
	if steering.is_valid():
		input = steering.call()
	if mode == "client":
		predict(dt, input)
	else:
		simulate(dt, input)
	if link:
		link.draw_link(players[0], players[1])
