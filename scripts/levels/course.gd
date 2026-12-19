extends Node3D
const G = preload("res://scripts/geo.gd")
const Alpine = preload("res://scripts/levels/alpine.gd")
const Parkour = preload("res://scripts/levels/parkour.gd")
const INK = "1b344c"
const STEEL = "334e61"
const PAINT = "f56b30"
const EDGE = "fff1cf"
const TEAL = "148a88"
var ascent = preload("res://scripts/levels/ascent.gd").new()
var spawns = [Vector3(0, 0.06, 4), Vector3(0, 4.06, -9), Vector3(0, 4.06, -22)]
signal cracked(pos)
var supports = []
var break_times = []
var sweepers = []
var props = []
var homes = []
var swing_speed := 0.0
var swing_offset := 0.0
var swing: AnimatableBody3D
var clock := 0.0
var finish_spawn = Vector3.ZERO
var district = preload("res://scripts/levels/district.gd").new()
var campus = preload("res://scripts/levels/campus.gd").new()
var parkour_stage := 0


func spawn_at(index):
	if index >= spawns.size()+campus.starts.size():
		return district.start(index-spawns.size()-campus.starts.size())
	return spawns[index] if index < spawns.size() else campus.starts[index - spawns.size()]


func block(top, size, color, body = StaticBody3D.new()):
	body.position = top - Vector3.UP * size.y / 2
	add_child(body)
	var col = CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	body.add_child(col)
	var surface = G.box(body, Vector3.ZERO, size, color)
	if size.x >= 1.5 and size.z >= 1.4:
		var material = ShaderMaterial.new()
		material.shader = preload("res://scripts/levels/panel.gdshader")
		material.set_shader_parameter("paint", Color(color))
		material.set_shader_parameter("extent", size)
		surface.material_override = material
	body.add_to_group("grip")
	return body


func deck(top, w, d, h = 0.56, color = "678393"):
	var body = block(top, Vector3(w, h, d), color)
	for s in [-1, 1]:
		G.box(body, Vector3(0, h / 2 - 0.09, s * d / 2), Vector3(w + 0.02, 0.18, 0.04), PAINT)
		G.box(body, Vector3(s * (w / 2 - 0.14), h / 2 + 0.005, 0), Vector3(0.08, 0.01, d), EDGE)
	return body


func parkour_vault(top, size, color, kind, caption):
	var body = block(top, size, color)
	body.set_meta("vault_kind", kind)
	G.box(
		body,
		Vector3(0, size.y * 0.5 + 0.016, 0),
		Vector3(size.x + 0.08, 0.032, size.z + 0.06),
		EDGE
	)
	for s in [-1, 1]:
		for x in [-size.x * 0.5 + 0.22, size.x * 0.5 - 0.22]:
			G.box(
				body,
				Vector3(x, 0, s * (size.z * 0.5 + 0.008)),
				Vector3(0.10, size.y * 0.82, 0.022),
				INK
			)
	var front = top.z + size.z * 0.5
	arrow(Vector3(top.x, top.y - size.y + 0.014, front + 0.62), self)
	sign_at(Vector3(top.x - 2.72, top.y + 0.62, top.z), caption, 0.27)
	return body


func arrow(pos, parent = self):
	for s in [-1, 1]:
		G.box(parent, pos - parent.position + Vector3(s * 0.25, 0.012, 0), Vector3(0.68, 0.02, 0.14), EDGE).rotation.y = (
			-s * 0.62
		)


func flag(pos):
	G.tube(self, pos + Vector3.UP * 1.35, 0.045, 2.7, INK)
	G.box(self, pos + Vector3(0.57, 2.29, 0), Vector3(1.14, 0.67, 0.06), PAINT)
	G.box(self, pos + Vector3(0.18, 2.29, 0), Vector3(0.1, 0.68, 0.08), EDGE)


func station(pos, index):
	G.tube(self, pos + Vector3.UP * 0.009, 1.31, 0.018, EDGE, 1.31, 32)
	G.tube(self, pos + Vector3.UP * 0.021, 1.20, 0.015, TEAL, 1.20, 32)
	flag(pos + Vector3(-1.72, 0, 0))
	sign_at(pos + Vector3(-1.72, 1.54, 0.06), index, 0.42)


func sign_at(pos, value, size):
	var label = Label3D.new()
	label.visibility_range_end = 45
	label.text = value
	label.font_size = 96
	label.pixel_size = size / 96
	label.outline_size = 9
	label.outline_modulate = Color(INK)
	add_child(label)
	label.position = pos


func crate(pos):
	var box = block(pos + Vector3.UP * 0.39, Vector3.ONE * 0.78, "ea923f", RigidBody3D.new())
	box.remove_from_group("grip")
	box.collision_layer = 4
	box.collision_mask = 7
	box.mass = [2.0, 7.0, 16.0][props.size() % 3]
	box.continuous_cd = true
	var label = Label3D.new()
	label.text = "%d КГ" % int(box.mass)
	label.pixel_size = 0.0032
	label.font_size = 32
	label.outline_modulate = Color(INK)
	label.position = Vector3(0, 0, 0.396)
	label.visibility_range_end = 12
	box.add_child(label)
	for x in [-0.24, 0.24]:
		G.box(box, Vector3(x, 0, 0), Vector3(0.09, 0.8, 0.8), INK)
	props.append(box)
	homes.append(box.transform)


func _ready():
	scenery()
	Alpine.gantry(self)
	deck(Vector3(0, 0, 2), 13, 12, 2)
	block(Vector3(2.85, 0.21, 0.4), Vector3(1.9, 0.21, 0.23), PAINT)
	for z in [2, -0.5, -2.8]:
		arrow(Vector3(0, 0, z))
	for x in [-1.46, 1.46]:
		for z in range(-3, 8, 2):
			G.box(self, Vector3(x, 0.009, z), Vector3(0.06, 0.018, 0.98), EDGE)
	for x in [-3.35, 3.35]:
		G.box(self, Vector3(x, 2, -3.96), Vector3(0.14, 4, 0.09), PAINT)
		for y in range(1, 4):
			G.box(self, Vector3(x, y, -3.90), Vector3(0.30, 0.063, 0.04), EDGE)
	for i in 3:
		crate(Vector3(-2.3 - i * 1.03, 0.44, 2 - i * 1.22))
		deck(Vector3(3.1 + i, 0.54 * (i + 1), 3), 1, 2, 0.54 * (i + 1))
	deck(Vector3(0, 4, -7.5), 7, 7, 6, "37697a")
	parkour_vault(Vector3(0, 4.72, -6.2), Vector3(3.8, 0.72, 0.24), PAINT, "speed", "SPEED")
	parkour_vault(Vector3(0, 4.84, -7.72), Vector3(3.8, 0.84, 0.62), TEAL, "kong", "KONG")
	parkour_vault(Vector3(0, 4.58, -9.55), Vector3(3.8, 0.58, 0.8), "b05a2e", "dash", "DASH")
	for x in [-3.24, -1.62, 0, 1.62, 3.24]:
		G.box(self, Vector3(x, 1.87, -3.98), Vector3(0.055, 3.74, 0.04), STEEL)
	for y in [1.0, 1.68, 2.36]:
		for s in [-1, 1]:
			G.box(self, Vector3(s * 0.25, y, -3.94), Vector3(0.68, 0.14, 0.05), EDGE).rotation.z = (
				-s * 0.62
			)
	sign_at(Vector3(-2.38, 2.69, -3.92), "04 M", 0.39)
	for i in 4:
		deck(Vector3(4.63, 1.0 + i, -1.65 - i * 1.8), 2.25, 1.8, 1.2)
		deck(Vector3(-4.42, 0.85 + i, -2.3 - i * 2.15), 1.75, 1.48)
	sweeper(Vector3(4.63, 2, -3.45), 1.83)
	station(Vector3(0, 4, -9), "01")
	for i in 3:
		var z = -12.0 - i * 3.0
		var plank = deck(Vector3(0, 4, z), 3.2, 2.6 if i == 1 else 2.0, 0.24, "ab6442")
		fragile(plank)
		for j in 4:
			G.box(plank, Vector3(0, 0.132, -0.74 + j * 0.5), Vector3(3.18, 0.025, 0.47), "d98b52")
	for x in [-2.4, 2.4]:
		deck(Vector3(x, 4, -15.5), 0.46, 9, 0.48, STEEL)
	deck(Vector3(0, 4, -22), 6, 4)
	station(Vector3(0, 4, -22), "02")
	swing = block(Vector3(0, 4, -26.7), Vector3(4.6, 0.35, 3.9), PAINT, AnimatableBody3D.new())
	G.box(self, Vector3(0, 10, -26.7), Vector3(12, 0.4, 0.5), STEEL)
	for x in [-2.18, 2.18]:
		for z in [-1.8, 1.8]:
			G.tube(swing, Vector3(x, 3, z), 0.038, 6, INK)
	for x in [-5.7, 5.7]:
		G.box(self, Vector3(x, 1, -26.7), Vector3(0.45, 18, 0.45), STEEL)
	deck(Vector3(0, 4, -30.8), 6, 3.4)
	deck(Vector3(0, 6, -35.5), 7, 6, 4, TEAL)
	ascent.build(self)
	finish_spawn = spawns.back()
	Parkour.build(self)
	parkour_stage = spawns.size() - 1
	limit_visibility(self)
	var first = get_child_count()
	campus.build(self)
	for i in range(first, get_child_count()):
		var node = get_child(i)
		if node is MeshInstance3D:
			node.visibility_range_end = 145
		for mesh in node.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = 128
	arrow(Vector3(0, 4, -31.65))


func limit_visibility(parent):
	for child in parent.get_children():
		if child is MeshInstance3D:
			child.visibility_range_end = (
				115 if child.get_aabb().size.length() > 6 or child.scale.length() > 9 else 62
			)
		limit_visibility(child)


func advance(dt):
	campus.advance(clock + dt)
	ascent.advance(clock + dt)
	clock += dt
	hazards()
	swing_speed -= (swing_offset * 4.2 + swing_speed * 1.15) * dt
	swing_offset = clampf(swing_offset + swing_speed * dt, -0.75, 0.75)
	var x = sin(clock * 1.42) * 1.48 + swing_offset
	swing.position = Vector3(x, 3.825 + x*x / 12, -26.7)
	swing.rotation.z = asin(x / 6)


func scenery():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("195caa")
	sky.sky_horizon_color = Color("ffe3c3")
	sky.ground_horizon_color = Color("ffe3c3")
	sky.ground_bottom_color = Color("7ebaca")
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d9efff")
	e.ambient_light_energy = 0.34
	e.fog_enabled = true
	e.fog_density = 0.0075
	e.fog_sky_affect = 0.24
	sky.sky_curve = 0.16
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.12
	e.tonemap_white = 3.2
	e.fog_light_color = Color("adc4dc")
	env.environment = e
	add_child(env)
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-34, -52, 0)
	sun.light_color = Color("ffe1bb")
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 46
	var rng = RandomNumberGenerator.new()
	rng.seed = 72
	for i in 46:
		var a = i * 2.4
		var r = rng.randf_range(42, 112)
		var base = Vector3(cos(a) * r, -33, sin(a) * r - 14)
		if base.x > 78:
			continue
		if absf(base.x) < 29 and base.z < -25:
			base.x = 36 if base.x > 0 else -36
		if (
			absf(base.x - Parkour.ORIGIN.x) < 30.0
			and base.z > Parkour.ORIGIN.z - 76.0
			and base.z < Parkour.ORIGIN.z + 14.0
		):
			continue
		var h = rng.randf_range(26, 65)
		var w = rng.randf_range(10, 26)
		Alpine.peak(self, base, w * 1.48, h, rng)
	for point in spawns:
		for side in [-1, 1]:
			var base = point + Vector3(side * rng.randf_range(46, 74), -44, -15)
			Alpine.peak(self, base, 32, rng.randf_range(48, 77), rng)
			for j in 4:
				G.ball(self, point + Vector3(side*rng.randf_range(13,44), -14, -j*9), Vector3(32, 6, 20), "dae6ef")
	for i in 58:
		var pos = Vector3(
			rng.randf_range(-60, 60), rng.randf_range(-19, -11), rng.randf_range(-65, 35)
		)
		G.ball(self, pos, Vector3(23, 5, 14), "e1eff0")


func fragile(body):
	body.set_meta("fragile", supports.size())
	supports.append([body, body.position])
	break_times.append(-1.0)
	var size = body.get_child(0).shape.size
	for x in [-1, 1]:
		for z in [-0.36, 0, 0.36]:
			G.box(body, Vector3(x * (size.x / 2 - 0.21), size.y / 2 + 0.032, z), Vector3(0.29, 0.02, 0.14), "ffbf32").rotation.y = 0.55


func load_support(p):
	for i in p.get_slide_collision_count():
		var hit = p.get_slide_collision(i)
		if hit.get_collider() == swing and hit.get_normal().y > 0.7:
			var lever = p.position.x - swing.position.x
			swing_speed += clampf((p.incoming.x - p.velocity.x) * 0.11 + lever * maxf(0, -p.incoming.y) * 0.035, -1.3, 1.3)
		var id = hit.get_collider().get_meta("fragile", -1)
		if id >= 0 and not hit.get_collider().has_meta("capacity") and hit.get_normal().y > 0.7 and break_times[id] < 0:
			break_times[id] = clock


func sweeper(top, width):
	var body = block(top + Vector3.UP * 0.76, Vector3(1.76, 0.55, 0.42), PAINT, AnimatableBody3D.new())
	body.add_to_group("sweeper")
	body.remove_from_group("grip")
	for x in [-0.72, -0.46, 0.46, 0.72]:
		G.box(body, Vector3(x, 0, 0), Vector3(0.12, 0.56, 0.43), INK)
	G.box(self, top, Vector3(width * 2 + 1, 0.05, 0.23), INK)
	sweepers.append([body, body.position, width])


func hazards():
	for entry in sweepers:
		entry[0].position = entry[1] + Vector3.RIGHT * entry[2] * sin(clock * 2.45)
	for i in supports.size():
		var body = supports[i][0]
		var age = clock - break_times[i] if break_times[i] >= 0 else -1.0
		if age < 0 and body.collision_layer and body.position==supports[i][1] and body.rotation.z==0:
			continue
		if age > 5.2:
			break_times[i] = -1.0
			age = -1.0
		var falling = age >= 1.25
		if falling and body.collision_layer:
			cracked.emit(body.position)
		body.collision_layer = 0 if falling else 1
		body.visible = not falling if body.has_meta("material_id") else age < 2.6
		var drop = maxf(0, age - 1.25)
		body.position = supports[i][1] + Vector3.DOWN * 13 * drop * drop
		body.rotation.z = drop * 1.8 if falling else (sin(age * 44) * 0.039 if age >= 0 else 0.0)
