class_name DriveCommands
extends RefCounted

const HELP: = ["cars    car <1–11 | имя>    respawn    repair    reset    paint <цвет | #rrggbb>", 
	"tp <место | заезд>    places    events    gps <место | clear>    time <0–24>", 
	"weather clear|cloudy|rain|fog|storm    traffic <0–1>    speed    fps    telemetry", 
	"assist tcs|esc|abs|steer|line|auto on|off    camera <1–4>    save    clear    help"]
const ACTIONS: = ["car", "cars", "respawn", "reset", "repair", "paint", "tp", "places", "events", "gps", "time", "weather", "traffic", "speed", "fps", "telemetry", "assist", "camera", "save", "clear", "help"]
const NAMED: Dictionary = {"orange": "ff571c", "red": "f42e38", "green": "56dc6a", "lime": "e1ff50", "black": "131a20", "white": "f5f5eb", "blue": "1471fe", "pink": "fe82b9", "silver": "acbdcd", "gold": "d7a854", "yellow": "ffe13d", "purple": "8e54f6", "cyan": "21cfd2", "copper": "b16442"}
const ALIASES: Dictionary = {"forest": "valley", "mountains": "mountain", "alpine": "mountain", "sea": "coast", "desert": "canyon", "port": "harbor", "hills": "pass", "ring": "loop", "hub": "festival", "highlands": "mountain", "freeway": "highway", "mainstreet": "mainst", "mill": "oldtown", "rocky": "cliff"}
const RU: = "йцукенгшщзхъфывапролджэячсмитьбю"
const EN: = "qwertyuiop[]asdfghjkl;'zxcvbnm,."
var host: Linefall
var log: Array[String] = []
var history: Array[String] = []
var index: = 0
var input: LineEdit
var owner: Sheet
var scroll: = 0

func install(ui: Sheet) -> void :
	owner = ui
	host = ui.host
	input = LineEdit.new()
	input.set_anchors_preset(Control.PRESET_TOP_LEFT)
	input.placeholder_text = "help    ·    список команд"
	input.max_length = 128
	input.context_menu_enabled = true
	input.add_theme_font_override("font", Sheet.BOLD)
	input.add_theme_font_size_override("font_size", 22)
	input.add_theme_color_override("font_color", Sheet.LIME)
	input.add_theme_color_override("caret_color", Sheet.FG)
	for a: String in ["normal", "focus", "read_only"]: input.add_theme_stylebox_override(a, StyleBoxEmpty.new())
	ui.add_child(input)
	input.visible = false
	input.text_submitted.connect(submit)
	for row: String in HELP: log.append(row)
	log.append("Вводите команды латиницей. Поддерживается и русская раскладка клавиш.")

func show() -> void :
	index = history.size()
	scroll = 0
	input.text = ""
	input.visible = true
	focus.call_deferred()

func focus() -> void :
	if not input.visible: return
	input.grab_focus()
	input.text = ""

func hide() -> void :
	input.release_focus()
	input.visible = false

func submit(command: String) -> void :
	var raw: = command.strip_edges()
	if raw.is_empty(): return
	input.text = ""
	if history.is_empty() or history[-1] != raw: history.append(raw)
	if history.size() > 50: history.pop_front()
	index = history.size()
	scroll = 0
	log.append("›  " + raw)
	var result: = execute(raw)
	if not result.is_empty():
		for line: String in result.split("\n"): log.append(line)
	while log.size() > 160: log.pop_front()
	input.grab_focus()

func key_input(e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: scroll = mini(maxi(0, log.size() - 11), scroll + 2)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: scroll = maxi(0, scroll - 2)
	if not e is InputEventKey or not e.pressed: return false
	match e.physical_keycode:
		KEY_UP, KEY_DOWN:
			index = clampi(index + (-1 if e.physical_keycode == KEY_UP else 1), 0, history.size())
			input.text = history[index] if index < history.size() else ""
			input.caret_column = input.text.length()
			return true
		KEY_TAB:
			var beginning: = translate_keys(input.text.to_lower())
			for word: String in ACTIONS:
				if word.begins_with(beginning):
					input.text = word + " "
					input.caret_column = input.text.length()
					break
			return true
	return false

func translate_keys(raw: String) -> String:
	var res: = ""
	for c: String in raw:
		var id: = RU.find(c)
		res += EN[id] if id >= 0 else c
	return res

func grouped(items: Array, count: = 6) -> String:
	var rows: = PackedStringArray()
	for i in range(0, items.size(), count):
		rows.append("    ".join(items.slice(i, i + count)))
	return "\n".join(rows)

func execute(raw: String) -> String:
	var s: = raw.to_lower().strip_edges().trim_prefix("/")
	var v: = translate_keys(s).split(" ", false)
	if v.is_empty(): return ""
	var cmd: = v[0]
	var a: String = v[1] if v.size() > 1 else ""
	var b: String = v[2] if v.size() > 2 else ""
	var p: = host.profile
	var car: = host.driver
	var key: String = a if RoadAtlas.destinations.has(a) or host.events.by_id.has(a) else ALIASES.get(a, a)
	var words: Array = []
	match cmd:
		"help", "?": return "\n".join(HELP)
		"clear":
			log.clear()
			return ""
		"cars":
			for i in Catalog.FLEET.size():
				var c: = Catalog.cars[i]
				words.append("%02d   %s   %s   %s" % [i + 1, c.model, c.rank, c.drive])
			return grouped(words, 2)
		"car":
			var j: = int(a) - 1 if a.is_valid_int() else -1
			for i in Catalog.FLEET.size():
				if Catalog.FLEET[i].to_lower() == a: j = i
			if j < 0 or j >= Catalog.FLEET.size(): return "Укажите номер 1–%d или имя из списка cars." % Catalog.FLEET.size()
			host.select_car(j)
			return "Гараж    /    " + host.driver.spec.model + "    " + host.driver.spec.rank
		"repair":
			host.repair()
			return "Машина восстановлена."
		"reset", "respawn":
			host.reset_car()
			return "Машина возвращена на дорогу."
		"places":
			return grouped(RoadAtlas.destinations.keys())
		"events":
			return grouped(host.events.by_id.keys(), 7)
		"tp", "gps":
			if cmd == "gps" and a == "clear":
				host.nav.clear()
				return "Маршрут сброшен."
			if not RoadAtlas.destinations.has(key) and not host.events.by_id.has(key): return "Места и заезды   /   places, events"
			if cmd == "tp": host.jump_to(key)
			else:
				var where: = host.atlas.poi_pose(key) if RoadAtlas.destinations.has(key) else host.events.approach(key, 17.0)
				var label: String = RoadAtlas.destinations[key][0] if RoadAtlas.destinations.has(key) else host.events.by_id[key].title
				host.nav.plot(car.position, where.origin, label)
			return ("Телепорт" if cmd == "tp" else "GPS") + "    /    " + key
		"time":
			if not a.is_valid_float() or not is_finite(float(a)) or float(a) < 0 or float(a) > 24: return "time <0–24>, например time 18.5"
			host.weather.set_hour(float(a))
			return "Время    /    " + host.weather.clock_text()
		"weather":
			var i: = Catalog.WEATHER.find(a)
			if i == -1: return "weather clear | cloudy | rain | fog | storm"
			host.weather.change_weather(i, true)
			host.weather.till_front = 225.0
			return "Погода    /    " + host.weather.preset.title
		"traffic":
			if not a.is_valid_float() or not is_finite(float(a)) or float(a) < 0 or float(a) > 1: return "traffic <0–1>"
			host.traffic.set_density(float(a))
			return "Трафик    /    %d%%" % roundi(host.traffic.density * 100)
		"speed", "fps", "telemetry":
			var id: String = "show_fps" if cmd == "fps" else cmd
			p.prefs[id] = a == "on" if a in ["on", "off"] else not p.prefs[id]
			return cmd + "    /    " + ("on" if p.prefs[id] else "off")
		"assist":
			if not p.assists.has(a) or b not in ["on", "off"]: return "assist tcs | esc | abs | steer | auto | line   on | off"
			p.assists[a] = b == "on"
			return Sheet.ASSIST_NAMES[a] + "    /    " + b
		"paint":
			var color: String = NAMED.get(a, a.trim_prefix("#"))
			if not Color.html_is_valid(color) or color.length() not in [3, 6]: return "paint <red | orange | green | ... | #rrggbb>"
			host.configs[car.index].paint = Color(color).to_html(false)
			car.refresh(host.configs[car.index])
			host.autosave = 1.0
			return "Краска    /    #" + host.configs[car.index].paint
		"camera":
			if not a.is_valid_int() or int(a) < 1 or int(a) > 4: return "camera <1–4>"
			host.camera.mode = int(a) - 1
			host.camera.recenter()
			return "Камера    /    " + FollowCam.LABELS[host.camera.mode]
		"save": return "Профиль сохранён." if host.save_game() else "Сохранение недоступно."
		_: return "Команда не найдена. Введите help."

func draw() -> void :
	var h: = owner
	h.backdrop(Color("040e1d52"))
	h.rounded(111, 72, 1378, 565, Color("071420f4"), 14)
	h.fill(140, 148, 1315, 1, Sheet.HAZE)
	h.txt(147, 112, "LINEFALL   /   КОНСОЛЬ", 28, Sheet.LIME, Sheet.SLANT)
	h.txt(870, 112, "TAB  Дополнить       Стрелки  История       ~  Закрыть", 17, Sheet.ASH, Sheet.BOLD, 585, Sheet.RIGHT)
	var end: = maxi(0, log.size() - scroll)
	var first: = maxi(0, end - 11)
	for i in range(first, end):
		var is_command: = log[i].begins_with("›")
		h.txt(154, 179 + 32 * (i - first), log[i], 20, Sheet.AQUA if is_command else Sheet.FG, Sheet.BOLD, 1285)
	h.cut(139, 550, 1320, 61, Sheet.PANEL)
	h.txt(157, 579, "›", 34, Sheet.LIME, Sheet.BLACK)
	input.position = h.margin + Vector2(193, 559) * h.unit
	input.scale = Vector2.ONE * h.unit
	input.size = Vector2(1240, 43)
