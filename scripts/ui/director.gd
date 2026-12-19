extends RefCounted

const VIEWS = ["За спиной","От первого лица","Левое плечо","Правое плечо","Сбоку","С головы","Напарник"]
const CAPACITY = 900
var mode = 0
var distance = 4.25
var frames = []
var cursor = 0
var sample_time = 0.0
var playback = false
var photo = false
var pos = 0.0
var saved = []
var saved_angles = Vector2.ZERO
var saved_camera
var nodes = []
var actor
var hud_state = []


func reset(g):
	if playback or photo:
		stop(g)
	if is_instance_valid(actor):
		actor.get_node("Rig").suit.head.show()
	actor = null
	mode = 0
	cursor = 0
	frames.clear()
	nodes.clear()
	sample_time = 0.0


func capture(g,dt):
	if g.mode!="solo" or g.tools_ui.frozen or playback or photo:
		return
	sample_time += dt
	if sample_time<1.0/30:
		return
	sample_time = fmod(sample_time,1.0/30)
	var p = g.players[0]
	if nodes.is_empty():
		for n in p.get_node("Rig").get_children():
			if n is Node3D:
				nodes.append(n)
	var sample = [p.position]
	for n in nodes:
		sample.append(n.global_transform)
	if frames.size()<CAPACITY:
		frames.append(sample)
	else:
		frames[cursor] = sample
	cursor = (cursor+1)%CAPACITY


func stop(g):
	if playback and saved.size()==nodes.size():
		for i in nodes.size():
			nodes[i].global_transform = saved[i]
	photo = false
	playback = false
	g.camera.transform = saved_camera
	g.pitch = saved_angles.x
	g.yaw = saved_angles.y
	target(g)
	g.players[0].get_node("Rig").set_physics_process(true)
	PhysicsServer3D.set_active(true)
	for pair in hud_state:
		pair[0].visible = pair[1]
	hud_state.clear()
	g.view_focus_ready = false


func handle(g,e):
	if not g.ui.hud.visible or g.tools_ui.panel.visible or not e is InputEventKey or not e.pressed or e.echo:
		return false
	var key = e.physical_keycode if e.physical_keycode else e.keycode
	if photo or playback:
		if key in [KEY_ESCAPE,KEY_F8,KEY_F9]:
			stop(g)
		elif key==KEY_LEFT or key==KEY_RIGHT:
			pos = clampf(pos+(30 if key==KEY_RIGHT else -30),0,frames.size()-1)
		return true
	match key:
		KEY_V:
			mode = (mode+1)%(7 if g.link else 6)
			g.ui.notify(VIEWS[mode])
		KEY_MINUS,KEY_EQUAL:
			distance = clampf(distance+(0.5 if key==KEY_MINUS else -0.5),1.25,10)
		KEY_F8,KEY_F9:
			if g.mode!="solo" or g.tools_ui.frozen:
				g.ui.notify("Доступно в одиночной игре при работающей симуляции")
				return true
			if key==KEY_F8 and frames.size()<2:
				return true
			photo = key==KEY_F9
			playback = not photo
			saved_camera = g.camera.transform
			saved_angles = Vector2(g.pitch,g.yaw)
			if photo:
				g.pitch = g.camera.rotation.x
				g.yaw = g.camera.rotation.y
				if mode in [1,5]:
					var pivot = g.players[0].position+Vector3.UP*1.35
					g.boom.transform = Transform3D(Basis.IDENTITY,pivot)
					g.boom.motion = g.camera.basis.z*distance
					g.camera.position = pivot+g.boom.motion*g.get_world_3d().direct_space_state.cast_motion(g.boom)[0]
			g.players[0].get_node("Rig").suit.head.show()
			g.players[0].get_node("Rig").set_physics_process(false)
			PhysicsServer3D.set_active(false)
			for n in g.ui.hud.get_children():
				if n is CanvasItem:
					hud_state.append([n,n.visible])
					n.hide()
			saved = []
			for n in nodes:
				saved.append(n.global_transform)
			pos = 0
		_:
			return false
	return true


func cinematic(g,dt):
	if photo:
		g.camera.rotation = Vector3(g.pitch,g.yaw,0)
		var dir = Input.get_vector("left","right","up","down")
		g.camera.position += g.camera.basis*Vector3(dir.x,Input.get_axis("tuck","jump"),dir.y)*dt*6
		return true
	if not playback:
		return false
	var i = int(pos)
	var start = cursor if frames.size()==CAPACITY else 0
	var a = frames[(start+i)%frames.size()]
	var b = frames[(start+mini(i+1,frames.size()-1))%frames.size()]
	for j in nodes.size():
		nodes[j].global_transform = a[j+1].interpolate_with(b[j+1],pos-i)
	var pivot = a[0].lerp(b[0],pos-i)+Vector3.UP
	var offset = Basis.from_euler(Vector3(g.pitch,g.yaw+pos*0.002,0))*Vector3.BACK*distance
	g.boom.transform = Transform3D(Basis.IDENTITY,pivot)
	g.boom.motion = offset
	g.camera.position = pivot+offset*maxf(0.06,g.get_world_3d().direct_space_state.cast_motion(g.boom)[0])
	g.camera.look_at(pivot)
	pos += dt*22.5
	if pos>=frames.size():
		stop(g)
	return true


func target(g):
	if mode==6 and not g.link:
		mode = 0
	var p = g.players[1-g.local] if mode==6 else g.players[g.local]
	if actor!=p and is_instance_valid(actor):
		actor.get_node("Rig").suit.head.show()
	actor = p
	p.get_node("Rig").suit.head.visible = mode not in [1,5] or g.tools_ui.flying
	return p


func eyes(g,p):
	if mode not in [1,5]:
		return
	var head = p.get_node("Rig").suit.head.global_transform
	var rotation = Basis.from_euler(Vector3(g.pitch,g.yaw,0))
	if mode==5:
		rotation = rotation.slerp(head.basis.orthonormalized(),0.55)
	var offset = -rotation.z*0.16
	g.boom.transform = Transform3D(Basis.IDENTITY,head.origin)
	g.boom.motion = offset
	g.camera.global_transform = Transform3D(rotation,head.origin+offset*g.get_world_3d().direct_space_state.cast_motion(g.boom)[0])
