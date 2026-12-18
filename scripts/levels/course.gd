extends Node3D
const G = preload("res://scripts/geo.gd")
const INK = "1b344c"
const STEEL = "334e61"
const PAINT = "f56b30"
const EDGE = "fff1cf"
const TEAL = "148a88"
var ascent = preload("res://scripts/levels/ascent.gd").new()
var spawns = [Vector3(0, 0.06, 4), Vector3(0, 4.06, -9), Vector3(0, 4.06, -22)]
var props = []
var homes = []
var swing: AnimatableBody3D
var clock := 0.0


func block(top, size, color, body = StaticBody3D.new()):
	body.position = top - Vector3.UP * size.y / 2
	add_child(body)
	var col = CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	body.add_child(col)
	G.box(body, Vector3.ZERO, size, color)
	body.add_to_group("grip")
	return body


func deck(top, w, d, h = 0.56, color = "678393"):
	var body = block(top, Vector3(w, h, d), color)
	for s in [-1, 1]:
		G.box(body, Vector3(0, h / 2 - 0.09, s * d / 2), Vector3(w + 0.02, 0.18, 0.04), PAINT)
		G.box(body, Vector3(s * (w / 2 - 0.14), h / 2 + 0.005, 0), Vector3(0.08, 0.01, d), EDGE)
	return body


func arrow(pos):
	for s in [-1, 1]:
		G.box(self, pos + Vector3(s * 0.25, 0.012, 0), Vector3(0.68, 0.02, 0.14), EDGE).rotation.y = (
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
	box.mass = 2
	box.continuous_cd = true
	for x in [-0.24, 0.24]:
		G.box(box, Vector3(x, 0, 0), Vector3(0.09, 0.8, 0.8), INK)
	props.append(box)
	homes.append(box.transform)


func _ready():
	scenery()
	deck(Vector3(0, 0, 2), 13, 12, 2)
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
	station(Vector3(0, 4, -9), "01")
	for i in 3:
		var z = -12.0 - i * 3.0
		deck(Vector3(0, 4, z), 2.6, 2.0, 0.24, "ab6442")
		for j in 4:
			G.box(self, Vector3(0, 4.012, z - 0.74 + j * 0.5), Vector3(2.58, 0.025, 0.47), "d98b52")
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
	limit_visibility(self)
	arrow(Vector3(0, 4, -31.65))


func limit_visibility(parent):
	for child in parent.get_children():
		if child is MeshInstance3D:
			child.visibility_range_end = (
				115 if child.get_aabb().size.length() > 6 or child.scale.length() > 9 else 62
			)
		limit_visibility(child)


func advance(dt):
	ascent.advance(clock + dt)
	clock += dt
	swing.position = Vector3(sin(clock * 1.42) * 1.48, 3.825, -26.7)


func scenery():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("2778b0")
	sky.sky_horizon_color = Color("b3d8e6")
	sky.ground_horizon_color = Color("b3d8e6")
	sky.ground_bottom_color = Color("7ebaca")
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d9efff")
	e.ambient_light_energy = 0.40
	e.fog_enabled = true
	e.fog_density = 0.006
	e.fog_light_color = Color("aacbdd")
	env.environment = e
	add_child(env)
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-51, -32, 0)
	sun.light_energy = 0.54
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 46
	var rng = RandomNumberGenerator.new()
	rng.seed = 72
	for i in 46:
		var a = i * 2.4
		var r = rng.randf_range(42, 112)
		var base = Vector3(cos(a) * r, -33, sin(a) * r - 14)
		if absf(base.x) < 29 and base.z < -25:
			base.x = 36 if base.x > 0 else -36
		var h = rng.randf_range(26, 65)
		var w = rng.randf_range(10, 26)
		G.tube(
			self,
			base + Vector3.UP * h * 0.5,
			w,
			h,
			["41718b", "457d92", "548592"][i % 3],
			w * 0.24,
			6
		)
		G.tube(self, base + Vector3.UP * h * 1.065, w * 0.245, h * 0.13, "e6f7fa", w * 0.05, 6)
	for i in 58:
		var pos = Vector3(
			rng.randf_range(-60, 60), rng.randf_range(-19, -11), rng.randf_range(-65, 35)
		)
		G.ball(self, pos, Vector3(23, 5, 14), "e1eff0")
