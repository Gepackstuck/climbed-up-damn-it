extends Node3D
const G = preload("res://scripts/geo.gd")
const N = 18
var points = PackedVector3Array()
var old = PackedVector3Array()
var links = []
var rest = 5.5
var stiffness = 1450.0
var strength = 5900.0
var density = 0.14
var fatigue = 0.0
var broken = false
var tension = 0.0
var hooks = []
var bends = []
var route = []
var grips = []
var ray = PhysicsRayQueryParameters3D.new()


func _ready():
	ray.collision_mask = 5
	for i in N:
		links.append(G.tube(self,Vector3.ZERO,0.029,1,"f7db62",0.029,6))
	for i in 2:
		G.ball(self,Vector3.ZERO,Vector3.ONE*0.13,"d85033")


func bind(a,at,b,to):
	for grip in grips:
		grip.free()
	grips.clear()
	broken = false
	fatigue = 0.0
	tension = 0.0
	hooks = [[a,a.to_local(at)],[b,b.to_local(to)]]
	ray.exclude = [a.get_rid(),b.get_rid()]
	for i in range(1,N):
		var grip = Node3D.new()
		add_child(grip)
		grips.append(grip)
	rest = maxf(0.65,at.distance_to(to)+0.1)
	reset(at,to)


func reset(a,b,preserve_guides = false):
	points.clear()
	bends = bends.filter(func(bend): return bend[3]) if preserve_guides else []
	for i in N+1:
		points.append(a.lerp(b,float(i)/N))
	old = points.duplicate()


func cast(space,a,b):
	if a.distance_squared_to(b)<0.000001:
		return {}
	ray.from = a
	ray.to = b
	return space.intersect_ray(ray)


func path(space,a,b):
	for i in range(bends.size()-1,-1,-1):
		var anchor = bends[i]
		var obj = anchor[0]
		if not is_instance_valid(obj) or not obj.collision_layer:
			bends.remove_at(i)
		else:
			anchor[2] = obj.to_global(anchor[1])
	route = [a]
	for anchor in bends:
		route.append(anchor[2])
	route.append(b)
	for i in range(route.size()-2,0,-1):
		if not bends[i-1][3] and not cast(space,route[i-1],route[i+1]):
			bends.remove_at(i-1)
			route.remove_at(i)
	if bends.size()<6:
		for i in route.size()-1:
			var hit = cast(space,route[i],route[i+1])
			if not hit or not hit.collider is StaticBody3D:
				continue
			var obj = hit.collider
			var point = hit.position+hit.normal*0.07
			var shape = obj.get_child(0)
			if shape is CollisionShape3D and shape.shape is BoxShape3D:
				var local = shape.to_local(point)
				var extent = shape.shape.size*0.5
				var normal = shape.global_basis.inverse()*hit.normal
				var best = INF
				for axis in 3:
					if absf(normal[axis])>0.5:
						continue
					for signum in [-1,1]:
						var edge = local
						edge[axis] = (extent[axis]+0.07)*signum
						var candidate = shape.to_global(edge)
						var cost = candidate.distance_to(route[i])+candidate.distance_to(route[i+1])
						if cost<best:
							point = candidate
							best = cost
			if point.distance_to(route[i])>0.08 and point.distance_to(route[i+1])>0.08:
				bends.insert(i,[obj,obj.to_local(point),point,false])
				route.insert(i+1,point)
				break
	var length = 0.0
	for i in route.size()-1:
		length += route[i].distance_to(route[i+1])
	return length


func integrate(a,b,dt):
	if points.is_empty() or points[0].distance_to(a)>5 or points[N].distance_to(b)>5:
		reset(a,b,true)
	var space = get_world_3d().direct_space_state
	var length = path(space,a,b)
	var pins = {0:a,N:b}
	var running = 0.0
	var last = 0
	for i in range(1,route.size()-1):
		running += route[i-1].distance_to(route[i])
		last = clampi(roundi(running*N/maxf(length,0.001)),last+1,N-route.size()+i+1)
		pins[last] = route[i]
	for i in N+1:
		if pins.has(i):
			points[i] = pins[i]
			old[i] = points[i]
			continue
		var point = points[i]
		points[i] += (point-old[i]).limit_length(0.32)*exp(-1.6*dt)+Vector3.DOWN*9.81*dt*dt
		old[i] = point
	var gap = maxf(rest,length)/N
	for it in 7:
		for i in N:
			var d = points[i+1]-points[i]
			var size = d.length()
			if size<=gap:
				continue
			var fix = d*(1-gap/size)
			if not pins.has(i):
				points[i] += fix*(1 if pins.has(i+1) else 0.5)
			if not pins.has(i+1):
				points[i+1] -= fix*(1 if pins.has(i) else 0.5)
	for i in range(1,N):
		if pins.has(i):
			continue
		var hit = cast(space,old[i],points[i])
		if hit:
			points[i] = hit.position+hit.normal*0.034
			old[i] = points[i]
	return length


func draw(ratio):
	if points.is_empty():
		return
	for i in N:
		G.span(links[i],points[i],points[i+1])
		links[i].material_override = G.mat("ff4930" if ratio>0.7 else "ffda55")
	get_child(N).position = points[0]
	get_child(N+1).position = points[N]


func tick(dt):
	for hook in hooks:
		if not is_instance_valid(hook[0]) or not hook[0].collision_layer:
			broken = true
			return
	var a = hooks[0][0].to_global(hooks[0][1])
	var b = hooks[1][0].to_global(hooks[1][1])
	var length = integrate(a,b,dt)
	for i in grips.size():
		var grip = grips[i]
		grip.position = points[i+1]
		if not hooks[0][0] is CharacterBody3D and not grip.is_in_group("rope_grip"):
			grip.add_to_group("rope_grip")
	var stretch = maxf(0,length-rest)
	var dirs = [a.direction_to(route[1]),b.direction_to(route[-2])]
	var speed = 0.0
	for i in 2:
		var obj = hooks[i][0]
		if obj is CharacterBody3D or obj is RigidBody3D:
			speed -= dirs[i].dot(obj.velocity if obj is CharacterBody3D else obj.linear_velocity)
	var reactions = []
	for i in bends.size():
		var anchor = bends[i]
		var obj = anchor[0]
		if obj is RigidBody3D:
			var at = anchor[2]
			var offset = at-obj.global_position
			var pull = at.direction_to(route[i])+at.direction_to(route[i+2])
			speed -= pull.dot(obj.linear_velocity+obj.angular_velocity.cross(offset))
			reactions.append([obj,pull,offset])
	tension = maxf(0,stiffness*stretch+speed*190) if stretch>0 else 0.0
	fatigue = maxf(0,fatigue+dt*(tension/strength-0.8))
	if tension>strength*1.65 or fatigue>0.32:
		broken = true
		return
	for i in 2:
		var obj = hooks[i][0]
		var force = dirs[i]*tension+Vector3.DOWN*rest*density*4.905
		if obj is CharacterBody3D:
			obj.force += force/obj.cfg.body_mass
		elif obj is RigidBody3D:
			obj.apply_force(force.limit_length(obj.mass*110),obj.global_basis*hooks[i][1])
	for reaction in reactions:
		var obj = reaction[0]
		obj.apply_force((reaction[1]*tension).limit_length(obj.mass*110),reaction[2])
	draw(tension/strength)
