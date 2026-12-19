extends RefCounted

const C = preload("res://scripts/player/controls.gd")

# A position-based active skeleton in world space. Goals are muscle targets,
# not rendered transforms. Constraints distribute corrections by inverse mass.
const HIP = 0
const CHEST = 1
const HEAD = 2
const ROOTS = [3, 6, 9, 12]
const WEIGHTS = [
	0.13, 0.10, 0.32, 0.46, 0.7, 1.0, 0.46, 0.7, 1.0, 0.36, 0.55, 0.85, 0.36, 0.55, 0.85
]
var spine = [Vector3.ZERO,Vector3.ZERO]
var spine_old = spine.duplicate()
var pos = []
var old = []
var goals = []
var links = []
var soles = [null, null]
var pins = [null, null]
var fresh = true
# Per-joint inhibition decays independently after impacts.
var shock = PackedFloat32Array()
var strength := 1.0
var volumes = []
var torque := Vector3.ZERO
var reaction := Vector3.ZERO
var last := Vector3.ZERO
var feedback := Vector3.ZERO


func _init():
	shock.resize(15)
	for i in 15:
		pos.append(Vector3.ZERO)
		old.append(Vector3.ZERO)
		goals.append(Vector3.ZERO)
	links = [
		[HIP, CHEST, 0.49],
		[CHEST, HEAD, 0.235],
		[3, 6, 0.45],
		[9, 12, 0.29],
		[3, 9, 0.5],
		[6, 12, 0.5],
		[3, 12, 0.61],
		[6, 9, 0.61]
	]
	for root in ROOTS:
		var arm = root < 9
		links.append([CHEST if arm else HIP, root, 0.225 if arm else 0.145])
		links.append([root, root + 1, 0.445 if arm else 0.435])
		links.append([root + 1, root + 2, 0.45 if arm else 0.437])


	# Each capsule spans two simulated masses. End caps cover the joints.
	for pair in [[0, 1, 0.175], [1, 2, 0.148], [3, 6, 0.105], [9, 12, 0.124]]:
		add_volume(pair[0], pair[1], pair[2])
	for root in ROOTS:
		add_volume(root, root + 1, 0.079 if root < 9 else 0.098)
		add_volume(root + 1, root + 2, 0.084 if root < 9 else 0.101)


func add_volume(a, b, radius):
	var query = PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 5
	var shape = CapsuleShape3D.new()
	shape.radius = radius
	query.shape = shape
	volumes.append([a, b, shape, query])


func target(i, base, end, pole):
	var root = ROOTS[i]
	var half = 0.447 if i < 2 else 0.436
	var d = (end - base).limit_length(2 * half - 0.002)
	var elbow = pole.slide(d.normalized()).normalized()
	goals[root] = base
	goals[root + 1] = (
		base + d * 0.5 + elbow * sqrt(maxf(0, half * half - d.length_squared() * 0.25))
	)
	goals[root + 2] = base + d


func weight(i):
	if (i == 11 and soles[0] != null) or (i == 14 and soles[1] != null):
		return 0.0
	if (i == 5 and pins[0] != null) or (i == 8 and pins[1] != null):
		return 0.0
	return WEIGHTS[i]


func constrain(a, b, length):
	var d = pos[b] - pos[a]
	var wa = weight(a)
	var wb = weight(b)
	if wa + wb == 0:
		return
	var delta = d * (1.0 - length / maxf(0.0001, d.length())) / (wa + wb)
	if a in [3, 6] and b in [9, 12]:
		delta *= 0.065
	pos[a] += delta * wa
	pos[b] -= delta * wb


func step(p, dt):
	var falling = p.state == "fall"
	var reset = fresh or last.distance_to(p.position) > 1.65
	var travel = Vector3.ZERO if reset else p.position - last
	last = p.position
	fresh = false
	torque = Vector3.ZERO
	reaction = Vector3.ZERO
	strength = 0.55 * (1 - smoothstep(0, 0.24, p.tumble)) if falling else (1.0 if reset else move_toward(strength, 1.0, dt * 3.2))
	pins = p.grip.render_points()
	for i in 15:
		if reset:
			pos[i] = goals[i]
			old[i] = pos[i]
		shock[i] = 0 if reset else maxf(0,shock[i]-dt*1.65)
		var core = i <= 1
		var joint_root = i in [3, 6, 9, 12]
		var muscle = 0.17 if core else (0.20 if joint_root else (0.075 if i == 2 else 0.078))
		if i in [10, 11, 13, 14] and p.state == "run":
			muscle = 0.18
		elif i in [3, 4, 5, 6, 7, 8] and p.state == "run":
			muscle = 0.19 if joint_root else 0.145
		if p.state == "hang" and i >= 9:
			muscle = 0.058
		elif p.state == "air":
			muscle = 0.24 if absf(p.roll) > 0.25 or p.previous & C.TUCK else 0.11
		muscle = lerpf(0.045 if core else (0.04 if joint_root else 0.004), muscle, strength)
		# Protect the head with active arms even as the legs and trunk go limp.
		if i in [4, 5, 7, 8]:
			var brace = p.get_node("Rig").feet.blend[0 if i < 6 else 1]
			muscle = lerpf(muscle, 0.34, brace)
		if i>=3:
			var root = 3+floori((i-3)/3.0)*3
			var extension = pos[root].distance_to(pos[root+2])
			var leverage = 1.0-0.18*smoothstep(0.78,0.91,extension)
			muscle *= (1.0-shock[i]*0.82)*leverage
		var drag = lerpf(0.95, 0.64 if core or joint_root else 0.80, strength)
		var inertial = (pos[i] - old[i]).limit_length(0.4)
		old[i] = pos[i]
		pos[i] += inertial * drag + travel * (1 - drag) + Vector3.DOWN * p.cfg.gravity * dt * dt
		pos[i] += (goals[i] - pos[i]) * clampf(muscle * p.cfg.muscle, 0.005, 0.74)
	for i in 2:
		if soles[i] != null:
			pos[11 + i * 3] = p.get_node("Rig").feet.boots[i]
		if pins[i] != null:
			pos[5 + 3 * i] = pins[i]
	for it in 6:
		for link in links:
			constrain(link[0], link[1], link[2])
		for root in ROOTS:
			if pos[root].distance_squared_to(pos[root + 2]) < 0.042:
				constrain(root, root + 2, 0.205)
			var span = pos[root].distance_to(pos[root+2])
			if span > (0.893 if root<9 else 0.87):
				constrain(root,root+2,0.893 if root<9 else 0.87)
			var middle = pos[root + 1]
			var line = pos[root + 2] - pos[root]
			var line_sq = line.length_squared()
			if line_sq > 0.001:
				var closest = pos[root] + line * clampf((middle - pos[root]).dot(line) / line_sq, 0.0, 1.0)
				var perp = middle - closest
				var preferred = goals[root + 1] - (goals[root] + goals[root + 2]) * 0.5
				var preferred_perp = preferred - line * (preferred.dot(line) / line_sq)
				if preferred_perp.length_squared() > 0.0001 and perp.dot(preferred_perp) < 0.0:
					pos[root + 1] += (
						preferred_perp.normalized() * maxf(perp.length(), 0.04) - perp
					) * 0.55
		# Keep the head above the shoulders and prevent limbs folding into the torso.
		for pair in [[2,5,0.18],[2,8,0.18],[4,7,0.16],[4,10,0.15],[7,13,0.15],[0,4,0.2],[0,7,0.2],[0, 2, 0.62], [1, 5, 0.245], [1, 8, 0.245], [10, 13, 0.19], [11, 14, 0.19]]:
			if pos[pair[0]].distance_to(pos[pair[1]]) < pair[2]:
				constrain(pair[0], pair[1], pair[2])
		if it == 2 or it == 5:
			contacts(p, dt, it == 5)
	for i in 2:
		var target_pos = pos[0].lerp(pos[1],(i+1)/3.0)
		var speed = Vector3.ZERO if reset else (spine[i]-spine_old[i]-travel)*0.72
		spine_old[i] = target_pos if reset else spine[i]
		var flex = Vector3.ZERO if reset else (spine[i]+travel+speed-target_pos).limit_length(0.085)
		spine[i] = target_pos+flex*(1.0-strength*0.28)
		var center = pos[0] if not i else pos[1]
		pos[i] = center+flex*0.038
	feedback = (reaction + (pos[1] - goals[1]) * 34 + (pos[0] - goals[0]) * 26).limit_length(9)


func contacts(p, dt, final_pass):
	if p.state == "vault":
		return
	var space = p.get_world_3d().direct_space_state
	for volume in volumes:
		var a = volume[0]
		var b = volume[1]
		var shape = volume[2]
		var query = volume[3]
		var axis: Vector3 = pos[b] - pos[a]
		if axis.length_squared() < 0.00001:
			continue
		shape.height = axis.length() + shape.radius * 2
		query.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())), (pos[a] + pos[b]) * 0.5)
		query.exclude = [p.held.get_rid()] if p.held else []
		var hit = space.get_rest_info(query)
		if hit.is_empty():
			continue
		var t = clampf((hit.point - pos[a]).dot(axis) / axis.length_squared(), 0, 1)
		var normal: Vector3 = hit.normal
		var depth = shape.radius - normal.dot(pos[a] + axis * t - hit.point)
		var wa = weight(a) * (1 - t)
		var wb = weight(b) * t
		var effective = wa * (1 - t) + wb * t
		if depth <= 0 or effective < 0.01:
			continue
		var relative = (pos[a] - old[a]).lerp(pos[b] - old[b], t) - hit.linear_velocity * dt
		var speed = maxf(0, -relative.dot(normal))
		if not final_pass and speed/dt>5.5 and not fresh:
			var severity = clampf((speed/dt-5.5)*0.065,0,1)
			shock[a] = maxf(shock[a],severity*(1-t))
			shock[b] = maxf(shock[b],severity*t)
		var correction = normal * minf(depth, 0.16)
		var impulse = normal * speed - relative.slide(normal).limit_length(speed * 0.45)
		# Move history with the penetration correction so it cannot launch the limb.
		for i in [a, b]:
			var scale = minf(1.6, (wa if i == a else wb) / effective)
			pos[i] += correction * scale
			old[i] += (correction - impulse) * scale
		# Off-centre impacts twist the posture controller on the next tick.
		torque += (hit.point - pos[HIP]).cross(impulse) * 12.0
		reaction += correction * 24 + impulse * 18
		var obj = instance_from_id(hit.collider_id)
		if obj is RigidBody3D and not obj.freeze and not final_pass:
			var push = (impulse + correction * 0.18).limit_length(0.12)
			obj.apply_impulse(-push * 0.12 / dt, hit.point - obj.global_position)
