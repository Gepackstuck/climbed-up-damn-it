extends RefCounted

const G = preload("res://scripts/geo.gd")
const Bar = preload("res://scripts/levels/bar.gd")
const NAMES = ["Площадь", "Квартал", "Стройка", "Завод", "Горный хребет", "Ледник", "Башня 150 м", "Скейт-парк", "Скалодром", "Гимнастика", "Канатная дорога", "Полоса", "Мастерская", "Противовес", "Падения", "Шахта", "Водохранилище", "Арена", "Школа вольтов", "Разлом"]
const HINTS = [
	"[ ] • переезд    K • точка возврата",
	"По балконам на крыши • между домами есть проходы",
	"Подъёмник слева • кран несёт подвесную площадку",
	"Ленты толкают в разные стороны • проходите между валами",
	"Оранжевые уступы держат вес недолго", "На льду тормозите заранее",
	"Обходите башню по спирали • K на площадке сохранит высоту",
	"Сохраняйте скорость на рампах", "Q / E • переставить левую или правую ногу",
	"Пружины • C в полёте • A / D для бокового сальто",
	"Держите обе руки на движущейся рукояти",
	"Финиш за последней рамой • повторите для сравнения",
	"F взять • Q / E вращать • Shift + G бросить с усилием",
	"Поставьте груз на жёлтую плиту, чтобы поднять ворота",
	"Выберите высоту • C перед приземлением", "Shift вдоль стены • Ctrl для смены стены",
	"Пробел всплыть • C нырнуть", "F6 • добавить предмет перед собой",
	"Два ряда по пять техник • заходите по стрелкам",
	"Положите доску поперёк разрыва или пройдите по подвесному мосту"
]
const TRICKS = ["double","reverse","turn","thief","pop","dive","palm","gate","rail","pass"]
const ORIGIN = Vector3(520,0,0)
const GOLD = "f7af35"
const DARK = "243d54"
const SEA = "188b8c"
const BRICK = "b1573c"
const LIGHT = "b6c8cf"
const KINDS = ["ящик","бочка","доска","балка","лестница","камень","колесо","тележка","мяч","мешок","труба","канистра","крюк","противовес"]
var c
var built = false
var foliage = []
var machines = []
var water
var counterweight
var plate
var door
var base_props = 0
var dynamic_start = 0
var lab = preload("res://scripts/levels/materials_lab.gd").new()
var batched = 0


func batch(first):
	var groups = {}
	for j in range(first,c.get_child_count()):
		var n = c.get_child(j)
		if not n is MeshInstance3D or n.get_child_count():
			continue
		var m = n.mesh
		var key
		if m is CylinderMesh:
			key = [m.height,m.top_radius,m.bottom_radius,m.radial_segments,n.material_override]
		elif m is BoxMesh:
			key = [m.size,n.material_override]
		else:
			continue
		if not groups.has(key):
			groups[key] = []
		groups[key].append(n)
	for group in groups.values():
		if group.size()<4:
			continue
		var batch_node = MultiMeshInstance3D.new()
		var mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = group[0].mesh
		mesh.instance_count = group.size()
		batch_node.multimesh = mesh
		batch_node.material_override = group[0].material_override
		batch_node.visibility_range_end = 160
		batch_node.visibility_range_end_margin = 8
		c.add_child(batch_node)
		for j in group.size():
			mesh.set_instance_transform(j,group[j].transform)
			group[j].free()
		batched += group.size()-1


static func start(i):
	return ORIGIN + Vector3((i%5-2)*80,0.06,(1.5-floori(i/5.0))*100+34)


static func zone(pos):
	var d = pos - ORIGIN
	return clampi(roundi(d.x/80)+2,0,4) + 5*clampi(floori((200-d.z)/100),0,3)


func box(top, size, color, surface = "concrete"):
	var b = c.block(top,size,color)
	b.set_meta("surface",surface)
	var material = b.get_child(1).material_override
	if material is ShaderMaterial:
		material.set_shader_parameter("finish",["concrete","metal","wood","ice","gravel"].find(surface))
	return b


func move(top,size,axis,rate,kind = "lift"):
	var b = c.block(top,size,GOLD,AnimatableBody3D.new())
	b.sync_to_physics = false
	machines.append([b,b.position,axis,rate,kind])
	return b


func build(course):
	if built:
		return
	built = true
	c = course
	base_props = c.props.size()
	for tint in ["214943","296755","378066"]:
		var leaves = ShaderMaterial.new()
		leaves.shader = preload("res://scripts/levels/leaves.gdshader")
		leaves.set_shader_parameter("paint",Color(tint))
		foliage.append(leaves)
	var first = c.get_child_count()
	for i in NAMES.size():
		var sector_first = c.get_child_count()
		var a = start(i) - Vector3.UP*0.06
		var tint = [SEA,BRICK,"386b99","956036","557659"][i%5]
		var mid = a + Vector3.FORWARD*34
		if i in [16,19]:
			for side in [-1,1]:
				box(mid + Vector3(side*32,0,0),Vector3(16,6,100),DARK)
				box(mid + Vector3(0,0,side*36),Vector3(48,6,28),DARK)
			box(mid - Vector3.UP*5,Vector3(48,1,44),DARK)
		else:
			box(mid,Vector3(80,1,100),"576f81" if i%2 else "647d8a")
		for side in [-1,1]:
			box(a + Vector3(side*6,5,-4),Vector3(0.42,5,0.5),DARK)
			G.box(c,a + Vector3(side*5.8,0.015,-4),Vector3(0.12,0.03,7),GOLD)
			for k in 6:
				var tree = a + Vector3(side*33,0,7-k*14)
				G.tube(c,tree+Vector3.UP*1.6,0.18,3.2,"694635")
				for j in 3:
					var crown = G.tube(c,tree+Vector3.UP*(3+j),1.75-j*0.36,3.7,["214943","296755","378066"][j],0.06,7)
					crown.material_override = foliage[j]
		G.box(c,a+Vector3(0,4.24,-4),Vector3(12.5,1.52,0.52),tint)
		c.sign_at(a+Vector3(0,4.25,-3.72),"%02d   /   %s" % [i+1,NAMES[i].to_upper()],0.56)
		c.arrow(a+Vector3.FORWARD*2)
		for s in [-1,1]:
			for j in 4:
				G.box(c,a+Vector3(s*3.4,0.026,-2-j*1.7),Vector3(0.11,0.02,0.85),tint)
		if i==0:
			for j in 8:
				var pos = mid+Vector3.BACK.rotated(Vector3.UP,TAU*j/8)*21
				var flag = G.box(c,pos+Vector3.UP*4,Vector3(1.65,4.6,0.05),SEA if j%2 else BRICK)
				flag.rotation.y = TAU*j/8
				G.tube(c,pos+Vector3.UP*3.25,0.061,6.5,DARK)
				G.box(c,pos+Vector3.UP*6.35,Vector3(1.85,0.12,0.12),GOLD).rotation.y = flag.rotation.y
		for k in 11:
			G.box(c,a+Vector3(28,0.015,10-k*8),Vector3(0.16,0.03,4),LIGHT)
		batch(sector_first)
		streets(mid,i)
		build_zone(i,a,mid)
	for j in 30:
		var theta = TAU*j/30.0
		var rng = RandomNumberGenerator.new()
		rng.seed = 309+j
		preload("res://scripts/levels/alpine.gd").peak(c,ORIGIN+Vector3(cos(theta)*315,-40,sin(theta)*315),54,rng.randf_range(70,164),rng)
	for j in range(first,c.get_child_count()):
		var node = c.get_child(j)
		if node is MeshInstance3D:
			node.visibility_range_end = 520 if node.mesh is ArrayMesh else 145
		for m in node.find_children("*","MeshInstance3D",true,false):
			m.visibility_range_end = 260 if node.position.y > 28 else 135
	dynamic_start = c.props.size()


func build_zone(i,a,m):
	match i:
		0:
			for j in 12:
				var angle = j*TAU/12
				var b = m+Vector3(cos(angle)*15,0,sin(angle)*15)
				box(b+Vector3.UP*(1+j%4),Vector3(3.2,1+j%4,3.2),SEA if j%2 else GOLD)
				G.rod(c,b+Vector3.UP*7,m+Vector3.UP*17,0.075,DARK)
			box(m+Vector3.UP*14,Vector3(5,14,5),DARK)
			for j in 6:
				G.box(c,m+Vector3.UP*(4+j*1.8),Vector3(5.15,0.3,5.15),GOLD)
			c.sign_at(m+Vector3(0,8,2.61),"UP\nWE\nGO",1.3)
		1:
			for j in 12:
				var b = m+Vector3((j%3-1)*15,0,(1.5-floori(j/3.0))*16)
				var h = 4+(j*7)%13
				if j%3==1:
					box(b+Vector3.UP*h,Vector3(11,0.4,12),DARK)
					for side in [-1,1]:
						box(b+Vector3(side*5.25,h,0),Vector3(0.5,h,12),LIGHT)
					for level in range(3,h-1,3):
						box(b+Vector3(1,level,0),Vector3(8,0.26,10),LIGHT)
						box(b+Vector3(-4,level-1.5,0),Vector3(2,0.28,9.5),BRICK).rotation.x = 0.322
				else:
					box(b+Vector3.UP*h,Vector3(11,h,12),[BRICK,LIGHT,DARK][j%3])
				for k in range(2,h,3):
					box(b+Vector3(0,k,6.65),Vector3(6,0.24,1.3),SEA)
					for x in [-3.6,3.6] if j%3==1 else [-3.6,0,3.6]:
						G.box(c,b+Vector3(x,k-0.8,6.03),Vector3(2.1,1.35,0.09),"20465c")
				box(b+Vector3(3,h+1,-2),Vector3(2,1,2),DARK)
		2:
			for j in 8:
				var b = m+Vector3((j%2)*12-6,3+j*2,12-j*3)
				box(b,Vector3(12,0.42,5),LIGHT)
				for s in [-1,1]:
					G.box(c,b+Vector3(s*5,-b.y/2,0),Vector3(0.38,b.y,0.38),DARK)
			for side in [-1,1]:
				for y in range(0,28,3):
					G.rod(c,m+Vector3(-1.25,y,side*1.25),m+Vector3(1.25,y+3,side*1.25),0.14,DARK)
				for k in range(-21,22,3):
					G.rod(c,m+Vector3(k,29,side),m+Vector3(k+1.5,31,side),0.12,GOLD)
					G.rod(c,m+Vector3(k+1.5,31,side),m+Vector3(k+3,29,side),0.12,GOLD)
				G.box(c,m+Vector3(1,31,side),Vector3(45,0.18,0.2),GOLD)
			box(m+Vector3.UP*29,Vector3(2.4,29,2.4),GOLD)
			box(m+Vector3.UP*29,Vector3(46,1.2,2.5),GOLD)
			move(m+Vector3(-15,10,12),Vector3(5,0.5,5),Vector3.UP*10,0.52)
			var cab = move(m+Vector3(12,17,-3),Vector3(5,0.5,5),Vector3.RIGHT*8,0.58)
			for s in [-1,1]:
				G.tube(cab,Vector3(s*2,6,0),0.05,12,DARK)
		3:
			for j in 6:
				var z = -10-j*9
				var belt = box(a+Vector3(0,0.24,z),Vector3(16,0.24,7),DARK,"metal")
				belt.constant_linear_velocity = Vector3.RIGHT*(4 if j%2 else -4)
				for k in 9:
					G.box(belt,Vector3(k*1.8-7.2,0.13,0),Vector3(0.1,0.02,6.9),GOLD)
				move(a+Vector3(0,1.3,z),Vector3(12,0.4,0.4),Vector3.UP,0.8+j*0.13,"rotor").add_to_group("sweeper")
				G.tube(c,a+Vector3(13,5,z),2,10,BRICK)
		4,5:
			for j in 24:
				var h = 1.2+j*0.98
				var b = a+Vector3(sin(j*0.52)*7,h,-9-j*2.7)
				var rock = box(b,Vector3(5.3,h,3.4),"a7dced" if i==5 else "655c56","ice" if i==5 else "gravel")
				if i==5:
					rock.add_to_group("slippery")
				if i==5 and j%4==2:
					c.fragile(box(b+Vector3(-3.8,0.1,0),Vector3(2.4,0.32,3),"cef2fb","ice"))
				if j%5==2:
					c.fragile(box(b+Vector3(3.8,0.2,0),Vector3(2.5,0.4,3),GOLD))
		6:
			box(m+Vector3.UP*150,Vector3(10,150,10),DARK)
			for j in 150:
				var radial = Vector3.BACK.rotated(Vector3.UP,j*PI/8)
				var slab = box(m+radial*8+Vector3.UP*(j+1),Vector3(3.55,0.42,4.5),GOLD if j%10==9 else SEA)
				slab.rotation.y = j*PI/8
				if j%10==9:
					c.sign_at(slab.position+Vector3.UP*1.3,"%d м" % (j+1),0.55)
			c.flag(m+Vector3.UP*150)
		7:
			for j in 4:
				for s in [-1,1]:
					var angle = (0.18+j*0.09)*s
					var ramp = box(a+Vector3(j*11-16,0,-29+s*9),Vector3(10,0.36,18/cos(angle)),BRICK,"wood")
					ramp.rotation.x = -angle
					ramp.position.y = tan(absf(angle))*9-0.18
			for j in 6:
				c.parkour_vault(a+Vector3(0,0.72,-43-j*5),Vector3(4,0.72,0.27),GOLD,"rail","RAIL")
		8:
			for j in 7:
				var b = a+Vector3((j-3)*7,0,-16-abs(j-3)*3)
				var wall = box(b+Vector3.UP*15,Vector3(7,15,2),DARK)
				wall.set_meta("quality",0.73)
				wall.rotation.x = (j-3)*0.037
				for k in 23:
					var hold = box(b+Vector3(sin(k*1.7+j)*0.48,k*0.64+0.6,1.12+(k*0.64-7)*sin(wall.rotation.x)),Vector3(0.49+j*0.06,0.19,0.32),[GOLD,SEA,BRICK][j%3])
					hold.set_meta("quality",1.5-j*0.1)
					if j==6:
						c.fragile(hold)
				if j in [0,2,4]:
					box(b+Vector3(3.2,15,2.1),Vector3(0.5,15,5.5),BRICK)
			for k in 6:
				var p = a+Vector3(-14+k*5,0,-49)
				for s in [-1,1]:
					box(p+Vector3(0.78*s,7,0),Vector3(0.38,7,4),LIGHT,"metal")
				box(p+Vector3(0,7,-2.5),Vector3(3,0.5,1.4),GOLD)
		9,10:
			for j in 8:
				var b = a+Vector3(0,3.1,-9-j*8)
				var bar = Bar.new()
				bar.position = b
				c.add_child(bar)
				if i==10:
					machines.append([bar,b,Vector3.FORWARD*3,0.92,"cable"])
					G.rod(c,b+Vector3(0,3.2,4),b+Vector3(0,3.2,-4),0.08,GOLD)
				else:
					box(b+Vector3(0,-2.8,-4),Vector3(5,0.3,4),SEA).set_meta("bounce",12+j*0.6)
			if i==10:
				bridge(m+Vector3(9,3,20),20)
				rigging(m)
		11:
			for j in 8:
				var b = a+Vector3(0,0,-10-j*8)
				if j%2:
					c.sweeper(b,3)
				else:
					c.parkour_vault(b+Vector3.UP*0.8,Vector3(4,0.8,0.6),GOLD,"kong","KONG")
			c.sign_at(a+Vector3(0,3,-74),"ФИНИШ",0.75)
		12,17:
			if i==17:
				lab.build(self,m+Vector3.BACK*2)
			for j in KINDS.size():
				spawn(a+Vector3((j%7-3)*5,1,-9-floori(j/7.0)*9),j)
			for j in 6:
				box(m+Vector3(j*5-12,0.6+j*0.5,-8),Vector3(4,0.6+j*0.5,6),SEA)
			move(m+Vector3(0,1,-20),Vector3(10,0.4,2),Vector3.FORWARD,0.65,"seesaw")
		13:
			plate = box(a+Vector3(-4,0.14,-14),Vector3(5,0.14,5),GOLD)
			door = move(a+Vector3(0,5,-21),Vector3(7,5,1),Vector3.UP*5,0,"gate")
			for s in [-1,1]:
				box(a+Vector3(s*9,6,-21),Vector3(11,6,1),DARK)
			counterweight = spawn(a+Vector3(1,1,-9),13)
			c.sign_at(a+Vector3(0,6.4,-20),"12 КГ  /  ОТКРЫТЬ",0.52)
		14:
			for j in 5:
				var h = [3,6,10,16,24][j]
				move(a+Vector3(j*8-16,h*0.5,-13),Vector3(6,0.5,6),Vector3.UP*h*0.5,0.43)
				box(a+Vector3(j*8-16,h,-19),Vector3(6,h,6),BRICK)
				c.sign_at(a+Vector3(j*8-16,h+1,-16),"%d м" % h,0.5)
		15:
			for s in [-1,1]:
				box(m+Vector3(s*2,19,0),Vector3(1,19,49),DARK)
			for j in 11:
				box(a+Vector3(0,1.45*j,-12-j*4.4),Vector3(3,0.35,2.8),SEA)
		16:
			water = m
			var pool = G.box(c,m-Vector3.UP*2.7,Vector3(48,4.6,44),"358fae")
			var mat = pool.material_override.duplicate()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = 0.63
			mat.roughness = 0.14
			pool.material_override = mat
			for j in 7:
				move(m+Vector3(sin(j)*3,0,18-j*6),Vector3(4,0.38,4),Vector3.UP*0.35,1+j*0.09)
		18:
			for j in TRICKS.size():
				var h = 1.18 if j in [4,7,9] else 0.82
				var wide = 1.85 if j in [0,5] else 0.46
				c.parkour_vault(a+Vector3(-5 if j<5 else 5,h,-10-j%5*13),Vector3(4,h,wide),GOLD,TRICKS[j],TRICKS[j].to_upper())
		19:
			bridge(m+Vector3(9,0,21),22)
			for j in 5:
				box(m+Vector3(-6,0,16-j*8),Vector3(6,5,5),SEA)
			spawn(a+Vector3(-6,0.9,-8),2)


func bridge(base,count):
	for j in count:
		var at = base+Vector3.FORWARD*j*2
		var plank = move(at,Vector3(3,0.25,1.98),Vector3.UP*0.12,1.2,"bridge")
		plank.set_meta("phase",j*0.42)
		for s in [-1,1]:
			G.rod(c,at+Vector3(1.46*s,1.2,1),at+Vector3(1.46*s,1.2,-1),0.046,GOLD)
			G.tube(plank,Vector3(s*1.46,0.6,0),0.034,1.45,DARK)


func spawn(at,k):
	var sizes = [Vector3.ONE,Vector3(0.94,1.3,0.94),Vector3(1.3,0.2,5.4),Vector3(0.42,0.42,5),Vector3(1.1,0.2,4.7),Vector3.ONE,Vector3(1.2,0.34,1.2),Vector3(1.6,0.65,2.1),Vector3.ONE*0.68,Vector3(0.8,0.38,1),Vector3(0.6,4,0.6),Vector3(0.45,0.64,0.32),Vector3(0.56,0.74,0.22),Vector3.ONE*0.86]
	var size = sizes[k]
	var b = RigidBody3D.new()
	c.add_child(b)
	b.position = at
	b.mass = [6,14,12,22,10,19,7,32,1,11,9,4,3,18][k]
	b.collision_layer = 4
	b.collision_mask = 7
	b.continuous_cd = true
	b.set_meta("kind",k)
	b.set_meta("extent",size)
	var col = CollisionShape3D.new()
	b.add_child(col)
	if k in [1,6,10]:
		col.shape = CylinderShape3D.new()
		col.shape.radius = size.x*0.5
		col.shape.height = size.y
		G.tube(b,Vector3.ZERO,size.x/2,size.y,DARK if k==6 else BRICK)
		for s in [-1,1]:
			G.tube(b,Vector3.UP*size.y*s*0.37,size.x*0.51,0.065,LIGHT)
		if k in [6,10]:
			b.rotation.z = PI/2
	elif k in [5,8]:
		col.shape = SphereShape3D.new()
		col.shape.radius = size.x/2
		G.ball(b,Vector3.ZERO,size,GOLD if k==8 else "605851")
		b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.bounce = 0.79 if k==8 else 0.08
	else:
		col.shape = BoxShape3D.new()
		col.shape.size = size
		if k==4:
			for s in [-1,1]:
				G.box(b,Vector3(s*0.48,0,0),Vector3(0.12,0.2,4.7),GOLD)
			for j in 10:
				G.box(b,Vector3(0,0,j*0.46-2.07),Vector3(1,0.12,0.12),LIGHT)
		else:
			G.box(b,Vector3.ZERO,size,["c48246",DARK,"ac683e",DARK,SEA][k%5])
			if k==7:
				for x in [-0.67,0.67]:
					for z in [-0.75,0.75]:
						G.tube(b,Vector3(x,-0.26,z),0.21,0.22,DARK).rotation.z = PI/2
			elif k in [11,12]:
				G.tube(b,Vector3.UP*size.y*0.56,0.067,0.14,GOLD)
			else:
				for s in [-1,1]:
					G.box(b,Vector3(0,0,s*size.z*0.34),Vector3(size.x+0.02,size.y+0.02,0.06),GOLD)
	c.props.append(b)
	c.homes.append(b.transform)
	return b


func advance(clock,dt,players):
	if not built:
		return
	burden(players,dt)
	var load = 0.0
	for j in range(base_props,c.props.size()):
		var obj = c.props[j]
		var offset = obj.position - plate.position
		if absf(offset.x)<2.5 and absf(offset.z)<2.5 and offset.y<1.6 and offset.y>0 and not obj.is_in_group("carried"):
			load += obj.mass
		if in_water(obj.position):
			obj.apply_central_force((Vector3.UP*clampf((water.y-obj.position.y)*22,0,30)-obj.linear_velocity*2)*obj.mass)
	for entry in machines:
		var b = entry[0]
		var home = entry[1]
		var phase = clock*entry[3]+b.get_meta("phase",0.0)
		match entry[4]:
			"ladder","pendulum":
				swing_step(b,home,players,dt,entry[4]=="pendulum")
			"gate":
				b.position = b.position.move_toward(home + entry[2] if load>=12 else home,dt*3)
			"rotor":
				b.rotation.y = phase
			"seesaw","bridge":
				var pressure = 0.0
				var moment = 0.0
				var half = b.get_child(0).shape.size*0.5
				for p in players:
					var d = p.position - home
					if absf(d.x)<half.x and absf(d.z)<half.z and absf(d.y)<1.3:
						pressure += 0.44
						moment -= d.x*0.1
				b.rotation.z = lerpf(b.rotation.z,clampf(moment,-0.42,0.42),1-exp(-dt*5))
				if entry[4]=="bridge":
					b.position.y = lerpf(b.position.y,home.y+sin(phase)*0.12-pressure,1-exp(-dt*8))
			_:
				b.position = home + entry[2]*sin(phase)


func in_water(pos):
	if not built:
		return false
	var d = pos-water
	return absf(d.x)<24 and absf(d.z)<22 and d.y < -0.5 and d.y > -5.5


func streets(m,i):
	var accent = [GOLD,SEA,BRICK][i%3]
	for x in [-37,37]:
		G.box(c,m+Vector3(x,0.008,0),Vector3(6,0.016,100),"344150")
		G.box(c,m+Vector3(x,0.021,0),Vector3(0.12,0.008,100),LIGHT)
	for z in [-47,47]:
		G.box(c,m+Vector3(0,0.013,z),Vector3(80,0.016,6),"344150")
		for x in range(-32,33,8):
			G.box(c,m+Vector3(x,0.028,z),Vector3(3.2,0.01,0.14),GOLD)
	for side in [-1,1]:
		for z in [-40,40]:
			var pos = m+Vector3(side*30,0,z)
			G.tube(c,pos+Vector3.UP*2.7,0.085,5.4,DARK)
			G.box(c,pos+Vector3(0,5.36,0),Vector3(2.4,0.15,0.44),DARK)
			G.box(c,pos+Vector3(0,5.24,0),Vector3(2.2,0.12,0.4),"fff0bf")
			G.box(c,pos+Vector3(0,4,0),Vector3(1.7,1.08,0.15),accent)
			c.sign_at(pos+Vector3(0,4,0.09),"%02d" % (i+1),0.67)
	if i in [0,1,2,7,9,12,17]:
		for side in [-1,1]:
			for j in 3:
				var pos = m+Vector3(side*24,0,20-j*20)
				box(pos+Vector3.UP*0.52,Vector3(3.8,0.52,8),DARK)
				G.box(c,pos+Vector3.UP*0.53,Vector3(3.5,0.08,7.6),"547749")
				for k in 6:
					G.ball(c,pos+Vector3(sin(k*4),0.74,k-2.5),Vector3(1.2,0.84,1.45),["39735d","6e985c","609049"][k%3])


func rigging(m):
	# Swinging ladders, net and chain. Local anchors on the rungs follow the pendulum.
	for j in 3:
		var top = m+Vector3(-19+j*6,11,8)
		var width = [1.6,4.0,0.44][j]
		var rig = AnimatableBody3D.new()
		c.add_child(rig)
		rig.sync_to_physics = false
		rig.position = top
		rig.add_to_group("grip")
		rig.set_meta("quality",[1.1,1.35,0.91][j])
		rig.set_meta("swing_speed",0.0)
		machines.append([rig,top,Vector3.ZERO,0.0,"ladder"])
		for k in 16:
			var offset = Vector3.DOWN*(0.6+k*0.63)
			var col = CollisionShape3D.new()
			col.shape = BoxShape3D.new()
			col.shape.size = Vector3(width,0.19,0.18)
			col.position = offset
			rig.add_child(col)
			G.rod(rig,offset+Vector3.LEFT*width/2,offset+Vector3.RIGHT*width/2,0.085,GOLD if j==0 else LIGHT)
		for k in (8 if j==1 else 2):
			G.tube(rig,Vector3(width*(k/7.0-0.5 if j==1 else k-0.5),-5.12,0),0.037,10.3,DARK)
		box(top+Vector3.FORWARD*2,Vector3(6,0.6,4),SEA)
		for side in [-1,1]:
			G.box(c,top+Vector3(side*2.7,-5.5,-3.6),Vector3(0.36,11,0.36),DARK)
	var platform = move(m+Vector3(17,1.4,0),Vector3(5,0.45,5),Vector3.ZERO,0,"pendulum")
	platform.set_meta("swing_speed",0.0)
	box(m+Vector3(17,11.4,0),Vector3(8,0.44,6),DARK)
	for x in [-2,2]:
		for z in [-2,2]:
			G.tube(platform,Vector3(x,5,z),0.053,10,GOLD)
	for j in 6:
		var plank = box(m+Vector3(17,1.4,6+j*3),Vector3(3.4,0.28,3),BRICK,"wood")
		c.fragile(plank)
		plank.set_meta("capacity",108.0)


func swing_step(b,home,players,dt,platform):
	var angle = b.rotation.x
	var rate = b.get_meta("swing_speed")
	var torque = -sin(angle)*2.5-rate*0.48
	for p in players:
		var riding = b in p.grip.surfaces
		if platform:
			var local = b.to_local(p.position)
			riding = riding or (absf(local.x)<2.6 and absf(local.z)<2.6 and absf(local.y)<0.6)
		if riding:
			torque += clampf(p.velocity.z*0.21,-1.2,1.2) + (p.position.z-b.position.z)*0.065
	rate = clampf(rate+torque*dt,-1.25,1.25)
	angle = clampf(angle+rate*dt,-0.65,0.65)
	b.set_meta("swing_speed",rate)
	b.rotation.x = angle
	if platform:
		b.position = home + Vector3.UP*10 - b.basis.y*10


func burden(players,dt):
	var loads = {}
	for p in players:
		for grip in p.grip.surfaces:
			if grip and grip.has_meta("material_id"):
				var cell = grip.get_meta("fragile")
				loads[cell] = loads.get(cell,0.0)+p.cfg.body_mass/p.grip.count()
			elif grip and grip.has_meta("fragile"):
				var id = grip.get_meta("fragile")
				if c.break_times[id]<0:
					c.break_times[id] = c.clock
		for i in p.get_slide_collision_count():
			var hit = p.get_slide_collision(i)
			var support = hit.get_collider()
			if support.has_meta("capacity") and hit.get_normal().y>0.6:
				var id = support.get_meta("fragile")
				loads[id] = loads.get(id,0.0)+p.cfg.body_mass+(p.held.mass if p.held else 0)
	lab.advance(c,loads,dt)
	for id in loads:
		if lab.damage.has(id):
			continue
		if loads[id]>c.supports[id][0].get_meta("capacity") and c.break_times[id]<0:
			c.break_times[id] = c.clock-0.96
