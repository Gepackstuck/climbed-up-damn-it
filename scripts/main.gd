extends Node3D
const Player = preload("res://scenes/player/player.tscn")
const C = preload("res://scripts/player/controls.gd")
const Link = preload("res://scripts/physics/elastic_link.gd")
const NEUTRAL = [Vector3.ZERO, 0.0, 0]
@onready var course = $Course
@onready var camera = $Camera
var ui = preload("res://scripts/ui/interface.gd").new()
var audio = preload("res://scripts/ui/sound.gd").new()
var prints = []
var print_slot = 0
var dust = CPUParticles3D.new()
var diagnostics = Label.new()
var overlay = preload("res://scripts/ui/performance_overlay.gd").new()
var session = preload("res://scripts/networking/session.gd").new()
var items = preload("res://scripts/physics/items.gd").new()
var players = []
var mode = ""
var local = 0
var link
var checkpoint = 0
const District = preload("res://scripts/levels/district.gd")
var FIRST = preload("res://scripts/ui/interface.gd").NAMES.size()-District.NAMES.size()
var rigging = preload("res://scripts/physics/rigging.gd").new()
var director = preload("res://scripts/ui/director.gd").new()
var tools_ui = preload("res://scripts/ui/explore.gd").new()
var practice = false
var elapsed := 0.0
var won = false
var yaw := 0.0
var pitch := -0.26
var view_pitch := -0.26
var view_distance := 4.42
var view_lead := Vector3.ZERO
var view_drop := 0.0
var view_roll := 0.0
var view_time := 0.0
var shake := 0.0
var clear_distance := 4.42
var boom = PhysicsShapeQueryParameters3D.new()
var view_focus := Vector3.ZERO
var view_focus_ready := false
var physics_ms := 0.0
var simulate_ms := 0.0
var target := []
var correction := Vector3.ZERO
var host_info = ""
var save_data = ConfigFile.new()
var tick = 0
var test_mode = false
var steering: Callable


func _ready():
	boom.shape = SphereShape3D.new()
	boom.shape.radius = 0.17
	boom.collision_mask = 1
	add_child(audio)
	for i in 26:
		var mark = preload("res://scripts/geo.gd").box(self,Vector3.ZERO,Vector3(0.135,0.008,0.28),"587586")
		mark.hide()
		prints.append(mark)
	dust.emitting = false
	dust.one_shot = true
	dust.local_coords = false
	dust.amount = 12
	dust.lifetime = 0.32
	dust.explosiveness = 0.86
	dust.direction = Vector3.UP
	dust.spread = 65
	dust.initial_velocity_min = 0.7
	dust.initial_velocity_max = 2.1
	dust.mesh = BoxMesh.new()
	dust.mesh.size = Vector3.ONE * 0.038
	dust.material_override = StandardMaterial3D.new()
	dust.material_override.vertex_color_use_as_albedo = true
	add_child(dust)
	course.cracked.connect(func(pos):
		if players.size() > local and players[local].position.distance_to(pos) < 14:
			audio.play("crack")
	)
	add_child(session)
	add_child(ui)
	add_child(tools_ui)
	tools_ui.setup(self)
	ui.hud.add_child(overlay)
	ui.hud.add_child(diagnostics)
	diagnostics.position = Vector2(22, 160)
	diagnostics.visible = false
	diagnostics.add_theme_constant_override("outline_size", 5)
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
	Engine.max_fps = [0,60,90,120,144][ui.config.get_value("options","fps",0)]
	get_viewport().scaling_3d_scale = [1.0,0.85,0.70][ui.config.get_value("options","resolution",0)]
	for p in players:
		p.get_node("Rig").suit.customize(ui.config)
	for node in course.get_children():
		if node is DirectionalLight3D:
			node.shadow_enabled = ui.config.get_value("options", "shadows", true)
	get_viewport().msaa_3d = (
		Viewport.MSAA_2X if ui.config.get_value("options", "msaa", true) else Viewport.MSAA_DISABLED
	)
	audio.enabled = ui.config.get_value("options", "sound", true)
	audio.wind.stream_paused = not audio.enabled


func add_player():
	var p = Player.instantiate()
	add_child(p)
	p.get_node("Rig").build("ff652b" if players.is_empty() else "16c9b0")
	p.get_node("Rig").suit.customize(ui.config)
	players.append(p)
	p.grip.grabbed.connect(func(_i): audio.play("grip"))
	p.stumbled.connect(func():
		audio.play("scuff")
		if p.motion.surface=="metal":
			dust.global_position = p.position+Vector3.UP*0.23
			dust.color = Color("ffc14c")
			dust.restart()
			dust.emitting = true
	)
	p.footstep.connect(func():
		if players[local] == p:
			audio.step(p.motion.surface, p.velocity.length())
			if p.motion.surface in ["snow","wet","gravel","ice"]:
				var foot = prints[print_slot]
				foot.position = p.position+Vector3.UP*0.012+Vector3.RIGHT.rotated(Vector3.UP,p.facing)*(0.12 if print_slot%2 else -0.12)
				foot.rotation.y = p.facing
				foot.show()
				print_slot = (print_slot+1)%prints.size()
			if p.motion.surface in ["snow", "gravel", "wet"]:
				dust.global_position = p.position + Vector3.UP * 0.08
				dust.color = Color("ecf6ff") if p.motion.surface == "snow" else (Color("96c9dd") if p.motion.surface == "wet" else Color("ad886a"))
				dust.restart()
				dust.emitting = true
	)
	p.launched.connect(func(): audio.play("launch"))
	p.landed.connect(
		func(speed):
			if speed > 3:
				audio.play("land")
				var strength = clampf((speed - 3.0) / 8.0, 0.0, 1.0)
				if players[local] == p:
					shake = maxf(shake, clampf(strength * 0.11, 0.0, 0.11))
	)
	p.respawn(course.spawn_at(checkpoint) + Vector3.RIGHT * (players.size() - 1) * 1.12)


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
	rigging.clear()
	director.reset(self)
	tools_ui.reset(self)
	for foot in prints:
		foot.hide()
	var free = kind in ["free","free_host"]
	var campus = kind in ["campus", "campus_host"]
	var parkour = kind == "parkour"
	practice = kind == "training" or parkour or campus or free
	if practice:
		kind = "host" if kind in ["campus_host","free_host"] else "solo"
	elapsed = 0.0
	session.stop()
	remove_partner()
	mode = kind
	local = 0
	host_info = ""
	players[0].collision_mask = 7
	players[0].grip.clear()
	ui.timer = 0
	items.release(players[0])
	if course.district.built:
		while course.props.size()>course.district.dynamic_start:
			course.props.pop_back().queue_free()
			course.homes.pop_back()
	checkpoint = (
		clampi(save_data.get_value(kind, "flag", 0), 0, course.spawns.size() - 1)
		if continuing or (kind == "host" and not test_mode)
		else 0
	)
	if free:
		checkpoint = ui.stage.get_selected_id()
		if checkpoint >= FIRST:
			course.district.build(course)
	elif campus:
		checkpoint = course.spawns.size()
	elif parkour:
		checkpoint = course.parkour_stage
	elif practice:
		checkpoint = ui.stage.selected
	won = false
	for i in course.props.size():
		var obj = course.props[i]
		obj.freeze = kind == "client" or (course.district.built and i >= course.district.base_props and checkpoint < FIRST)
		obj.transform = course.homes[i]
		obj.linear_velocity = Vector3.ZERO
		obj.angular_velocity = Vector3.ZERO
	if kind != "solo" and not session.start(address if kind == "client" else ""):
		mode = ""
		ui.show_menu(false, "Не удалось открыть соединение • UDP 28480")
		return
	course.break_times.fill(-1.0)
	for id in course.district.lab.damage:
		course.district.lab.damage[id] = 0.0
	course.district.lab.previous.clear()
	course.district.lab.impact_speed.clear()
	players[0].respawn(course.spawn_at(checkpoint))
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
	if test_mode or mode == "client" or practice:
		return
	save_data.set_value(mode, "flag", 0 if won else checkpoint)
	save_data.set_value(mode, "summit", won)
	save_data.save("user://ascent.cfg")


func _unhandled_input(e):
	if director.handle(self,e) or rigging.handle(self,e) or tools_ui.handle(self,e):
		return
	if e is InputEventKey and e.pressed and e.keycode == KEY_F3:
		overlay.visible = not overlay.visible
		return
	if e is InputEventKey and e.pressed and not e.echo and ui.hud.visible:
		if e.keycode == KEY_F4:
			diagnostics.visible = not diagnostics.visible
		if checkpoint < FIRST and checkpoint >= course.spawns.size() and mode != "client" and e.keycode in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
			var change = 1 if e.keycode == KEY_BRACKETRIGHT else -1
			var first = course.spawns.size()
			checkpoint = first + posmod(checkpoint - first + change, course.campus.starts.size())
			for i in players.size():
				items.release(players[i])
				players[i].respawn(course.spawn_at(checkpoint) + Vector3.RIGHT * i)
			yaw = 0
			pitch = -0.26
			elapsed = 0
			ui.notify(course.campus.HINTS[checkpoint - first])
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
	if ui.hud.visible and not tools_ui.panel.visible and e is InputEventMouseMotion:
		yaw = wrapf(yaw - e.relative.x * 0.003, -PI, PI)
		pitch = clampf(pitch - e.relative.y * 0.003, -1.23, 0.96)


func _process(dt):
	if not ui.hud.visible:
		return
	if director.cinematic(self,dt):
		return
	var p = director.target(self)
	if tools_ui.view(self,p,dt):
		return
	audio.effort(dt, p)
	var fx = ui.config.get_value("options", "motion", true)
	if diagnostics.visible:
		diagnostics.text = "%s  /  %s  /  %.2f м/с\nОпоры %d   ЦМ %s   Ускорение %s\nКисти %.0f / %.0f Н   Трос %.0f%%" % [
			p.vault.kind if p.vault.active else p.state, p.motion.surface, p.velocity.length(),
			p.balance.supports, p.balance.mass_offset.snapped(Vector3.ONE * 0.01), p.motion.drive.snapped(Vector3.ONE * 0.1),
			p.grip.loads[0]*p.cfg.body_mass, p.grip.loads[1]*p.cfg.body_mass, link.tension*100 if link else 0]
	if diagnostics.visible:
		diagnostics.text += "\nПальцы / предплечья / плечи  Л %s  П %s" % [
			(p.grip.fatigue[0]*100).round(),(p.grip.fatigue[1]*100).round()]
	var look = Input.get_vector("look_l", "look_r", "look_u", "look_d")
	yaw = wrapf(yaw - look.x * dt * 2.7, -PI, PI)
	pitch = clampf(pitch - look.y * dt * 2.1, -1.23, 0.96)
	var horizontal = p.velocity.slide(Vector3.UP)
	var speed_ratio = smoothstep(1.0, 10.0, horizontal.length())
	var lead = horizontal.limit_length(9) * (0.025 if p.grip.count() else 0.071)
	view_lead = view_lead.lerp(lead, 1 - exp(-dt * 5.5))
	var sink = p.balance.compression * 0.52 + (0.36 if p.motion.slide_time > 0 else 0.0)
	view_drop = lerpf(view_drop, sink, 1 - exp(-dt * 12))
	var origin = p.get_global_transform_interpolated().origin + p.step_lag
	if p.vault.active:
		origin.y -= p.vault.center_drop * 0.65
	var focus = origin + Vector3.UP * (1.23 - view_drop - [0,0.38,0.53,0.78][p.posture])
	if not view_focus_ready or view_focus.distance_to(focus) > 3.5:
		view_focus = focus
		view_focus_ready = true
	else:
		view_focus = view_focus.lerp(focus, 1 - exp(-dt * 26.0))
	var pivot = view_focus + view_lead if fx else focus
	var viewing_pitch = clampf(pitch, -0.65, 0.27) if p.grip.count() else pitch
	view_pitch = lerpf(view_pitch, viewing_pitch, 1 - exp(-dt * 23))
	var airborne = p.grip.on_bar or p.motion.flight > 0
	camera.fov = lerpf(camera.fov, (76.0 if airborne else 68.0 + speed_ratio * 5.0) if fx else 68.0, 1 - exp(-dt * 6))
	view_distance = lerpf(view_distance, (5.25 if airborne else 4.25 + speed_ratio * 0.48) if fx else 4.25, 1 - exp(-dt * 7))
	var arm = Vector3.BACK * clampf(view_distance+director.distance-4.25,1.1,11)
	if director.mode in [2,3]:
		arm.x = -0.75 if director.mode==2 else 0.75
	if p.grip.count():
		arm.z += 0.55
	var orbit = yaw+PI*0.5 if director.mode==4 else yaw
	var offset = Basis.from_euler(Vector3(view_pitch, orbit, 0)) * arm
	# Sweep the lens volume so that corners cannot clip the near plane.
	boom.transform = Transform3D(Basis.IDENTITY, pivot)
	boom.motion = offset
	var travel = get_world_3d().direct_space_state.cast_motion(boom)
	var limit = maxf(0.16, offset.length() * travel[0])
	clear_distance = minf(limit, lerpf(clear_distance, limit, 1 - exp(-dt * 9)))
	view_time += dt
	shake = lerpf(shake, 0.0, 1 - exp(-dt * 8.5))
	view_roll = lerpf(view_roll, clampf(-p.motion.yaw_speed * 0.011, -0.045, 0.045), 1 - exp(-dt * 8))
	var tremor = Vector3(sin(view_time * 61.0), cos(view_time * 47.0), 0) * (shake if fx else 0)
	camera.position = pivot + offset.normalized() * clear_distance + tremor * 0.55
	camera.rotation = Vector3(view_pitch + tremor.y * 0.9, orbit + tremor.x * 0.45, view_roll if fx else 0.0)
	director.eyes(self,p)
	ui.update(players[local], checkpoint, mode, link != null, won, dt, elapsed, practice)


func receive(frame):
	var first = target.is_empty()
	if frame[5] >= FIRST and not course.district.built:
		course.district.build(course)
		for j in range(course.district.base_props,course.props.size()):
			course.props[j].freeze = true
	practice = frame[5] >= course.parkour_stage
	for j in mini(course.break_times.size(),frame[8].size()):
		course.break_times[j] = frame[8][j]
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
	elapsed = frame[7]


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
	other.grip.on_bar = state[12]
	other.grip.axis = state[13]
	other.grip.effort = state[14]
	other.grip.pump = state[15]
	other.balance.sway = state[16]
	other.motion.roll_time = state[17]
	other.vault.restore(state[18])
	other.buttons = state[19]
	other.motion.bank = state[20]
	other.motion.twist = state[21]
	other.motion.handstand = state[22]
	other.motion.cart_side = state[23]
	other.posture = state[24] if state.size() > 24 else 0
	other.tumble = state[7]
	course.clock = lerpf(course.clock, target[3], 0.12)
	for i in session.prop_frames:
		if i<course.props.size():
			var obj = course.props[i]
			obj.transform = obj.transform.interpolate_with(session.prop_frames[i][1],0.38)
	var p = players[1]
	p.force = p.position.direction_to(other.position) * link.tension * p.cfg.max_force
	p.position += correction * 0.28
	correction *= 0.72
	p.swimming = course.district.in_water(p.position)
	p.step(dt, input)
	session.send_input(input, p.position)


func simulate(dt, input):
	var inputs = [input]
	if mode=="solo" and checkpoint>=FIRST:
		rigging.tick(self,players[0],dt)
	if link:
		inputs.append(session.consume(dt))
		link.solve(players, inputs, dt)
	for i in players.size():
		var p = players[i]
		var grounded = p.is_on_floor()
		p.swimming = course.district.in_water(p.position)
		p.step(dt, inputs[i])
		course.load_support(p)
		if grounded and p.velocity.y > 5:
			audio.play("jump")
		items.update(p, course)
		if p.position.y < (-9 if checkpoint >= FIRST else course.spawn_at(checkpoint).y - 10) or p.pressed & C.RESET:
			items.release(p)
			rigging.clear()
			if checkpoint >= course.spawns.size():
				elapsed = 0
			var at = course.spawn_at(checkpoint) + Vector3.RIGHT * i
			if tools_ui.marker != null and checkpoint >= FIRST:
				at = tools_ui.marker + Vector3.RIGHT*i
			if link and at.distance_to(players[1 - i].position) > p.cfg.limit:
				var buddy = players[1 - i]
				if buddy.is_on_floor():
					at = buddy.position + Vector3.RIGHT * (2 * i - 1)
				else:
					items.release(buddy)
					buddy.respawn(course.spawn_at(checkpoint) + Vector3.RIGHT * (1 - i))
			var counters = [p.motion.flips, p.motion.launches]
			p.respawn(at)
			p.motion.flips = counters[0]
			p.motion.launches = counters[1]
			if i == local:
				yaw = 0
				pitch = -0.26
		if checkpoint >= FIRST:
			if i==0:
				tools_ui.track(self,p,dt)
		elif checkpoint >= course.spawns.size() and p.is_on_floor():
			var delta = p.position - course.campus.BASE
			var lane = roundi(delta.x / course.campus.SPAN)
			if absf(delta.z) < 2 and lane >= 0 and lane < course.campus.starts.size() and absf(delta.x - lane * course.campus.SPAN) < 2:
				checkpoint = course.spawns.size() + lane
			if delta.z < -47 and delta.z > -49 and not p.has_meta("finished_lane"):
				p.set_meta("finished_lane", true)
				ui.notify("Финиш  •  %.2f с    [ / ] следующая станция" % elapsed)
			elif delta.z > -3:
				if p.has_meta("finished_lane"):
					p.remove_meta("finished_lane")
		elif p.is_on_floor() and p.position.y >= 3.9:
			for j in range(checkpoint + 1, course.parkour_stage):
				if p.position.distance_to(course.spawns[j]) < 3.35:
					checkpoint = j
					persist()
					ui.notify("%02d   /   %s" % [j, course.ascent.NAMES[j]])
					audio.play("flag")
	for i in course.props.size():
		var box = course.props[i]
		if box.position.y < -10:
			box.transform = course.homes[i]
			box.linear_velocity = Vector3.ZERO
			box.angular_velocity = Vector3.ZERO
	if (
		not won and not practice
		and players.all(
			func(p): return p.position.distance_to(course.finish_spawn) < 3.45 and p.is_on_floor()
		)
	):
		won = true
		audio.play("win")
		persist()
	if link and tick % 3 == 0:
		session.publish(players, course, link, checkpoint, won, elapsed)


func _physics_process(dt):
	var tick_start = Time.get_ticks_usec()
	tick += 1
	if mode == "" or (mode == "solo" and not ui.hud.visible):
		return
	if director.photo or director.playback:
		return
	if tools_ui.frozen:
		for actor in players:
			actor.get_node("Rig").set_physics_process(tools_ui.single_step)
		PhysicsServer3D.set_active(tools_ui.single_step)
		if not tools_ui.single_step:
			return
	tools_ui.single_step = false
	if session.pending:
		session.age += dt
		if session.age > 10:
			disconnected("Таймаут • проверьте IP и UDP 28480")
		return
	if not won:
		elapsed += dt
	course.advance(dt)
	if checkpoint >= FIRST:
		course.district.advance(course.clock,dt,players)
	var input = (
		C.read(yaw, pitch)
		if not tools_ui.flying and not tools_ui.panel.visible and ui.hud.visible and (get_window().has_focus() or test_mode)
		else NEUTRAL
	)
	if steering.is_valid():
		input = steering.call()
	var sim_start = Time.get_ticks_usec()
	if mode == "client":
		predict(dt, input)
	else:
		simulate(dt, input)
	director.capture(self,dt)
	var sim_end = Time.get_ticks_usec()
	if link:
		link.draw_link(players[0], players[1])
	var tick_end = Time.get_ticks_usec()
	physics_ms = lerpf(physics_ms, (tick_end - tick_start) / 1000.0, 0.25)
	simulate_ms = lerpf(simulate_ms, (sim_end - sim_start) / 1000.0, 0.25)
	overlay.physics_ms = physics_ms
	overlay.simulate_ms = simulate_ms
