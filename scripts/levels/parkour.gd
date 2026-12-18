extends RefCounted

const G = preload("res://scripts/geo.gd")
const ORIGIN = Vector3(46, 0, 40)
const CENTER = Vector3(46, 0, -12)


static func o(x, y, z):
	return ORIGIN + Vector3(x, y, z)


static func build(c):
	c.deck(o(0, 0, -14.5), 8, 35, 2.2, "678393")
	for x in [-3.7, 3.7]:
		for z in [-29, -20, -11, -2]:
			G.box(c, o(x, 0.012, z), Vector3(0.08, 0.024, 1.4), c.EDGE)
	for x in [-3.5, 3.5]:
		G.box(c, o(x, 1.8, 1.2), Vector3(0.18, 3.6, 0.18), c.INK)
	G.box(c, o(0, 3.5, 1.2), Vector3(7.2, 0.24, 0.26), c.PAINT)
	c.sign_at(o(0, 4.05, 1.2), "ПАРКУР-ПОЛОСА", 0.52)
	c.sign_at(o(3.0, 2.1, 2.0), "F3 — FPS", 0.22)
	for z in [1.4, -0.4, -2.2, -4.0, -5.6]:
		c.arrow(o(0, 0.015, z))
	c.parkour_vault(o(0, 0.72, -7.0), Vector3(2.8, 0.72, 0.26), c.PAINT, "speed", "SPEED")
	c.parkour_vault(o(0, 0.84, -14.0), Vector3(2.8, 0.84, 0.62), c.TEAL, "kong", "KONG")
	c.parkour_vault(o(0, 0.60, -21.0), Vector3(2.8, 0.60, 0.80), "b05a2e", "dash", "DASH")
	var step_colors = ["6f8c9c", "5d7f90", "4f7486", "456a7c", "3d5f70"]
	for i in 5:
		var height = 0.28 * (i + 1)
		var z = -27.0 - i * 0.75
		c.block(o(0, height, z), Vector3(3.6, height + 3.0, 0.75), step_colors[i])
		G.box(c, o(0, height + 0.012, z + 0.24), Vector3(3.2, 0.024, 0.09), c.EDGE)
	c.block(o(0, 1.40, -33.4), Vector3(5.0, 4.4, 6.0), "37697a")
	c.sign_at(o(-3.25, 2.25, -33.0), "STEP-UP", 0.25)
	for x in [-1.6, 1.6]:
		G.box(c, o(x, 1.415, -30.85), Vector3(0.42, 0.03, 0.1), c.EDGE)
	var pads = [
		[Vector3(1.5, 1.55, -41.2), Vector2(3.0, 3.8), "718fa0"],
		[Vector3(-0.8, 1.70, -48.0), Vector2(2.8, 3.6), "a5553d"],
		[Vector3(1.0, 1.85, -54.8), Vector2(2.8, 3.6), "68a2b9"],
		[Vector3(-0.4, 2.00, -61.6), Vector2(3.0, 3.8), "718fa0"]
	]
	for i in pads.size():
		var pad = pads[i]
		var top = o(pad[0].x, pad[0].y, pad[0].z)
		c.deck(top, pad[1].x, pad[1].y, pad[0].y + 3.0, pad[2])
		c.arrow(top + Vector3(0, 0.015, pad[1].y * 0.5 - 0.45), c)
		for s in [-1, 1]:
			G.box(
				c,
				top + Vector3(0, 0.018, s * (pad[1].y * 0.5 - 0.12)),
				Vector3(pad[1].x - 0.14, 0.03, 0.09),
				c.EDGE
			)
	c.sign_at(o(-3.55, 2.65, -48.0), "PRECISION", 0.28)
	c.block(o(0, 2.0, -78.0), Vector3(0.44, 5.0, 29.0), "4b5d6b")
	for s in [-1, 1]:
		G.box(c, o(s * 0.225, 2.012, -78.0), Vector3(0.012, 0.012, 28.8), c.EDGE)
	for z in range(-65, -93, -4):
		G.box(c, o(0, 2.014, float(z)), Vector3(0.44, 0.012, 0.08), "ffb329")
	c.sign_at(o(-2.1, 2.5, -64.6), "BALANCE 29 М", 0.29)
	c.block(o(0, 2.0, -94.75), Vector3(5.0, 5.0, 4.5), "37697a")
	c.block(o(0, 3.8, -98.5), Vector3(4.8, 6.8, 3.0), "354859")
	for y in [2.45, 3.05, 3.65]:
		for s in [-1, 1]:
			G.box(c, o(s * 1.25, y, -96.98), Vector3(0.68, 0.12, 0.045), c.EDGE).rotation.z = (
				-s * 0.62
			)
	for x in [-2.15, 2.15]:
		G.box(c, o(x, 2.9, -96.98), Vector3(0.12, 2.9, 0.05), c.PAINT)
	c.sign_at(o(-1.95, 3.55, -96.94), "1.8 М", 0.3)
	c.deck(o(0, 0.4, -105.0), 8.0, 6.0, 3.4, c.TEAL)
	for x in [-3.5, 3.5]:
		G.box(c, o(x, 2.25, -107.2), Vector3(0.18, 3.7, 0.18), c.INK)
	G.box(c, o(0, 4.15, -107.2), Vector3(7.2, 0.24, 0.26), c.PAINT)
	c.sign_at(o(0, 4.72, -107.2), "ФИНИШ", 0.5)
	for x in [-2.4, 2.4]:
		G.box(c, o(x, 0.414, -103.0), Vector3(0.1, 0.03, 2.2), c.EDGE)
	c.spawns.append(o(0, 0.06, 2.5))
