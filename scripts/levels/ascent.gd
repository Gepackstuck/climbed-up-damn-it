extends RefCounted

const G = preload("res://scripts/geo.gd")
const Bar = preload("res://scripts/levels/bar.gd")
const NAMES = [
	"Скалодром",
	"Обрыв",
	"Подвесной мост",
	"Школа маха",
	"Каменные ступени",
	"Зубцы",
	"Одинарный пролёт",
	"Стрела крана",
	"Ледяной цирк",
	"Лифты",
	"Связка махов",
	"Старый виадук",
	"Восемь метров",
	"Переезд",
	"Двойной пролёт",
	"Карниз",
	"Мачты",
	"Каскад",
	"Штурм вершины",
	"Вершина",
	"Паркур-полоса"
]
const ROCK = "48596c"
const BRICK = "a5553d"
const ICE = "68a2b9"
const GOLD = "ffbd35"
const DARK = "27384d"
var c
var base = Vector3(0, 6, -35.5)
var movers = []
var bars = []


func at(distance, height = 0.0, x = 0.0):
	return base + Vector3(x, height, -distance)


func pad(distance, height, w, d, x = 0.0, color = ROCK, h = 0.48):
	var pos = at(distance, height, x)
	var obj = c.deck(pos, w, d, h, color)
	if w > 2 and d > 2:
		c.arrow(pos, obj)
	return obj


func wall(distance, height, rise, w = 6.0, x = 0.0, color = "336679", depth = 5.0):
	var face = at(distance, height, x)
	pad(distance + depth * 0.5, height + rise, w, depth, x, color, rise + 0.45)
	for s in [-1, 1]:
		G.box(
			c, face + Vector3(s * (w / 2 - 0.18), rise / 2, 0.008), Vector3(0.11, rise, 0.025), GOLD
		)
		for j in range(1, int(rise)):
			G.box(
				c, face + Vector3(s * (w / 2 - 0.18), j, 0.025), Vector3(0.28, 0.046, 0.026), c.EDGE
			)
	for j in range(1, int(rise), 2):
		for s in [-1, 1]:
			G.box(c, face + Vector3(s * 0.2, j, 0.027), Vector3(0.52, 0.09, 0.045), c.EDGE).rotation.z = (
				-s * 0.62
			)
	c.sign_at(face + Vector3(-w * 0.30, rise - 0.54, 0.04), "%d м" % rise, 0.34)


func rail(distance, height, span, x = 0.0):
	var bar = Bar.new()
	bar.width = span
	bar.position = at(distance, height, x)
	c.add_child(bar)
	bars.append(bar)
	for s in [-1, 1]:
		var a = bar.position + Vector3(s * span / 2, 3.2, 0)
		var b = a + Vector3(s * 1.94, 0, 0)
		G.rod(c, a, b, 0.12, DARK)
		G.rod(c, b, b - Vector3.UP * 18, 0.16, DARK)
		G.rod(c, b - Vector3.UP * 2, a, 0.092, c.PAINT)


func moving(d, y, x, travel, rate, phase, w = 3.8, depth = 3.8):
	var pos = at(d, y, x)
	var body = c.block(pos, Vector3(w, 0.38, depth), c.PAINT, AnimatableBody3D.new())
	var bottom = pos - Vector3.UP * 0.19
	movers.append([body, bottom, travel, rate, phase])
	for s in [-1, 1]:
		G.box(body, Vector3(s * (w * 0.5 - 0.14), 0.2, 0), Vector3(0.12, 0.02, depth), c.EDGE)
	G.rod(c, bottom - Vector3.UP * 0.4 - travel, bottom - Vector3.UP * 0.4 + travel, 0.065, DARK)


func advance(time):
	for m in movers:
		m[0].position = m[1] + m[2] * sin(time * m[3] + m[4])


func beam(a, b, width = 0.64):
	var center = (a + b) * 0.5
	var body = c.block(center, Vector3(width, 0.45, a.distance_to(b) + 0.13), BRICK)
	body.rotation.y = atan2(b.x - a.x, b.z - a.z)
	G.box(body, Vector3(0, 0.23, 0), Vector3(0.08, 0.012, a.distance_to(b)), c.EDGE)


func station(distance, height):
	base = at(distance, height)
	var id = c.spawns.size()
	c.spawns.append(base + Vector3.UP * 0.06)
	c.deck(base, 7, 6, 1.1, c.TEAL)
	c.station(base, "%02d" % id)
	marker(id)
	for s in [-1, 1]:
		var top = base + Vector3(s * 2.7, -1, 0)
		G.rod(c, top, top - Vector3.UP * 22, 0.34, DARK)
		G.rod(c, top - Vector3.UP * 6, top + Vector3(-s * 5.4, 0, 0), 0.14, BRICK)


func marker(id):
	var pos = base + Vector3(2.57, 1.57, -1.7)
	G.box(c, pos - Vector3.UP * 0.75, Vector3(0.087, 1.64, 0.087), DARK)
	G.box(c, pos, Vector3(3.12, 0.69, 0.102), DARK)
	G.box(c, pos + Vector3(-1.48, 0, 0.062), Vector3(0.09, 0.62, 0.03), GOLD)
	c.sign_at(pos + Vector3(0.03, 0, 0.069), NAMES[id].to_upper(), 0.235)
	c.arrow(base + Vector3.FORWARD * 2.18)


func build(course):
	c = course
	c.spawns.append(base + Vector3.UP * 0.06)
	c.station(base, "03")
	marker(3)
	# The first bar is over a catch floor. The next one crosses a real void.
	pad(8, 0, 7, 10)
	rail(6.7, 3.35, 5.6)
	rail(15.6, 3.22, 5.6)
	pad(24, 0, 8, 9)
	c.sweeper(at(26), 3.9)
	station(31.5, 0)
	# Split stairs, with two lines that cross on the fourth landing.
	for i in 7:
		var x = [1.6, 3.4, 2.1, 0, 2.0, 3.1, 1.4][i]
		for s in [-1, 1]:
			if not x and s == 1:
				continue
			pad(
				5.5 + 4 * i,
				(i + 1) * 0.94,
				3.0 if x else 5.2,
				3.35,
				s * x,
				ROCK if s < 0 else BRICK,
				2.3
			)
	station(34, 6.58)
	pad(5.5, 0, 6, 5)
	wall(8, 0, 3)
	pad(16, 3, 6, 4)
	wall(18, 3, 5, 5)
	pad(26, 8, 4.2, 4, 0, BRICK)
	station(32, 8)
	rail(5.6, 3.24, 5.2)
	pad(14, 0, 7, 9)
	pad(21, 1.1, 4, 3.8, 1.8)
	pad(25.5, 2.1, 4, 3.8, -1.2)
	station(30, 2.1)
	# Truss balance and a choice of two paths.
	for s in [-1, 1]:
		var pts = [
			at(2.85, 0, 1.4 * s),
			at(10, 0, 4 * s),
			at(17, 0, 2 * s),
			at(24, 0, 5 * s),
			at(31, 0, 1.8 * s)
		]
		for i in 4:
			beam(pts[i], pts[i + 1], 0.54 if s < 0 else 0.88)
			if i < 3:
				c.deck(pts[i + 1], 2, 2)
	station(34, 0)
	# Ice shelves. The blue faces consume grip faster.
	for i in 6:
		var x = [-1.6, -4, -1.2, 2.2, 3.4, 1.2][i]
		var shelf = pad(6 + 4.5 * i, 1.1 * i, 3.8, 3.45, x, ICE, 2.8)
		shelf.add_to_group("slippery")
	station(33, 5.5)
	for i in 5:
		moving(6 + 5.25 * i, 1.05 * i, 0, Vector3.UP * 0.65, 1.12, -i * 1.24, 4.5, 4.25)
	station(31.8, 5.3)
	for i in 2:
		rail(5.5 + 17 * i, 3.18, 5.5)
		pad(14.25 + 17 * i, 0, 6.7, 11.5)
	station(40, 0)
	# A broken viaduct around a central pier.
	for i in 8:
		var x = [0, -2, -4, -4, -2, 1.2, 3.8, 2][i]
		var pier = pad(5 + 4.4 * i, 0.46 * i, 3.4, 3.1, x, BRICK, 4.5)
		if i in [2, 5]:
			c.fragile(pier)
		if i % 2 == 1:
			var a = at(5 + 4.4 * i, 0.46 * i - 4, x)
			G.rod(c, a, a - Vector3.UP * 25, 1.05, ROCK)
	station(40, 3.22)
	pad(5, 0, 7, 4)
	wall(7, 0, 8, 7, 0, "354859", 6)
	# Rest shelf and two smaller walls on the right, accessible from below.
	pad(5.5, 0, 3, 4, 4.95)
	wall(7, 0, 4, 3, 5.05, BRICK, 3)
	wall(10, 4, 4, 3, 5.05, BRICK, 3)
	station(16, 8)
	for i in 6:
		moving(6.2 + 5.4 * i, 0, 0, Vector3.RIGHT * (1.75 + 0.17 * i), 0.96, i * 1.08, 4.55, 4.3)
	station(38, 0)
	# A second bar catches a long release. A lower shelf lets players retry.
	rail(5.6, 3.2, 5.8)
	rail(13.45, 3.9, 6.2)
	pad(13, -0.8, 6, 4)
	pad(21.3, 0, 7.2, 10.4)
	station(29.5, 0)
	pad(5, 0, 7, 4)
	wall(7, 0, 4, 5, -1.0, ROCK, 3.5)
	beam(at(10, 4, -1.8), at(16, 4, -4), 0.72)
	pad(17, 4, 3, 3, -4)
	pad(21, 4.8, 3.5, 3, -1.3)
	pad(25, 5.6, 4, 3, 1.7)
	station(29.5, 5.6)
	for i in 7:
		var d = 6.0 + i * 4.8
		var h = i * 0.58
		var x = sin(i * 1.53) * 2.1
		pad(d, h, 2.65, 2.85, x, DARK, 1.6)
		G.rod(c, at(d, h - 1.55, x), at(d, h - 20, x), 0.72, ROCK)
	station(39.4, 3.48)
	moving(6, 0, 0, Vector3.RIGHT * 2.2, 1.3, 0)
	pad(11, 0, 5, 4)
	wall(13, 0, 4, 5)
	rail(20.7, 7.25, 5)
	pad(29, 4, 7, 10)
	station(37, 4)
	for i in 3:
		pad(5 + 11 * i, i * 3, 5.5, 4)
		wall(7 + 11 * i, 3 * i, 3, 5.5, 0, BRICK if i % 2 else ROCK, 5)
	station(37, 9)
	for s in [-1, 1]:
		c.flag(base + Vector3(2.7 * s, 0, -2.5))
	c.sign_at(base + Vector3(0, 2.35, -2.5), "UP WE GO!", 0.7)
	landscape()


func landscape():
	var rng = RandomNumberGenerator.new()
	rng.seed = 341
	for i in range(3, c.spawns.size()):
		var pos = c.spawns[i]
		for s in [-1, 1]:
			for j in 3:
				var center = (
					pos + Vector3(s * rng.randf_range(24, 58), -34, rng.randf_range(-18, 18))
				)
				var r = rng.randf_range(7, 16)
				var h = rng.randf_range(21, 50)
				G.tube(
					c,
					center + Vector3.UP * h / 2,
					r,
					h,
					["43637d", "487680", "4d6e8d"][i % 3],
					r * 0.2,
					7
				)
				G.tube(c, center + Vector3.UP * h * 0.56 * 2, r * 0.2, h * 0.24, "e5f6ff", 0.15, 7)
			G.ball(c, pos + Vector3(s * 12, -17, -8), Vector3(38, 6, 28), "d6e7ef")
