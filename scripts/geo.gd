extends RefCounted

static var materials = {}


static func mat(color):
	if not materials.has(color):
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.roughness = 0.83
		materials[color] = m
	return materials[color]


static func mesh(parent, shape, pos, color):
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = mat(color)
	parent.add_child(node)
	node.position = pos
	return node


static func box(parent, pos, size, color):
	var m = BoxMesh.new()
	m.size = size
	return mesh(parent, m, pos, color)


static func ball(parent, pos, size, color):
	var m = SphereMesh.new()
	m.radial_segments = 12
	m.rings = 6
	var b = mesh(parent, m, pos, color)
	b.scale = size
	return b


static func tube(parent, pos, r, h, color, top = -1.0, sides = 10):
	var m = CylinderMesh.new()
	m.radial_segments = sides
	m.bottom_radius = r
	m.top_radius = r if top < 0 else top
	m.height = h
	return mesh(parent, m, pos, color)


static func span(node, a, b):
	var d = b - a
	if d.length() < 0.0001:
		return
	var y = d.normalized()
	var x = y.cross(Vector3.RIGHT if abs(y.x) < 0.95 else Vector3.UP).normalized()
	node.transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), (a + b) * 0.5)


static func rod(parent, a, b, r, color):
	var obj = tube(parent, Vector3.ZERO, r, 1, color)
	span(obj, a, b)
	return obj
