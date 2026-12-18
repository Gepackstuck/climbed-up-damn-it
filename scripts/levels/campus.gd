extends RefCounted

const G = preload("res://scripts/geo.gd")
const NAMES = ["Сцепление", "Вольты", "Точность", "Шахта", "Скалодром", "Маятники", "Равновесие", "Грузы и спасение", "Крыши"]
const HINTS = [
	"Разгон • торможение • C под рамой", "Бег / Alt + прыжок • пять опор",
	"Alt + пробел для короткого прыжка", "Прыжок + Shift в стену • Ctrl от стены",
	"ЛКМ / ПКМ по очереди • Shift вверх", "Держи обе руки • пробел на махе",
	"Alt на балке • жёлтые плиты падают", "F взять • G бросить • F + Shift помочь",
	"Связка • на спуске зажми C перед касанием"
]
const BASE = Vector3(100, 8, 36)
const SPAN = 14
var starts = []
var lift
var lift_home


func build(c):
	var center = BASE + Vector3.RIGHT * 56
	infrastructure(c, center)
	c.deck(center + Vector3.BACK * 3, 134, 12, 1, c.STEEL)
	c.deck(center + Vector3.FORWARD * 52, 134, 10, 1, c.TEAL)
	for i in NAMES.size():
		var a = BASE + Vector3.RIGHT * i * SPAN
		starts.append(a + Vector3.UP * 0.06)
		var paint = [c.PAINT, c.TEAL, "e3a32f"][i % 3]
		for s in [-1, 1]:
			c.block(a + Vector3(s * 5.65, 5, -4.5), Vector3(0.28, 10, 0.28), c.INK)
			G.box(c, a + Vector3(s * 5, 0, -47), Vector3(0.36, 16, 0.36), c.INK)
			G.rod(c, a + Vector3(s * 5.65, 5, -4.5), a + Vector3(s * 5, 8, -47), 0.045, c.STEEL)
		G.box(c, a + Vector3(0, 3.78, -4.5), Vector3(11.6, 1.4, 0.24), paint)
		c.sign_at(a + Vector3(0, 4.02, -4.36), "%02d   /   %s" % [i + 1, NAMES[i].to_upper()], 0.46)
		c.sign_at(a + Vector3(0, 3.43, -4.36), HINTS[i], 0.25)
		c.arrow(a + Vector3.FORWARD)
		c.flag(a + Vector3(3, 0, -48))
		for z in [-6, -45]:
			c.deck(a + Vector3(0, 0, z), 10, 6 if z == -6 else 4)
		match i:
			0:
				var names = ["Бетон", "Дерево", "Металл", "Мокрый", "Лёд", "Снег", "Гравий"]
				for j in 7:
					var x = (j - 3) * 1.55
					var strip = c.block(a + Vector3(x, 0, -26), Vector3(1.55, 0.6, 34), ["74818a","a46c40","435665","226182","80d6eb","edf7ff","897567"][j])
					strip.set_meta("surface", ["concrete","wood","metal","wet","ice","snow","gravel"][j])
					c.sign_at(a + Vector3(x, 0.48, -9), names[j], 0.2)
					for z in range(10, 42, 4):
						G.box(c, a + Vector3(x, 0.01, -z), Vector3(0.86, 0.02, 0.075), c.EDGE)
				c.block(a + Vector3(0, 2, -37), Vector3(11, 0.72, 2), paint)
			1:
				c.deck(a + Vector3(0, 0, -26), 9, 34)
				var kinds = ["safety","speed","kong","lazy","dash"]
				for j in 5:
					var h = [0.66,0.72,0.88,0.68,0.62][j]
					c.parkour_vault(a + Vector3(0,h,-12-j*7), Vector3(3,h,[0.36,0.26,0.64,0.42,0.8][j]), paint, kinds[j], kinds[j].to_upper())
			2:
				for j in 8:
					var h = minf(j, 7-j) * 0.64
					c.deck(a + Vector3(sin(j*1.6)*1.6,h,-11-j*4.25), 2.6-j*0.14, 2.35, 3+h, paint)
			3:
				for s in [-1,1]:
					c.block(a + Vector3(s*1.95,6,-23), Vector3(0.7,12,30), c.STEEL)
				for j in 4:
					c.deck(a + Vector3(0, j*1.12,-12-j*8), 3.1, 4.8, 1, paint)
				c.deck(a + Vector3(0,1.5,-41),4,4)
			4:
				for j in 3:
					var wall = c.block(a + Vector3(0,3+j*3,-12-j*6), Vector3(8,7+j*3,6), ["536e7b","36838a","638fa8"][j])
					for k in 5:
						var hold = c.block(a + Vector3((k%2-0.5)*0.72,0.6+k*0.55+j*3,-8.93-j*6), Vector3(0.52,0.2,0.18), paint)
						hold.set_meta("quality",1.3)
					if j == 2:
						wall.set_meta("quality",0.76)
				for j in 4:
					c.deck(a + Vector3(0,7-j*2,-29-j*4),6,4)
			5:
				for j in 4:
					var bar = preload("res://scripts/levels/bar.gd").new()
					bar.position = a + Vector3(0,3.2,-10-j*9)
					c.add_child(bar)
					if j < 3:
						c.deck(a + Vector3(0,0,-16-j*9),4,4)
					G.rod(c,a + Vector3(-2.2,6.4,-10-j*9),a + Vector3(-2.2,-4,-10-j*9),0.1,c.INK)
					G.rod(c,a + Vector3(2.2,6.4,-10-j*9),a + Vector3(2.2,-4,-10-j*9),0.1,c.INK)
				G.box(c,a + Vector3(0,5.32,-6),Vector3(5,0.24,0.3),c.STEEL)
				var low = preload("res://scripts/levels/bar.gd").new()
				low.position = a + Vector3(0,2.12,-6)
				c.add_child(low)
				c.sign_at(a + Vector3(-3.3,1.55,-6),"C + хват",0.26)
				c.deck(a + Vector3(0,-4,-26),10,34,0.4,c.STEEL)
				for k in 4:
					c.block(a + Vector3(3.6,k-3,-36-k*2),Vector3(2,5,2),c.TEAL)
			6:
				c.deck(a + Vector3(0,0,-15),0.52,12)
				for j in 5:
					c.fragile(c.block(a + Vector3(0,0,-22.2-j*2.4), Vector3(2.6,0.3,2.38),paint))
				c.deck(a + Vector3(0,0,-38),6,10)
				c.sweeper(a + Vector3(0,0,-36),2.6)
				c.sweeper(a + Vector3(0,0,-41),2.6)
			7:
				c.deck(a + Vector3(0,0,-14),10,10)
				for j in 3:
					c.crate(a + Vector3(j*2-2,0.43,-7))
					c.deck(a + Vector3(j*3-3,0.6+j*0.5,-17),2,2)
				c.deck(a + Vector3(0,-3,-23),9,8)
				lift = c.block(a + Vector3(0,0,-29),Vector3(5,0.45,4),paint,AnimatableBody3D.new())
				lift_home = lift.position
				c.deck(a + Vector3(0,0,-37),8,12)
				c.block(a + Vector3(0,2.3,-35),Vector3(6,2.3,3),c.TEAL)
			8:
				c.deck(a + Vector3(0,0,-13),8,8)
				c.parkour_vault(a + Vector3(0,0.74,-12),Vector3(3,0.74,0.6),paint,"kong","KONG")
				for j in 8:
					c.block(a + Vector3(0,0.3*(j+1),-17.4-j*0.8),Vector3(4,3,0.8),c.STEEL)
				c.deck(a + Vector3(0,2.4,-25.4),5,4)
				c.deck(a + Vector3(1,3,-32),4,5)
				c.block(a + Vector3(1,5.8,-36.5),Vector3(5,8,4),paint)
				c.deck(a + Vector3(0,0,-40.75),9,4.5)
				c.sign_at(a + Vector3(0,2,-47),"ФИНИШ   /   09",0.55)


func advance(clock):
	lift.position = lift_home + Vector3.UP * (sin(clock * 1.35) - 1) * 1.5


func infrastructure(c, center):
	var rng = RandomNumberGenerator.new()
	rng.seed = 774
	for i in 12:
		var base = center + Vector3(-94 + i*17,-47,-94-rng.randf_range(0,22))
		preload("res://scripts/levels/alpine.gd").peak(c,base,24,rng.randf_range(54,85),rng)
	for i in 10:
		var pier = BASE + Vector3(i*SPAN - 7,0,0)
		for z in [2,-25,-51]:
			G.box(c,pier + Vector3(0,-14,z),Vector3(1.6,26,2),c.INK)
			G.box(c,pier + Vector3(0,-2,z),Vector3(2.2,0.65,2.4),c.PAINT)
		for z in [2,-25]:
			G.box(c,pier + Vector3(0,-1.2,z-13.25),Vector3(0.7,1.3,27),c.STEEL)
			for s in [-1,1]:
				G.rod(c,pier + Vector3(0,-13,z-13.25+s*13),pier + Vector3(0,-1.6,z-13.25),0.23,c.STEEL)
		if i in [3,5,7]:
			for z in [-12,-40]:
				var foot = pier + Vector3(0,0,z)
				for s in [-1,1]:
					G.box(c,foot + Vector3(s*0.68,6,0),Vector3(0.32,20,0.62),c.INK)
				for j in 8:
					G.rod(c,foot + Vector3(-0.68,j*2,0),foot + Vector3(0.68,j*2+2,0),0.11,c.PAINT)
				G.box(c,foot + Vector3(0,16,0),Vector3(2.4,0.52,1.2),c.PAINT)
			G.box(c,pier + Vector3(0,15.3,-26),Vector3(1.14,0.66,35),c.PAINT)
			G.rod(c,pier + Vector3(0,16,-12),pier + Vector3(0,16,-40),0.095,c.INK)
	for side in [-1,1]:
		var origin = center + Vector3(side*64,0,0)
		for pair in [[-13,1],[-37,-1]]:
			var angle = atan2(5,20) * pair[1]
			var slope = c.block(origin + Vector3(0,2.5,pair[0]),Vector3(3.2,0.45,sqrt(425)),c.TEAL)
			slope.rotation.x = angle
			slope.position = origin + Vector3(0,2.5,pair[0]) - slope.basis.y * 0.225
			slope.set_meta("surface","metal")
		c.deck(origin + Vector3(0,5,-25),3.2,4,0.6,c.PAINT)
		c.sign_at(origin + Vector3(0,1.3,-4),"УКЛОН   25%",0.31)
