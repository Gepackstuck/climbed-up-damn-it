extends CanvasLayer

const D = preload("res://scripts/levels/district.gd")
const G = preload("res://scripts/geo.gd")
var marker = null
var frozen = false
var single_step = false
var flying = false
var panel = PanelContainer.new()
var selection = 0
var preview = false
var dots = []
var bones = []
const REPLAY = "user://district_run_v1.bin"
const LINKS = [[0,1],[1,2],[3,6],[9,12],[3,4],[4,5],[6,7],[7,8],[9,10],[10,11],[12,13],[13,14]]
var ghost
var ghost_parts = []
var path = []
var recording = false
var stamp = 0.0
var best = []
var record = INF
var sliders = []
var current = -1
var spot


func setup(game):
	layer = 8
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel",game.ui.style("10293bf8",18,22))
	var col = VBoxContainer.new()
	panel.add_child(col)
	game.ui.label(col,"СВОБОДНАЯ ИГРА    /    M   закрыть",21,game.ui.MINT)
	var grid = GridContainer.new()
	grid.columns = 5
	col.add_child(grid)
	for i in D.NAMES.size():
		var b = game.ui.button(grid,"%02d   %s" % [i+1,D.NAMES[i]],travel.bind(game,i),i==0)
		b.add_theme_font_size_override("font_size",15)
		b.custom_minimum_size = Vector2(177,44)
	game.ui.label(col,"K   точка возврата     R   вернуться     F5   камера     F7   траектория и суставы",16)
	game.ui.label(col,"Один игрок     F6   создать     , / .   предмет     T   замедление     P   пауза     N   шаг",16)
	for pair in [["gravity","Гравитация",4,32],["jump","Прыжок",4,15],["body_mass","Масса",40,140]]:
		var line = HBoxContainer.new()
		col.add_child(line)
		var title = game.ui.label(line,pair[1],16)
		title.custom_minimum_size.x = 170
		var bar = HSlider.new()
		line.add_child(bar)
		bar.custom_minimum_size.x = 500
		bar.min_value = pair[2]
		bar.max_value = pair[3]
		bar.step = 0.1
		var readout = game.ui.label(line,"",16)
		bar.value_changed.connect(adjust.bind(game,pair[0],readout))
		sliders.append([bar,pair[0],readout])
	game.ui.button(col,"Закрыть",close.bind(game))
	panel.hide()
	ghost = Node3D.new()
	game.add_child(ghost)
	for link in LINKS:
		ghost_parts.append(G.tube(ghost,Vector3.ZERO,0.16 if link[0]==0 else 0.065,1,"70e3ce"))
	ghost_parts.append(G.ball(ghost,Vector3.ZERO,Vector3.ONE*0.3,"70e3ce"))
	var translucent = G.mat("70e3ce").duplicate()
	translucent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	translucent.albedo_color.a = 0.46
	for part in ghost_parts:
		part.material_override = translucent
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if FileAccess.file_exists(REPLAY):
		var file = FileAccess.open(REPLAY,FileAccess.READ)
		if file and file.get_length()>8 and file.get_length()<5000000:
			var data = file.get_var(false)
			if data is Array and data.size()==2 and data[0] is float and data[1] is Array:
				if data[1].all(func(frame): return frame is PackedVector3Array and frame.size()==15):
					record = data[0]
					best = data[1]
	ghost.hide()
	spot = G.tube(game,Vector3.ZERO,0.59,0.026,"70e3ce")
	spot.hide()
	for i in 31:
		var dot = G.ball(game,Vector3.ZERO,Vector3.ONE*0.09,"f7af35" if i<16 else "70e3ce")
		dot.material_override = dot.material_override.duplicate()
		dot.material_override.no_depth_test = i>=16
		dot.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot.hide()
		dots.append(dot)


func adjust(value,game,key,readout):
	readout.text = "%.1f" % value
	if game.mode == "solo":
		game.players[0].cfg.set(key,value)


func close(game):
	panel.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func resume_physics(game):
	PhysicsServer3D.set_active(true)
	for p in game.players:
		p.get_node("Rig").set_physics_process(true)


func reset(game):
	if frozen:
		resume_physics(game)
	if not game.players.is_empty():
		game.players[0].cfg = preload("res://resources/balance.tres").duplicate()
	panel.hide()
	flying = false
	frozen = false
	single_step = false
	Engine.time_scale = 1
	marker = null
	spot.hide()
	preview = false
	for dot in dots:
		dot.hide()
	ghost.hide()
	recording = false
	path = []
	current = -1
	for mesh in bones:
		mesh.hide()


func travel(game,index):
	if game.mode=="client":
		game.ui.notify("Переезд выбирает хост")
		return
	close(game)
	game.rigging.clear()
	marker = null
	spot.hide()
	flying = false
	recording = false
	ghost.hide()
	game.checkpoint = game.FIRST+index
	for i in game.players.size():
		game.items.release(game.players[i])
		game.players[i].respawn(D.start(index)+Vector3.RIGHT*i)
	game.yaw = 0
	game.pitch = -0.22
	game.elapsed = 0
	game.ui.notify(D.NAMES[index])


func handle(game,e):
	if not game.ui.hud.visible or game.checkpoint < game.FIRST:
		return false
	if not e is InputEventKey or not e.pressed or e.echo:
		return false
	var key = e.physical_keycode if e.physical_keycode else e.keycode
	if panel.visible:
		if key in [KEY_M,KEY_ESCAPE]:
			close(game)
		return true
	var p = game.players[game.local]
	match key:
		KEY_M:
			for entry in sliders:
				entry[0].editable = game.mode=="solo"
				entry[0].value = p.cfg.get(entry[1])
				entry[2].text = "%.1f" % entry[0].value
			panel.show()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			travel(game,posmod(game.checkpoint-game.FIRST+(1 if key==KEY_BRACKETRIGHT else -1),D.NAMES.size()))
		KEY_K:
			if p.is_on_floor() and game.mode!="client":
				marker = p.position+Vector3.UP*0.04
				spot.position = p.position+Vector3.UP*0.015
				spot.show()
				game.ui.notify("Точка возврата сохранена")
		KEY_F5:
			flying = not flying
		KEY_F7:
			preview = not preview
			for dot in dots:
				dot.visible = preview
		KEY_T,KEY_P,KEY_N,KEY_COMMA,KEY_PERIOD,KEY_F6:
			if game.mode!="solo":
				game.ui.notify("Только в одиночной игре")
				return true
			if key==KEY_T:
				Engine.time_scale = 0.25 if Engine.time_scale==1 else 1.0
			elif key==KEY_P:
				frozen = not frozen
				if not frozen:
					resume_physics(game)
				game.ui.notify("N • один шаг    P • продолжить" if frozen else "Симуляция включена")
			elif key==KEY_N:
				single_step = true
			elif key==KEY_F6:
				var d = game.course.district
				if game.course.props.size()-d.dynamic_start<40:
					var at = p.position+Vector3.UP*1.4+Vector3.FORWARD.rotated(Vector3.UP,game.yaw)*3.7
					d.spawn(at,selection)
				else:
					game.ui.notify("Лимит 40 предметов")
			else:
				selection = posmod(selection+(1 if key==KEY_PERIOD else -1),D.KINDS.size())
				game.ui.notify("F6   /   "+D.KINDS[selection])
		_:
			return false
	return true


func view(game,p,dt):
	if game.checkpoint < game.FIRST:
		return false
	if preview:
		var v = p.velocity.slide(Vector3.UP)+Vector3.UP*p.cfg.jump
		for i in 16:
			var t = i*0.075
			dots[i].position = p.position+v*t-Vector3.UP*p.cfg.gravity*t*t*0.5
		var body = p.get_node("Rig").body
		for i in 15:
			dots[16+i].position = body.pos[i]
		while bones.size()<body.links.size():
			var bone = G.tube(game,Vector3.ZERO,0.018,1,"70e3ce")
			bone.material_override = dots[16].material_override
			bones.append(bone)
		for i in body.links.size():
			var link = body.links[i]
			G.span(bones[i],body.pos[link[0]],body.pos[link[1]])
	for bone in bones:
		bone.visible = preview
	if flying:
		game.camera.rotation = Vector3(game.pitch,game.yaw,0)
		var dir = Input.get_vector("left","right","up","down")
		game.camera.position += game.camera.basis*Vector3(dir.x,Input.get_axis("tuck","jump"),dir.y)*dt*18
	return flying


func track(game,p,dt):
	var index = D.zone(p.position)
	if index != current:
		current = index
		game.checkpoint = game.FIRST+index
		recording = false
		ghost.hide()
	if index!=11:
		return
	var z = D.start(index).z-p.position.z
	if z<2:
		recording = false
		ghost.hide()
	elif not recording and z<4:
		stamp = 0
		path = []
		recording = true
	if recording:
		stamp += dt
		if path.size()<18000:
			path.append(PackedVector3Array(p.get_node("Rig").body.pos))
		if path.size() <= best.size():
			var frame = best[path.size()-1]
			for i in LINKS.size():
				G.span(ghost_parts[i],frame[LINKS[i][0]],frame[LINKS[i][1]])
			ghost_parts.back().position = frame[2]
			ghost.show()
		else:
			ghost.hide()
		if z>=74:
			recording = false
			ghost.hide()
			if stamp<record:
				best = path
				record = stamp
				if not game.test_mode:
					var file = FileAccess.open(REPLAY,FileAccess.WRITE)
					if file:
						file.store_var([record,best])
			game.ui.notify("%.2f с    /    рекорд %.2f с" % [stamp,record],5)
