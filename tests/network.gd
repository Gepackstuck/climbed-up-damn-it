extends SceneTree
# Start two independent processes. Each supplies input through the same simulation
# entry point used by the local controller, with no writes to saved progress.
var game
var role = ""
var frames = 0
var pilot = preload("res://tests/pilot.gd").new()
var peak = 0.0
var district = false
var campus = false
var route = false
var swing_test = false
var launched = false
var reported = false


func _initialize():
	call_deferred("start")


func start():
	var args = OS.get_cmdline_user_args()
	role = args[0]
	district = args.has("district")
	campus = args.has("campus")
	route = args.has("route")
	swing_test = args.has("swing")
	game = preload("res://scenes/levels/movement_test.tscn").instantiate()
	root.add_child(game)
	game.test_mode = true
	game.audio.enabled = false
	game.steering = drive
	if district:
		game.ui.stage.selected = 18
	game.select("free_host" if district and role=="host" else "campus_host" if campus and role == "host" else role, "127.0.0.1")
	if district and role=="host":
		game.players[0].respawn(game.course.district.start(18)+Vector3.RIGHT*4.45)
	if swing_test and role == "host":
		game.checkpoint = 6
		game.players[0].respawn(game.course.spawns[6])


func drive():
	if not game.link:
		return game.NEUTRAL
	frames += 1
	peak = maxf(peak, game.link.tension)
	if frames % 120 == 0:
		print(role, " ", game.players[0].position, " ", game.players[1].position, " peak=", peak)
	if district:
		if game.checkpoint != game.FIRST+18:
			return game.NEUTRAL
		var goal = game.course.district.start(18).z-67
		if game.players.all(func(q): return q.position.z < goal and q.position.y > -0.5):
			if not reported:
				print(role," district finish")
			reported = true
			if role=="client" and frames>720:
				quit()
			return game.NEUTRAL
		var q = game.players[game.local]
		return [Vector3.FORWARD,0,0,0] if q.position.z >= goal-1 else game.NEUTRAL
	if campus:
		if role == "host" and frames == 10:
			var key = InputEventKey.new()
			key.pressed = true
			key.keycode = KEY_BRACKETRIGHT
			game._unhandled_input(key)
		if game.checkpoint != game.course.spawns.size() + 1:
			return game.NEUTRAL
		if game.players.all(func(q): return q.position.z < -11 and q.position.y > 7.9):
			if not reported:
				print(role, " campus finish")
			reported = true
			if role == "client":
				quit()
			return game.NEUTRAL
		return [Vector3.FORWARD, 0, 0, 0] if game.players[game.local].position.z >= -11.5 else game.NEUTRAL
	if swing_test:
		var actor = game.players[game.local]
		var distance = game.course.spawns[6].z - actor.position.z
		if game.players.all(cleared_bar):
			if not reported:
				print(role, " landed after swing")
			reported = true
			if role == "client" and frames > 250:
				quit()
			return game.NEUTRAL
		if actor.grip.on_bar:
			if actor.velocity.z < -3.6 and actor.velocity.y > 0.15 and actor.grip.axis.y < -0.79:
				launched = true
				return [Vector3.FORWARD, 0, 7, 0.5]
			return [Vector3.FORWARD if actor.velocity.z < 0 else Vector3.BACK, 0, 6, 0.5]
		if launched:
			if actor.is_on_floor():
				return game.NEUTRAL
			return [Vector3.FORWARD if distance < 11 else Vector3.BACK, 0, 0, 0]
		return [Vector3.FORWARD, 0, 7 if distance > 2.5 and actor.is_on_floor() else 6, 0.55]
	if route:
		var p = game.players[game.local]
		if game.checkpoint >= 3 and game.players.all(reached_third_flag):
			if not reported:
				print(role, " checkpoint 03")
			reported = true
			if role == "client":
				quit()
			return game.NEUTRAL
		if p.position.z < -35.0:
			return game.NEUTRAL
		return pilot.opening(p)
	if role == "host":
		return game.NEUTRAL
	if frames >= 305 and peak > 0.1 and game.players[1].position.y > 3.9:
		print("CLIENT climb and link OK")
		quit()
	return pilot.climb(game.players[1])


func _physics_process(_dt):
	if not game:
		return false
	if role == "host" and frames > 0 and not game.link:
		var success = reported if (route or swing_test or campus or district) else peak > 0.1 and frames >= 240
		print("HOST disconnect ", success)
		quit(0 if success else 1)
	elif game.tick > 1140:
		printerr("Network test timed out")
		quit(1)
	return false


func reached_third_flag(q):
	return q.position.z < -34.0 and q.position.y > 5.9 and q.state in ["idle", "run"]


func cleared_bar(q):
	return game.course.spawns[6].z - q.position.z > 10 and q.state in ["idle", "run"]
