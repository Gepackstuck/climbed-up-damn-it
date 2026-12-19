extends RefCounted
const G = preload("res://scripts/geo.gd")
const INK = "162231"
const LEATHER = "593f36"
const STEEL = "a7bdc0"
const STRAP = "334057"
const CREAM = "f0e2bf"
const GOLD = "ffb329"
const SKIN = "b86a46"
var pelvis = Node3D.new()
var jacket = Node3D.new()
var head = Node3D.new()
var straps = []
var fingers = []
var soles = []
var limbs = []
var ends = []
var shoulders = []
var joints = []
var kit = Node3D.new()
var eyes = []
var gear = []
var hair = []
var tinted = []
var shell = ShaderMaterial.new()
var wetness = 0.0
var dirt = 0.0
var blink = 0.0
var base_color


func customize(config):
	var dye = [base_color,"198272","4266bd","b93a56","e3a72d"][config.get_value("options","dye",0)]
	shell.set_shader_parameter("dye",Color(dye))
	shell.set_shader_parameter("width",[1.0,0.94,1.08][config.get_value("options","cut",0)])
	for m in tinted:
		m.material_override = G.mat(dye)
	var helmet = config.get_value("options","helmet",true)
	for m in gear:
		m.visible = helmet
	for m in hair:
		m.visible = not helmet
	kit.visible = config.get_value("options","pack",true)


func animate(p,dt,back):
	blink = fmod(blink+dt,3.8)
	for eye in eyes:
		eye.scale.y = maxf(0.06,minf(1,absf(blink-3.68)*15))
	wetness = 1.0 if p.swimming else maxf(0,wetness-dt*0.037)
	dirt = clampf(dirt+dt*(-1.5 if p.swimming else (0.32 if p.posture==3 or p.tumble>0 else 0.0)),0,1)
	shell.set_shader_parameter("water",wetness)
	shell.set_shader_parameter("dust",dirt)
	for i in 2:
		var offset = jacket.to_local(back[i])
		shell.set_shader_parameter("lumbar" if not i else "thoracic",Vector3(offset.x,0,offset.z).limit_length(0.072))


# Tailored cross-sections, specified as [height, half width, depth, back offset].
func panels(parent, rows, color, sides = 14):
	var mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows.size() - 1):
		for j in sides:
			for k in [0, 2, 1, 2, 3, 1]:
				var ring = rows[row + (k >> 1)]
				var a = TAU * (j + (k & 1)) / sides
				mesh.add_vertex(Vector3(sin(a) * ring[1], ring[0], cos(a) * ring[2] + ring[3]))
	mesh.generate_normals()
	G.mesh(parent, mesh.commit(), Vector3.ZERO, color)


func ring(parent, at, outer, inner, color):
	var m = TorusMesh.new()
	m.outer_radius = outer
	m.inner_radius = inner
	m.rings = 14
	m.ring_segments = 6
	return G.mesh(parent, m, at, color)


func build(parent, color):
	for node in [pelvis, jacket, head]:
		parent.add_child(node)
	# Fitted shell, gussets, climbing harness and a removable belay pouch.
	panels(
		jacket,
		[
			[-0.31, 0.15, 0.105, 0],
			[-0.23, 0.175, 0.135, 0],
			[-0.15, 0.162, 0.125, 0],
			[0.06, 0.224, 0.155, -0.01],
			[0.17, 0.245, 0.143, 0],
			[0.225, 0.21, 0.12, 0],
			[0.27, 0.095, 0.092, 0]
		],
		color
	)
	G.ball(pelvis, Vector3(0, -0.03, 0), Vector3(0.39, 0.265, 0.29), STRAP)
	G.tube(pelvis, Vector3(0, 0.055, 0), 0.205, 0.07, INK).scale.z = 0.8
	G.box(pelvis, Vector3(0, 0.055, -0.166), Vector3(0.084, 0.05, 0.025), STEEL)
	G.box(jacket, Vector3(0, 0, -0.149), Vector3(0.014, 0.38, 0.018), INK)
	for s in [-1, 1]:
		G.rod(
			jacket,
			Vector3(s * 0.11, -0.16, -0.105),
			Vector3(s * 0.162, 0.196, -0.102),
			0.031,
			STRAP
		)
		G.rod(jacket, Vector3(s * 0.162, 0.196, -0.105), Vector3(s * 0.13, 0.23, 0.122), 0.033, INK)
		G.rod(
			jacket, Vector3(s * 0.17, 0.108, -0.098), Vector3(s * 0.062, 0.085, -0.155), 0.012, INK
		)
		G.rod(pelvis, Vector3(s * 0.186, 0.04, 0), Vector3(s * 0.088, -0.115, 0.09), 0.023, INK)
		var hook = ring(
			pelvis, Vector3(s * 0.195, -0.068, 0.066), 0.048, 0.031, GOLD if s < 0 else STEEL
		)
		hook.rotation = Vector3(1.48, 0.68 * s, 0)
		hook.scale.z = 1.65
		var strap = Node3D.new()
		pelvis.add_child(strap)
		strap.position = Vector3(s*0.165,0.014,0.095)
		G.box(strap,Vector3(0,-0.112,0),Vector3(0.028,0.224,0.012),STRAP)
		G.box(strap,Vector3(0,-0.205,0),Vector3(0.035,0.028,0.019),GOLD)
		straps.append(strap)
	G.tube(jacket, Vector3(0, 0.23, 0), 0.134, 0.10, INK, 0.144)
	G.tube(jacket, Vector3(0, 0.252, 0), 0.143, 0.03, "9c392b")
	jacket.add_child(kit)
	kit.position = Vector3(0, 0, 0.151)
	panels(
		kit,
		[
			[-0.185, 0.10, 0.05, 0],
			[-0.154, 0.157, 0.095, 0],
			[0.094, 0.155, 0.09, 0],
			[0.153, 0.132, 0.07, 0],
			[0.168, 0.015, 0.012, 0]
		],
		INK
	)
	G.box(kit, Vector3(0, -0.023, 0.084), Vector3(0.22, 0.218, 0.048), STRAP)
	G.box(kit, Vector3(0, 0.064, 0.11), Vector3(0.208, 0.014, 0.012), CREAM)
	for s in [-1, 1]:
		G.box(kit, Vector3(0.041 * s, -0.025, 0.116), Vector3(0.026, 0.123, 0.012), color).rotation.z = (
			s * 0.76
		)
		G.box(kit, Vector3(s * 0.121, 0, 0.073), Vector3(0.022, 0.307, 0.022), LEATHER)
	for i in 5:
		var loop = ring(
			kit,
			Vector3(0, 0.174 + i * 0.015, 0.015),
			0.136,
			0.117,
			GOLD if i % 2 == 0 else "ce6b29"
		)
		loop.scale.z = 0.64
	for x in [-0.078, 0.078]:
		G.box(kit, Vector3(x, 0.189, 0.015), Vector3(0.026, 0.117, 0.162), INK)
	face(color)
	base_color = color
	shell.shader = preload("res://scripts/player/shell.gdshader")
	shell.set_shader_parameter("dye",Color(color))
	jacket.get_child(0).material_override = shell
	for i in 4:
		var arm = i < 2
		if arm:
			shoulders.append(G.ball(parent, Vector3.ZERO, Vector3(0.192, 0.194, 0.203), color))
		var pair = []
		for j in 2:
			var segment = Node3D.new()
			segment.top_level = true
			parent.add_child(segment)
			var r = (0.077 if j == 0 else 0.068) if arm else (0.101 if j == 0 else 0.087)
			var cloth = color if arm else STRAP
			panels(
				segment,
				[
					[-0.5, r * 0.95, r, 0],
					[-0.34, r * 1.14, r * 1.08, 0],
					[0.09, r, r, 0],
					[0.29, r * 0.84, r * 0.88, 0],
					[0.36, r * 0.95, r * 0.92, 0],
					[0.50, r * 0.75, r * 0.75, 0]
				],
				cloth,
				10
			)
			G.tube(
				segment,
				Vector3(0, 0.35 if j else -0.07, 0),
				r * 1.053,
				0.10 if j else 0.08,
				INK if j or not arm else CREAM
			)
			if not j and not arm:
				G.tube(segment, Vector3(0, -0.21, 0), r * 1.105, 0.055, "bd622d")
			pair.append(segment)
		limbs.append(pair)
		var joint = G.ball(parent, Vector3.ZERO, Vector3.ONE * (0.146 if arm else 0.182), INK)
		joints.append(joint)
		var end = Node3D.new()
		parent.add_child(end)
		ends.append(end)
		if arm:
			G.ball(end,Vector3.ZERO,Vector3(0.14,0.13,0.115),LEATHER)
			var digits = []
			for j in 4:
				var knuckle = Node3D.new()
				end.add_child(knuckle)
				knuckle.position = Vector3((j-1.5)*0.029,-0.038,-0.026)
				var length = 0.076+0.009*sin(j*PI/3)
				G.box(knuckle,Vector3(0,-length*0.5,0),Vector3(0.025,length,0.034),LEATHER)
				G.ball(knuckle,Vector3(0,-length,0.008),Vector3(0.026,0.036,0.035),INK)
				digits.append(knuckle)
			fingers.append(digits)
			G.ball(
				end,
				Vector3((1 if i == 0 else -1) * 0.064, 0, -0.034),
				Vector3(0.07, 0.105, 0.08),
				INK
			)
			G.box(end, Vector3(0, 0, 0.06), Vector3(0.096, 0.096, 0.035), INK)
		else:
			G.ball(end, Vector3(0, 0.025, -0.045), Vector3(0.176, 0.18, 0.32), LEATHER)
			G.box(end, Vector3(0, -0.056, -0.053), Vector3(0.17, 0.063, 0.306), INK)
			soles.append(G.ball(end,Vector3(0,-0.012,-0.157),Vector3(0.171,0.115,0.14),INK))
			for j in 5:
				G.box(end,Vector3(0,-0.09,0.062-j*0.057),Vector3(0.158,0.015,0.026),LEATHER)
			for j in 3:
				G.box(
					end,
					Vector3(0, 0.066 + j * 0.013, -0.125 + j * 0.026),
					Vector3(0.11, 0.014, 0.017),
					GOLD
				)
	for m in parent.find_children("*","MeshInstance3D",true,false):
		if m.material_override==G.mat(color) and m!=jacket.get_child(0):
			tinted.append(m)


func face(color):
	G.tube(head, Vector3(0, -0.165, 0.008), 0.076, 0.164, SKIN)
	panels(
		head,
		[
			[-0.152, 0.056, 0.064, -0.038],
			[-0.098, 0.112, 0.117, -0.018],
			[0.016, 0.133, 0.14, 0],
			[0.11, 0.12, 0.123, 0]
		],
		SKIN
	)
	G.ball(head, Vector3(0, 0.01, 0.056), Vector3(0.284, 0.315, 0.235), "392922")
	G.ball(head, Vector3(0, -0.035, -0.143), Vector3(0.05, 0.074, 0.054), "d78458")
	G.box(head, Vector3(0, -0.091, -0.13), Vector3(0.059, 0.01, 0.012), "562e27")
	for s in [-1, 1]:
		G.ball(head, Vector3(s * 0.126, -0.03, 0), Vector3(0.051, 0.09, 0.064), SKIN)
		var eye = Node3D.new()
		head.add_child(eye)
		eyes.append(eye)
		eye.position = Vector3(s*0.054,0.012,-0.128)
		G.ball(eye,Vector3.ZERO,Vector3(0.052,0.028,0.02),CREAM)
		G.ball(eye,Vector3(0,0,-0.01),Vector3(0.02,0.025,0.012),INK)
		G.box(head,eye.position+Vector3.UP*0.03,Vector3(0.059,0.012,0.014),LEATHER)
		var first = head.get_child_count()
		G.rod(
			head, Vector3(s * 0.135, 0.074, -0.05), Vector3(s * 0.087, -0.109, -0.052), 0.014, INK
		)
		G.ball(head, Vector3(s * 0.064, 0.019, -0.13), Vector3(0.157, 0.102, 0.087), INK)
		G.ball(head, Vector3(s * 0.064, 0.024, -0.14), Vector3(0.134, 0.076, 0.084), "186178")
		G.box(head, Vector3(s * 0.057, 0.041, -0.18), Vector3(0.056, 0.011, 0.008), "8edbdf")
		for j in range(first,head.get_child_count()):
			gear.append(head.get_child(j))
	var helmet_start = head.get_child_count()
	panels(
		head,
		[
			[0.05, 0.159, 0.185, 0],
			[0.105, 0.162, 0.18, 0],
			[0.169, 0.136, 0.146, 0],
			[0.202, 0.084, 0.096, 0],
			[0.215, 0.001, 0.001, 0]
		],
		color
	)
	G.tube(head, Vector3(0, 0.064, 0), 0.168, 0.028, INK).scale.z = 1.122
	for s in [-1, 1]:
		G.box(head, Vector3(s * 0.05, 0.126, 0.163), Vector3(0.057, 0.024, 0.012), CREAM)
		G.ball(head, Vector3(s * 0.135, 0.15, 0), Vector3(0.027, 0.039, 0.129), INK)
	G.box(head, Vector3(0, 0.086, -0.189), Vector3(0.105, 0.07, 0.053), INK)
	G.box(head, Vector3(0, 0.086, -0.219), Vector3(0.07, 0.04, 0.009), CREAM)

	for j in range(helmet_start,head.get_child_count()):
		gear.append(head.get_child(j))
	for i in 8:
		var tuft = G.ball(head,Vector3((i-3.5)*0.03,0.102+sin(i*0.44)*0.026,-0.014),Vector3(0.083,0.106,0.255),"392922")
		tuft.hide()
		hair.append(tuft)
