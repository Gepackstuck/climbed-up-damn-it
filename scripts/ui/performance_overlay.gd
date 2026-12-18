extends Control

const SAMPLES = 96
const FRAME_COLOR = Color("ff9360")
const PHYSICS_COLOR = Color("70e3ce")
const SIM_COLOR = Color("ffd35c")
const TEXT = Color("fff5df")
const DIM = Color("9fc0cc")
var samples = []
var physics_ms := 0.0
var simulate_ms := 0.0
var last_time := 0
var smooth_fps := 60.0
var info_text := ""


func _ready():
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -326.0
	offset_right = -16.0
	offset_top = 16.0
	offset_bottom = 252.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	last_time = Time.get_ticks_usec()


func _process(_dt):
	if not visible:
		last_time = Time.get_ticks_usec()
		return
	var now = Time.get_ticks_usec()
	var frame = clampf((now - last_time) / 1000.0, 0.05, 250.0)
	last_time = now
	smooth_fps = lerpf(smooth_fps, 1000.0 / maxf(frame, 0.05), 0.08)
	samples.append(Vector3(frame, physics_ms, simulate_ms))
	if samples.size() > SAMPLES:
		samples.pop_front()
	var draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	info_text = "%d вызовов / %d прим.   узлов %d   память %.0f МБ" % [draws, prims, nodes, mem]
	queue_redraw()


func graph_line(index):
	var points = PackedVector2Array()
	var rect = Rect2(10.0, 78.0, size.x - 20.0, 126.0)
	var top = 0.0
	for s in samples:
		top = maxf(top, s[index])
	var scale_max = maxf(33.3, top * 1.15)
	for i in samples.size():
		var x = rect.position.x + rect.size.x * float(i) / maxf(1.0, SAMPLES - 1)
		var y = rect.end.y - clampf(samples[i][index] / scale_max, 0.0, 1.0) * rect.size.y
		points.append(Vector2(x, y))
	return [points, scale_max]


func _draw():
	var w = size.x
	var h = size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.11, 0.16, 0.84))
	draw_rect(Rect2(0, 0, w, h), Color(0.36, 0.72, 0.82, 0.45), false, 1.0)
	var font = ThemeDB.fallback_font
	var fps_color = FRAME_COLOR if smooth_fps < 50.0 else (SIM_COLOR if smooth_fps < 90.0 else PHYSICS_COLOR)
	var frame_now = samples.back().x if not samples.is_empty() else 0.0
	draw_string(font, Vector2(10, 19), "FPS  %d" % int(round(smooth_fps)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, fps_color)
	draw_string(font, Vector2(112, 19), "кадр  %.1f мс" % frame_now, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT)
	draw_string(font, Vector2(10, 37), "физика  %.1f мс" % physics_ms, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PHYSICS_COLOR)
	draw_string(font, Vector2(150, 37), "сим.  %.1f мс" % simulate_ms, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SIM_COLOR)
	draw_string(font, Vector2(10, 55), info_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	var rect = Rect2(10.0, 78.0, w - 20.0, 126.0)
	draw_rect(rect, Color(0.02, 0.07, 0.1, 0.65))
	var frame_line = graph_line(0)
	var phys_line = graph_line(1)
	var sim_line = graph_line(2)
	var scale_max = maxf(frame_line[1], maxf(phys_line[1], sim_line[1]))
	var target_y = rect.end.y - clampf(16.7 / scale_max, 0.0, 1.0) * rect.size.y
	draw_line(Vector2(rect.position.x, target_y), Vector2(rect.end.x, target_y), Color(0.55, 0.7, 0.78, 0.35), 1.0)
	if frame_line[0].size() > 1:
		draw_polyline(frame_line[0], FRAME_COLOR, 1.6, true)
	if phys_line[0].size() > 1:
		draw_polyline(phys_line[0], PHYSICS_COLOR, 1.2, true)
	if sim_line[0].size() > 1:
		draw_polyline(sim_line[0], SIM_COLOR, 1.2, true)
	draw_string(font, Vector2(rect.position.x + 4, rect.position.y + 13), "%d мс" % int(ceil(scale_max)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
	draw_string(font, Vector2(rect.position.x + 4, target_y - 3), "16.7", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
	var ly = 222.0
	draw_rect(Rect2(10, ly - 8, 8, 8), FRAME_COLOR)
	draw_string(font, Vector2(22, ly), "кадр", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	draw_rect(Rect2(70, ly - 8, 8, 8), PHYSICS_COLOR)
	draw_string(font, Vector2(82, ly), "физика", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	draw_rect(Rect2(140, ly - 8, 8, 8), SIM_COLOR)
	draw_string(font, Vector2(152, ly), "симуляция", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	draw_string(font, Vector2(240, ly), "F3", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
