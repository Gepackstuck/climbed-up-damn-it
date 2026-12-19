extends RefCounted
const G = preload("res://scripts/geo.gd")
const TYPES = [
	["Дерево","aa6438",58,1.8,0.12,5], ["Лёд","92deff",42,0.85,0.26,7],
	["Камень","99968e",108,3.8,0.17,4], ["Стекло","64b3c9",31,0.36,0.45,9],
	["Сталь","53677b",134,5.0,0.05,3], ["Ткань","c65e44",62,2.4,0.035,6]
]
var damage = {}
var previous = {}
var impact_speed = {}
var origin


func build(d,m):
	origin = m
	for j in TYPES.size():
		var t = TYPES[j]
		var at = m+Vector3((j-2.5)*3.3,1,0)
		d.c.sign_at(at+Vector3(0,1.3,-4),"%s  %d кг" % [t[0],t[2]],0.25)
		for k in 3:
			var b = d.box(at+Vector3.FORWARD*k*1.72,Vector3(2.85,0.18,1.68),t[1],["wood","ice","gravel","concrete","metal","wood"][j])
			if j==1:
				b.add_to_group("slippery")
			b.set_meta("capacity",t[2])
			b.set_meta("material_id",j)
			d.c.fragile(b)
			damage[b.get_meta("fragile")] = 0.0


func advance(c,loads,dt):
	if origin==null:
		return
	for obj in c.props:
		var delta = obj.position-origin
		var key = obj.get_instance_id()
		if absf(delta.x)>14 or absf(delta.z+1.72)>6 or absf(delta.y)>6 or obj.is_in_group("carried"):
			impact_speed.erase(key)
			continue
		if not obj.contact_monitor:
			obj.max_contacts_reported = 12
			obj.contact_monitor = true
		var speed = impact_speed.get(key,0.0)
		impact_speed[key] = maxf(0,-obj.linear_velocity.y)
		var contacts = []
		for support in obj.get_colliding_bodies():
			if support.has_meta("material_id") and support.collision_layer and obj.position.y>support.position.y:
				contacts.append(support.get_meta("fragile"))
		for id in contacts:
			loads[id] = loads.get(id,0.0)+obj.mass*(1+speed)/contacts.size()
	for id in damage:
		var body = c.supports[id][0]
		var t = TYPES[body.get_meta("material_id")]
		var age = c.clock-c.break_times[id]
		if c.break_times[id]>=0:
			if age>=1.25 and damage[id]>=0:
				shatter(c,body,t,id)
				damage[id] = -1.0
			continue
		var load = loads.get(id,0.0)/t[2]
		var shock = maxf(0,load-previous.get(id,0.0))
		previous[id] = load
		damage[id] = clampf(maxf(0,damage[id])+shock*t[4]+dt*(maxf(0,load-0.7)/t[3] if load else -0.14),0,1)
		body.rotation.z = damage[id]*0.095
		body.position.y = c.supports[id][1].y-minf(1,load)*[0.04,0.01,0,0,0.08,0.24][body.get_meta("material_id")]
		if damage[id]>=1:
			c.break_times[id] = maxf(0,c.clock-1.08)


func shatter(c,body,t,id):
	for neighbor in [id-1,id+1]:
		if damage.has(neighbor) and damage[neighbor]>=0 and c.supports[neighbor][0].get_meta("material_id")==body.get_meta("material_id"):
			damage[neighbor] += 0.32
	for i in t[5]:
		var chunk = RigidBody3D.new()
		chunk.collision_layer = 0
		chunk.collision_mask = 1
		chunk.mass = t[2]*0.08/t[5]
		var collider = CollisionShape3D.new()
		collider.shape = BoxShape3D.new()
		var size = Vector3(2.75/t[5],0.13,1.55)
		collider.shape.size = size
		chunk.add_child(collider)
		G.box(chunk,Vector3.ZERO,size,t[1])
		c.add_child(chunk)
		chunk.position = c.supports[id][1]+Vector3.RIGHT*((i+0.5)/t[5]-0.5)*2.8
		chunk.linear_velocity = Vector3(sin(i),0.7,cos(i))
		chunk.angular_velocity = Vector3(2,sin(i),i-3)
		c.get_tree().create_timer(2.4,false,true).timeout.connect(chunk.queue_free)
