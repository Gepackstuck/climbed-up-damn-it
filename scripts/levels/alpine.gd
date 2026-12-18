extends RefCounted
const G = preload("res://scripts/geo.gd")


static func peak(parent, base, radius, height, rng):
	var mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var drift = Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
	var last = []
	var rock = Color(["425677", "506581", "526d85"][rng.randi_range(0, 2)])
	for level in [0.0, 0.45, 0.74, 0.87, 1.0]:
		var ring = []
		for i in 13:
			var dir = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 13)
			var r = radius * (1 - level) * rng.randf_range(0.62, 1.38)
			var y = level if level == 1.0 else level + rng.randf_range(-0.085, 0.085)
			ring.append(dir * r + drift * radius * level + Vector3.UP * height * y)
		if last:
			for i in 13:
				var tint = Color("e1edf6") if level > 0.8 else rock
				mesh.set_color(tint.darkened(rng.randf_range(0, 0.17)))
				for point in [last[i-1], ring[i-1], last[i], last[i], ring[i-1], ring[i]]:
					mesh.add_vertex(point)
		last = ring
	mesh.generate_normals()
	var node = MeshInstance3D.new()
	node.mesh = mesh.commit()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = base


static func gantry(c):
	for side in [-1, 1]:
		var x = 3.64 * side
		G.box(c, Vector3(x, 2.1, -4.25), Vector3(0.24, 4.65, 0.57), "213447")
		for y in [0.32, 3.7, 4.38]:
			G.box(c, Vector3(x, y, -4.25), Vector3(0.35, 0.17, 0.66), "ed5923")
		for z in [-3.6, -0.5, 2.6, 5.7]:
			var foot = Vector3(side * 6.42, 0, z)
			G.tube(c, foot + Vector3.UP * 0.55, 0.062, 1.1, "233b50")
			G.tube(c, foot + Vector3.UP * 1.07, 0.072, 0.14, "ff8b38")
			for h in [0.45, 0.96]:
				G.rod(c, foot + Vector3.UP*h, foot + Vector3(0,h,3.1), 0.028, "233b50")
		var start = Vector3(x, 4.38, -4.25)
		var prev = start
		for i in range(1, 13):
			var t = i / 12.0
			var end = start + Vector3(side*6*t, 3*t - 1.12*sin(PI*t), -3*t)
			G.rod(c, prev, end, 0.025, "233b50")
			G.tube(c, end - Vector3.UP*0.19, 0.015, 0.38, "ff6328" if i%2 else "fff4ce", 0.19, 3)
			prev = end
		G.rod(c, prev, prev - Vector3.UP*20, 0.11, "233b50")
