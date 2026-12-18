extends Node
var clips = {}
var enabled = true


func _ready():
	for item in [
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
			bytes.encode_s16(i * 2, int(7000 * sin(ph) * (1 - t) * (1 - t) * minf(1, t * 20)))
		wav.data = bytes
		var audio = AudioStreamPlayer.new()
		add_child(audio)
		audio.stream = wav
		clips[item[0]] = audio


func play(key):
	if enabled:
		clips[key].play()
