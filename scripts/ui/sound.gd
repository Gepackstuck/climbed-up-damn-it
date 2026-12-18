extends Node
var breath = 0.0
var clips = {}
var wind = AudioStreamPlayer.new()
var enabled = true


func _ready():
	var rng = RandomNumberGenerator.new()
	rng.seed = 192
	var breeze = AudioStreamWAV.new()
	breeze.format = AudioStreamWAV.FORMAT_16_BITS
	breeze.mix_rate = 22050
	breeze.loop_mode = AudioStreamWAV.LOOP_FORWARD
	breeze.loop_end = 6 * breeze.mix_rate
	var air = PackedByteArray()
	air.resize(breeze.loop_end * 2)
	var low = 0.0
	for i in breeze.loop_end:
		low = lerpf(low, rng.randf_range(-1, 1), 0.085)
		var phase = TAU * i / breeze.loop_end
		air.encode_s16(i * 2, int(low * (1250 + 500 * sin(phase) + 290 * sin(phase * 3))))
	breeze.data = air
	add_child(wind)
	wind.stream = breeze
	if DisplayServer.get_name() != "headless":
		wind.play()
	for item in [
		["breath", 58, 31, 0.62],
		["cloth", 72, 39, 0.16],
		["step", 133, 52, 0.105],
		["scuff", 96, 42, 0.28],
		["crack", 380, 65, 0.38],
		["jump", 360, 740, 0.12],
		["launch", 165, 820, 0.23],
		["grip", 210, 100, 0.07],
		["land", 118, 38, 0.17],
		["flag", 660, 1320, 0.32],
		["win", 440, 1760, 0.72]
	]:
		var wav = AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var bytes = PackedByteArray()
		var n = int(item[3] * wav.mix_rate)
		bytes.resize(n * 2)
		var ph = 0.0
		for i in n:
			var t = float(i) / n
			ph += TAU * lerpf(item[1], item[2], t) / wav.mix_rate
			var sample = sin(ph)
			if item[0] in ["step", "scuff", "crack", "land", "breath", "cloth"]:
				var grit = rng.randf_range(-1, 1)
				sample = 0.32 * sample + grit * (0.18 if item[0] == "step" else 0.6)
				if item[0] in ["breath","cloth"]:
					sample = grit * sin(PI * t) * 0.12
				if item[0] == "crack":
					sample *= 0.4 + absf(cos(t * 19)) ** 14
			bytes.encode_s16(i * 2, int(7000 * sample * (1 - t) * (1 - t) * minf(1, t * 20)))
		wav.data = bytes
		var audio = AudioStreamPlayer.new()
		add_child(audio)
		audio.stream = wav
		clips[item[0]] = audio


func play(key):
	if not enabled:
		return
	var clip = clips[key]
	clip.pitch_scale = 1.0
	if key in ["step", "scuff", "grip", "land"]:
		clip.pitch_scale = randf_range(0.9, 1.12)
	clip.play()


func _exit_tree():
	wind.stop()


func step(surface, speed):
	if not enabled:
		return
	var tones = {"wood":0.76,"metal":1.55,"wet":1.22,"snow":0.58,"gravel":0.86,"ice":1.42}
	clips.step.volume_db = lerpf(-9, 0, clampf(speed / 6, 0, 1))
	clips.step.pitch_scale = tones.get(surface, 1.0) * randf_range(0.95, 1.05)
	clips.step.play()
	if speed > 4:
		play("cloth")


func effort(dt, p):
	breath -= dt
	if breath <= 0 and (p.grip.stamina < 0.7 or p.velocity.length() > 5 and p.is_on_floor()):
		breath = 0.85 + p.grip.stamina * 0.65
		play("breath")
