extends RefCounted
const Rope = preload("res://scripts/physics/rope.gd")
var cables = []
var pending = 0


func clear():
	for cable in cables:
		cable.queue_free()
	cables.clear()
	pending = 0


func handle(g,e):
	if not g.ui.hud.visible or g.mode!="solo" or g.checkpoint<g.FIRST or g.tools_ui.panel.visible:
		return false
	if not e is InputEventKey or not e.pressed or e.echo:
		return false
	var key = e.physical_keycode if e.physical_keycode else e.keycode
	if key not in [KEY_L,KEY_J,KEY_H,KEY_BACKSPACE]:
		return false
	pending = key
	return true


func tick(g,p,dt):
	if pending==KEY_BACKSPACE:
		if cables.size():
			cables.pop_back().queue_free()
	elif pending:
		var origin = p.position+Vector3.UP*1.3
		var heading = -g.camera.global_basis.z
		var query = PhysicsRayQueryParameters3D.create(origin,origin+heading*20,5,[p.get_rid()])
		var hit = g.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit:
			g.ui.notify("Наведитесь на опору или груз в пределах 20 м")
		elif pending==KEY_L and cables.size()>=8:
			g.ui.notify("Уже восемь тросов • Backspace снять последний")
		elif pending==KEY_L:
			var cable = Rope.new()
			g.add_child(cable)
			cable.bind(p,origin,hit.collider,hit.position+hit.normal*0.06)
			cables.append(cable)
			g.ui.notify("Трос   /   U укоротить   I удлинить   J закрепить   H блок")
		elif cables.size():
			var cable = cables.back()
			var point = hit.position+hit.normal*0.08
			if pending==KEY_J:
				cable.hooks[0] = [hit.collider,hit.collider.to_local(point)]
				cable.ray.exclude = [hit.collider.get_rid(),cable.hooks[1][0].get_rid()]
				var far = cable.hooks[1][0].to_global(cable.hooks[1][1])
				cable.reset(point,far,true)
				cable.rest = cable.path(g.get_world_3d().direct_space_state,point,far)+0.2
			elif pending==KEY_H and cable.bends.size()<5:
				cable.bends.push_front([hit.collider,hit.collider.to_local(point),point,true])
				cable.rest = cable.path(g.get_world_3d().direct_space_state,cable.hooks[0][0].to_global(cable.hooks[0][1]),cable.hooks[1][0].to_global(cable.hooks[1][1]))+0.25
	pending = 0
	for i in range(cables.size()-1,-1,-1):
		var cable = cables[i]
		if i==cables.size()-1 and not g.tools_ui.panel.visible:
			var change = int(Input.is_physical_key_pressed(KEY_I))-int(Input.is_physical_key_pressed(KEY_U))
			cable.rest = clampf(cable.rest+change*dt*3.4,0.65,34)
		cable.tick(dt)
		if cable.broken:
			cables.remove_at(i)
			cable.queue_free()
			g.audio.play("crack")
			g.ui.notify("Трос оборвался")
