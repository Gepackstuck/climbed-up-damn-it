extends Node

const C = preload("res://scripts/player/controls.gd")
const PORT = 28480
signal joined
signal lost(reason)
signal received(frame)
var peer: ENetMultiplayerPeer
var guest := 0
var command = [Vector3.ZERO, 0.0, 0, 0.0]
var age := 0.0
var pending := false
var sequence := 0
var ack := 0
var history = {}
var prop_frames = {}
var edges := 0
var last_jump := 0
var previous_bits := 0


func _ready():
	multiplayer.peer_connected.connect(
		func(id):
			if multiplayer.is_server():
				guest = id
				joined.emit()
	)
	multiplayer.peer_disconnected.connect(
		func(id):
			if guest == id:
				guest = 0
				command = [Vector3.ZERO, 0.0, 0, 0.0]
				ack = 0
				edges = 0
				lost.emit("Напарник вышел")
	)
	multiplayer.connection_failed.connect(
		func(): lost.emit("Нет ответа от хоста • проверьте IP и UDP 28480")
	)
	multiplayer.server_disconnected.connect(func(): lost.emit("Хост отключился"))


func start(address = ""):
	stop()
	peer = ENetMultiplayerPeer.new()
	var result = peer.create_server(PORT, 1) if address == "" else peer.create_client(address, PORT)
	if result != OK:
		peer = null
		return false
	multiplayer.multiplayer_peer = peer
	pending = address != ""
	age = 0
	return true


func stop():
	if peer:
		peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer = null
	pending = false
	guest = 0
	ack = 0
	edges = 0
	sequence = 0
	last_jump = 0
	previous_bits = 0
	history.clear()
	prop_frames.clear()
	command = [Vector3.ZERO, 0.0, 0, 0.0]


func send_input(input, pos):
	if not peer or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	sequence += 1
	history[sequence] = pos
	history.erase(sequence - 120)
	# Repeat the press timestamp so one lost packet cannot swallow a short jump.
	if input[2] & C.JUMP and not previous_bits & C.JUMP:
		last_jump = sequence
	previous_bits = input[2]
	control.rpc_id(1, sequence, input[0], input[1], input[2], input[3] if input.size() > 3 else 0.0, last_jump)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func control(seq: int, move: Vector3, yaw: float, bits: int, pitch: float, jump_seq: int):
	if multiplayer.get_remote_sender_id() != guest or guest == 0 or seq <= ack:
		return
	if not is_finite(pitch) or absf(pitch) > 1.3:
		return
	if not move.is_finite() or not is_finite(yaw) or absf(yaw) > 1000 or bits < 0 or bits > 32767:
		return
	if jump_seq > ack and jump_seq <= seq and seq - jump_seq <= 6:
		edges |= C.JUMP
	ack = seq
	age = 0
	edges |= bits & ~command[2]
	command = [Vector3(move.x, 0, move.z).limit_length(1), yaw, bits, pitch]


func consume(dt):
	age += dt
	if age > 0.35:
		command = [Vector3.ZERO, 0.0, 0, 0.0]
	var result = [command[0], command[1], command[2] | edges, command[3]]
	edges = 0
	return result


func publish(players, course, link, checkpoint, won, elapsed):
	var states = []
	for p in players:
		states.append(
			[
				p.position,
				p.velocity,
				p.facing,
				p.roll,
				p.state,
				p.grip.points,
				p.grip.stamina,
				p.tumble,
				p.tied or p.held != null,
				p.held != null,
				p.previous,
				p.aim,
				p.grip.on_bar,
				p.grip.axis,
				p.grip.effort,
				p.grip.pump,
				p.balance.sway,
				p.motion.roll_time,
				p.vault.snapshot(),
				p.buttons, p.motion.bank, p.motion.twist, p.motion.handstand, p.motion.cart_side, p.posture
			]
		)
	# Keep rigid body batches below the transport MTU, independent from player snapshots.
	var props = {}
	for i in course.props.size():
		var obj = course.props[i]
		if obj.position.distance_squared_to(players[1].position)<10000:
			props[i] = obj.transform
			if props.size()==12:
				objects.rpc_id(guest,course.clock,props)
				props = {}
	if not props.is_empty():
		objects.rpc_id(guest,course.clock,props)
	snapshot.rpc_id(
		guest, [ack, states, {}, course.clock, link.tension, checkpoint, won, elapsed, PackedFloat32Array(course.break_times)]
	)


@rpc("authority","call_remote","unreliable",3)
func objects(stamp:float,batch:Dictionary):
	for id in batch:
		if not prop_frames.has(id) or prop_frames[id][0]<stamp:
			prop_frames[id] = [stamp,batch[id]]


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func snapshot(frame: Array):
	if multiplayer.is_server():
		return
	pending = false
	received.emit(frame)
