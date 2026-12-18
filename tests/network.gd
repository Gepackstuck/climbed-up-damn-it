extends SceneTree
# Start two independent processes. Each supplies input through the same simulation
# entry point used by the local controller, with no writes to saved progress.
var game
var role = ""
var frames = 0
var jumps = [-11.3, -16.98, -22.63, -28.18]
var peak = 0.0
var route = false
var reported = false


func _initialize():
	call_deferred("start")


func start():
	var args = OS.get_cmdline_user_args()
	role = args[0]
	route = args.has("route")
	game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.steering = drive
	game.select(role, "127.0.0.1")


func drive():
	if not game.link:
		return game.NEUTRAL
	frames += 1
	peak = maxf(peak, game.link.tension)
	if frames % 120 == 0:
		print(role, " ", game.players[0].position, " ", game.players[1].position, " peak=", peak)
	if route:
		var p = game.players[game.local]
		var z = p.position.z
		if game.won:
			if not reported:
				print(role, " SUMMIT")
			reported = true
			if role == "client":
				quit()
			return game.NEUTRAL
		if z < -34.4:
			return game.NEUTRAL
		var bits = 6 if (z < -2 and z > -5) or z < -30 else 0
		if not jumps.is_empty() and z <= jumps[0]:
			bits |= 1
			jumps.pop_front()
		var pitch = 0.56 if p.grip.count() == 0 and p.grip.mantle <= 0 else -0.85
		return [Vector3.FORWARD, 0, bits, pitch]
	if role == "host":
		return game.NEUTRAL
	if frames >= 265 and peak > 0.1 and game.players[1].position.y > 3.9:
		print("CLIENT climb and link OK")
		quit()
	return [Vector3.FORWARD, 0, 14]


func _physics_process(_dt):
	if not game:
		return false
	if role == "host" and frames > 0 and not game.link:
		var success = game.won if route else peak > 0.1 and frames >= 240
		print("HOST disconnect ", success)
		quit(0 if success else 1)
	elif game.tick > 820:
		printerr("Network test timed out")
		quit(1)
	return false
