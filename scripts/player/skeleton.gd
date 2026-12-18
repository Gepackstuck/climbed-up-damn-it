extends RefCounted

# A position-based active skeleton in world space. Goals are muscle targets,
# not rendered transforms. Constraints distribute corrections by inverse mass.
const HIP = 0
const CHEST = 1
const HEAD = 2
const ROOTS = [3, 6, 9, 12]
const WEIGHTS = [
	0.13, 0.10, 0.32, 0.46, 0.7, 1.0, 0.46, 0.7, 1.0, 0.36, 0.55, 0.85, 0.36, 0.55, 0.85
]
var pos = []
var old = []
var goals = []
var links = []
var pins = [null, null]
var fresh = true
var last := Vector3.ZERO
var feedback := Vector3.ZERO


func _init():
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
	if (i == 5 and pins[0] != null) or (i == 8 and pins[1] != null):
		return 0.0
	return WEIGHTS[i]


func constrain(a, b, length):
	var d = pos[b] - pos[a]
	var wa = weight(a)
	var wb = weight(b)
	var delta = d * (1.0 - length / maxf(0.0001, d.length())) / (wa + wb)
	pos[a] += delta * wa
	pos[b] -= delta * wb


func step(p, dt):
	var falling = p.state == "fall"
	var reset = fresh or last.distance_to(p.position) > 1.65
	var travel = Vector3.ZERO if reset else p.position - last
	last = p.position
	fresh = false
	pins = p.grip.points
	for i in 15:
		if reset:
			pos[i] = goals[i]
			old[i] = pos[i]
		var mass_center = i <= 1 or i == 3 or i == 6 or i == 9 or i == 12
		var muscle = 0.36 if mass_center else (0.22 if i == 2 else 0.155)
		if falling:
			muscle = 0.112 if mass_center else 0.015
		elif p.state == "hang" and i >= 9:
			muscle = 0.064
		elif p.state == "air":
			muscle = 0.24 if absf(p.roll) > 0.25 else 0.10
		var drag = 0.89 if falling else (0.48 if mass_center else 0.61)
		var inertial = (pos[i] - old[i]).limit_length(0.4)
		old[i] = pos[i]
		pos[i] += inertial * drag + travel * (1 - drag) + Vector3.DOWN * p.cfg.gravity * dt * dt
		pos[i] += (goals[i] - pos[i]) * clampf(muscle * p.cfg.muscle, 0.005, 0.74)
	for i in 2:
		if pins[i] != null:
			pos[5 + 3 * i] = pins[i]
	for it in 6:
		for link in links:
			constrain(link[0], link[1], link[2])
		# A folded joint cannot reverse through the proximal segment.
		for root in ROOTS:
			if pos[root].distance_squared_to(pos[root + 2]) < 0.042:
				constrain(root, root + 2, 0.205)
		if it == 2 or it == 5:
			contacts(p, falling)
	feedback = ((pos[1] - goals[1]) * 34 + (pos[0] - goals[0]) * 26).limit_length(9)


func contacts(p, falling):
	var space = p.get_world_3d().direct_space_state
	for i in [0, 1, 2, 4, 5, 7, 8, 10, 11, 13, 14] if falling else [5, 8, 11, 14]:
		if weight(i) == 0:
			continue
		var radius = 0.08 if i > 2 else 0.155
		var origin = p.position + Vector3.UP * 0.81
		var dir = origin.direction_to(pos[i])
		var hit = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(origin, pos[i] + dir * radius, 5)
		)
		if hit:
			pos[i] = hit.position + hit.normal * radius
			old[i] = old[i].lerp(pos[i], 0.42)
