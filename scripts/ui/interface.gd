extends CanvasLayer

const C = preload("res://scripts/player/controls.gd")
const WHITE = "fff5df"
const NAVY = "10293b"
const ORANGE = "ff793c"
const MINT = "70e3ce"
const CAPTIONS = [
	"Вперёд",
	"Назад",
	"Влево",
	"Вправо",
	"Камера влево",
	"Камера вправо",
	"Камера вверх",
	"Камера вниз",
	"Прыжок",
	"Левая рука",
	"Правая рука",
	"Подтянуться",
	"Толчок",
	"Группировка",
	"Предмет / помощь",
	"Бросок",
	"К флагу",
	"Шаг",
	"Отпустить",
	"Меню"
]
signal selected(mode, addr)
signal changed
var menu = PanelContainer.new()
var hud = Control.new()
var buttons = VBoxContainer.new()
var status
var address
var primary
var resume
var host
var join
var settings
var listen = ""
var listening_pad = false
var config = ConfigFile.new()
var info
var hint
var grip
var hands
var toast
var timer := 0.0
var pad = false
var bindings = [{}, {}]


func style(bg, radius = 10, padding = 0):
	var s = StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.set_corner_radius_all(radius)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding
	s.content_margin_bottom = padding
	return s


func label(parent, value, size, color = WHITE):
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(color))
	parent.add_child(l)
	return l


func button(parent, value, fn, bright = false):
	var b = Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(0, 47)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", style(ORANGE if bright else "244359", 8, 5))
	for state in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, style("ff9856" if bright else "36617a", 8, 5))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color(NAVY if bright else WHITE))
	b.pressed.connect(fn)
	parent.add_child(b)
	return b


func card(parent, pos, width):
	var panel = PanelContainer.new()
	parent.add_child(panel)
	panel.position = pos
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", style("10293bf2", 15, 24))
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	panel.add_child(stack)
	return stack


func _ready():
	config.load("user://options.cfg")
	C.setup(config)
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stats = card(hud, Vector2(24, 22), 258)
	info = label(stats, "", 17)
	grip = ProgressBar.new()
	grip.custom_minimum_size.y = 8
	grip.show_percentage = false
	grip.add_theme_stylebox_override("background", style("386078", 4))
	grip.add_theme_stylebox_override("fill", style(MINT, 4))
	stats.add_child(grip)
	hands = label(stats, "", 15, MINT)
	hint = label(hud, "", 18)
	hint.add_theme_stylebox_override("normal", style("10293be8", 12, 13))
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -82
	hint.offset_bottom = -32
	toast = label(hud, "", 23)
	toast.add_theme_stylebox_override("normal", style("10293be8", 12, 14))
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = 32
	toast.offset_bottom = 80
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.offset_left = 58
	menu.offset_right = 475
	menu.custom_minimum_size.x = 417
	menu.add_theme_stylebox_override("panel", style("0d2639f5", 20, 30))
	menu.add_child(buttons)
	buttons.add_theme_constant_override("separation", 10)
	label(buttons, "▲   ПУТЬ К ОБЛАКАМ     /     01", 15, MINT)
	var title = label(buttons, "UP WE GO!", 58)
	var font = FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.1
	title.add_theme_font_override("font", font)
	status = label(buttons, "", 16, "c9e2ec")
	status.custom_minimum_size = Vector2(348, 48)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resume = button(buttons, "Продолжить", func(): selected.emit("resume", ""), true)
	primary = button(buttons, "Играть одному", func(): selected.emit("solo", ""), true)
	host = button(buttons, "Создать игру для двоих", func(): selected.emit("host", ""))
	var row = HBoxContainer.new()
	buttons.add_child(row)
	address = LineEdit.new()
	address.placeholder_text = "IP хоста"
	address.text = config.get_value("net", "ip", "")
	address.custom_minimum_size.x = 192
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.add_theme_stylebox_override("normal", style("081f31", 8, 9))
	row.add_child(address)
	join = button(row, " Подключиться ", connect_ip)
	address.text_submitted.connect(func(_value): connect_ip())
	button(buttons, "Управление и графика", open_settings)
	button(buttons, "Выйти из игры", func(): get_tree().quit())
	build_settings()
	show_menu(false)


func connect_ip():
	var ip = address.text.strip_edges()
	if not ip.is_valid_ip_address():
		status.text = "Введите IP хоста без номера порта"
		return
	config.set_value("net", "ip", ip)
	save()
	selected.emit("client", ip)


func save():
	config.save("user://options.cfg")


func show_menu(active, message = ""):
	menu.visible = true
	hud.visible = false
	settings.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume.visible = active
	primary.text = "Начать заново одному" if active else "Играть одному"
	status.text = message if message else "Заберитесь на вершину в одиночку или в связке с другом."
	(resume if active else primary).grab_focus()


func play():
	menu.visible = false
	hud.visible = true
	settings.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_viewport().gui_release_focus()


func build_settings():
	settings = PanelContainer.new()
	add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	settings.grow_horizontal = Control.GROW_DIRECTION_BOTH
	settings.grow_vertical = Control.GROW_DIRECTION_BOTH
	settings.custom_minimum_size = Vector2(760, 640)
	settings.add_theme_stylebox_override("panel", style(NAVY, 16, 24))
	var col = VBoxContainer.new()
	settings.add_child(col)
	label(col, "УПРАВЛЕНИЕ     /     Мышь и клавиатура  ·  Геймпад", 22, MINT)
	var scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 3
	scroll.add_child(grid)
	for key in C.ACTIONS:
		var l = label(grid, CAPTIONS[C.ACTIONS.keys().find(key)], 17)
		l.custom_minimum_size.x = 190
		for i in 2:
			var b = button(grid, "", func(): pass)
			b.custom_minimum_size = Vector2(230, 40)
			b.clip_text = true
			b.pressed.connect(bind_key.bind(key, i, b))
			b.set_meta("key", key)
			b.set_meta("index", i)
			b.add_to_group("bindings")
	var opts = HBoxContainer.new()
	col.add_child(opts)
	for pair in [["shadows", "Тени"], ["msaa", "Сглаживание"], ["sound", "Звук"]]:
		var check = CheckBox.new()
		check.text = pair[1]
		check.button_pressed = config.get_value("options", pair[0], true)
		check.toggled.connect(toggle.bind(pair[0]))
		opts.add_child(check)
	button(opts, " По умолчанию ", defaults)
	button(col, "Назад", close_settings, true)
	refresh()


func toggle(on, key):
	config.set_value("options", key, on)
	save()
	changed.emit()


func defaults():
	for s in ["keys", "pad"]:
		if config.has_section(s):
			config.erase_section(s)
	C.setup(config)
	save()
	refresh()


func refresh():
	for b in get_tree().get_nodes_in_group("bindings"):
		var e = InputMap.action_get_events(b.get_meta("key"))[b.get_meta("index")]
		b.text = e.as_text().replace(" - Physical", "")
		if e is InputEventMouseButton:
			b.text = {1: "ЛКМ", 2: "ПКМ", 3: "СКМ"}.get(e.button_index, "Мышь %d" % e.button_index)
		elif e is InputEventJoypadMotion and e.axis >= 0 and e.axis < 6:
			b.text = (
				["LS ←", "LS ↑", "RS ←", "RS ↑", "LT", "RT"][e.axis]
				if e.axis_value < 0
				else ["LS →", "LS ↓", "RS →", "RS ↓", "LT", "RT"][e.axis]
			)
		elif e is InputEventJoypadButton:
			b.text = (
				{
					0: "A",
					1: "B",
					2: "X",
					3: "Y",
					4: "Back",
					6: "Start",
					7: "LS",
					8: "RS",
					9: "LB",
					10: "RB",
					11: "D-pad ↑"
				}
				. get(e.button_index, "Кнопка %d" % e.button_index)
			)
		bindings[b.get_meta("index")][b.get_meta("key")] = b.text


func open_settings():
	menu.visible = false
	settings.visible = true
	get_tree().get_first_node_in_group("bindings").grab_focus()


func close_settings():
	listen = ""
	settings.visible = false
	menu.visible = true
	(resume if resume.visible else primary).grab_focus()


func bind_key(key, index, b):
	listen = key
	listening_pad = index == 1
	b.text = "Нажмите кнопку…"


func _input(e):
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and abs(e.axis_value) > 0.42):
		pad = true
	if e is InputEventKey or e is InputEventMouseButton:
		pad = false
	if listen == "":
		if settings.visible and e.is_action_pressed("menu"):
			close_settings()
			get_viewport().set_input_as_handled()
		return
	if listening_pad and (e is InputEventMouseButton or e is InputEventKey) and e.pressed:
		listen = ""
		refresh()
		return
	if listening_pad:
		if e is InputEventJoypadMotion:
			if abs(e.axis_value) < 0.72:
				return
			e = e.duplicate()
			e.axis_value = sign(e.axis_value)
		elif not (e is InputEventJoypadButton and e.pressed):
			return
		e.device = -1
	elif e is InputEventMouseButton:
		if not e.pressed or e.button_index in [4, 5, 6, 7]:
			return
		var button_index = e.button_index
		e = InputEventMouseButton.new()
		e.button_index = button_index
	else:
		if not (e is InputEventKey and e.pressed and not e.echo):
			return
		var physical = e.physical_keycode
		e = InputEventKey.new()
		e.physical_keycode = physical
	var section = "pad" if listening_pad else "keys"
	var slot = int(listening_pad)
	for action in C.ACTIONS:
		var old = InputMap.action_get_events(action)[slot]
		if action != listen and old.is_match(e, true):
			config.set_value(section, action, InputMap.action_get_events(listen)[slot])
			break
	config.set_value(section, listen, e)
	listen = ""
	C.setup(config)
	save()
	refresh()
	get_viewport().set_input_as_handled()


func notify(value, duration = 2.3):
	timer = duration
	toast.text = value
	toast.reset_size()


func update(p, checkpoint, mode, linked, won, dt):
	timer -= dt
	toast.visible = timer > 0
	info.text = (
		"%02d / 02    •    %d м    •    %s"
		% [
			checkpoint,
			maxi(0, roundi(p.position.y)),
			"СВЯЗКА" if linked else ("ХОСТ" if mode == "host" else "СОЛО")
		]
	)
	grip.value = p.grip.stamina * 100
	hands.text = (
		"Л  %s       ХВАТ       %s  П"
		% ["●" if p.grip.points[0] != null else "○", "●" if p.grip.points[1] != null else "○"]
	)
	var keys = bindings[int(pad)]
	var direction = "LS" if pad else keys.up + keys.left + keys.down + keys.right
	var msg = (
		"%s   Бег     /     %s   Прыжок     /     %s   Сальто     /     %s   Ящик"
		% [direction, keys.jump, keys.tuck, keys.use]
	)
	if (p.position.z < 0 and p.position.z > -5) or p.position.z < -29 or p.grip.count():
		msg = (
			"Смотрите вверх + %s и %s   /   Взгляд вниз или %s — подтянуться   /   %s — толчок"
			% [keys.lh, keys.rh, keys.pull, keys.push]
		)
	elif p.position.z < -5:
		msg = (
			"Прыгайте с разбега   •   Узкие балки ведут в обход разрывов"
			if checkpoint < 2
			else "Прыгайте на оранжевую платформу и с неё к последней стене"
		)
	if linked and not p.grip.count():
		msg += "     /     %s + %s   Спасти" % [keys.use, keys.pull]
	if p.held or p.carrying:
		msg = "%s   Положить     /     %s   Бросить" % [keys.use, keys.throw]
	if p.tumble > 0:
		msg = "Потеря равновесия…"
	if won:
		msg = "Вершина взята!     /     %s   Меню" % keys.menu
	if hint.text != msg:
		hint.text = msg
		hint.reset_size()
