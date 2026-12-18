extends Node3D
const G = preload("res://scripts/geo.gd")
var width := 4.4


func _ready():
	add_to_group("bar")
	var edge = width * 0.5
	G.rod(self, Vector3.LEFT * edge, Vector3.RIGHT * edge, 0.072, "ffd35c")
	for side in [-1, 1]:
		var a = Vector3.RIGHT * side * edge
		G.rod(self, a, a + Vector3.UP * 3.2, 0.052, "263e52")
		G.rod(self, a, a * 0.84, 0.097, "e65426")
		for i in 3:
			G.rod(self, a * (0.78 - i * 0.055), a * (0.755 - i * 0.055), 0.076, "25364a")
		G.ball(self, a, Vector3.ONE * 0.26, "364f5d")
	G.rod(self, Vector3(-edge, 3.2, 0), Vector3(edge, 3.2, 0), 0.12, "263e52")
