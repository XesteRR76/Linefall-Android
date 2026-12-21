extends "res://scripts/ui/instruments.gd"

const Console = preload("res://scripts/ui/commands.gd")
const Garage = preload("res://scripts/ui/workshop.gd")
const PAUSE_ITEMS: = ["Продолжить", "Гараж", "Карта и заезды", "Фоторежим", "Параметры", "Настроить HUD", "Тестовое меню", "Управление", "Сохранить", "Выйти из игры"]
const PAUSE_MODES: = ["drive", "garage", "map", "photo", "settings", "hud_edit", "debug", "help", "save", "exit"]
const SHORTCUTS: Dictionary = {"open_garage": "garage", "open_debug": "debug", "open_map": "map", "open_photo": "photo", "menu_help": "help"}
var console: = Console.new()
var workshop: = Garage.new()
var panel
var mapview
var photo
var previous: = "drive"
var menu_origin: = "drive"
var preview_mode: = false
var slider_id: = -1

func setup(game: Linefall) -> void :
	mount(game)
	host.relocated.connect( func(): mini_timer = 0.0)
	console.install(self)
	workshop.install(self)
	if ResourceLoader.exists("res://scripts/ui/control_panel.gd"):
		panel = load("res://scripts/ui/control_panel.gd").new()
		panel.install(self)
	if ResourceLoader.exists("res://scripts/ui/mapview.gd"):
		mapview = load("res://scripts/ui/mapview.gd").new()
		mapview.install(self)
	if ResourceLoader.exists("res://scripts/ui/photo.gd"):
		photo = load("res://scripts/ui/photo.gd").new()
		photo.install(self)

func _draw() -> void :
	if not is_instance_valid(host) or not host.loaded or not is_instance_valid(host.driver): return
	begin_layer()
	match mode:
		"drive": draw_hud()
		"console": console.draw()
		"garage": workshop.draw()
		"pause", "exit": pause_screen()
		"settings", "debug", "help": panel.draw()
		"map": mapview.draw()
		"photo": photo.draw()
	if feedback_t > 0 and not (mode == "photo" and photo.capturing):
		var wide: = clampf(BOLD.get_string_size(feedback, LEFT, -1, 18).x + 48.0, 365.0, 1080.0)
		slant(800.0 - wide * 0.5, 772, wide, 43, LIME)
		txt(815.0 - wide * 0.5, 793, feedback, 18, INK, BLACK, wide - 30, CENTER)

func _process(dt: float) -> void :
	if host and host.loaded:
		ui_step(dt)
		if mode == "map": mapview.step(dt)
		if mode == "photo":
			if preview_mode and photo.settled():
				get_tree().paused = true
				preview_mode = false
				photo.frame_view()
			photo.banner_time = maxf(0.0, photo.banner_time - dt)

func compose(key: String) -> void :
	if mode != "map" or not photo: return
	preview_mode = true
	change("photo")
	photo.prepare(key)


	get_tree().paused = false

func change(want: String) -> void :
	if want == mode: return
	if want in ["settings", "debug", "help"] and not panel: return
	if want == "map" and not mapview: return
	if want == "photo" and not photo: return
	if host.tape.running: host.stop_rewind()
	host.end_slow_motion()
	if mode == "garage": workshop.hide()
	if mode == "photo":
		preview_mode = false
		photo.hide()
	if mode == "console": console.hide()
	if mode == "drive": menu_origin = "drive"
	if mode == "pause": menu_origin = "pause"
	previous = mode
	if host.loaded: host.sound.ui("back" if want == "drive" else "select")
	mode = want
	cursor = 0
	page = 0
	subindex = 0
	menu_lock = 0.11
	mouse = logical(get_local_mouse_position())
	cam.rotating = false
	feedback_t = 0
	slider_id = -1
	hit_zones.clear()
	get_tree().paused = mode != "drive"
	if mode == "garage": workshop.show()
	elif mode == "console": console.show()
	elif mode == "map": mapview.show()
	elif mode in ["debug", "settings", "help"]: panel.show()
	elif mode == "photo": photo.show()
	elif mode == "pause" and previous in PAUSE_MODES: cursor = PAUSE_MODES.find(previous)
	elif mode == "drive":
		menu_origin = "drive"
		if previous in ["debug", "settings", "garage", "console", "photo", "map"]: host.save_game()
	queue_redraw()

func back() -> void :
	if mode == "pause": change("drive")
	elif mode == "exit": change("pause")
	elif mode == "console": change("drive")
	else: change(menu_origin)

func _input(e: InputEvent) -> void :
	if mode == "drive" or not host or not host.loaded: return
	if consume(e): get_viewport().set_input_as_handled()

func consume(e: InputEvent) -> bool:
	if e is InputEventJoypadButton: has_pad = true
	elif e is InputEventKey: has_pad = false
	if e.is_action_pressed("open_console"):
		change("drive" if mode == "console" else "console")
		return true
	if mode == "console":
		if e.is_action_pressed("back"):
			change("drive")
			return true
		return console.key_input(e)
	if mode != "drive" and e.is_action_pressed("back"):
		back()
		return true
	if mode == "drive" or e is InputEventKey or e.is_action_pressed("open_garage"):
		for name: String in SHORTCUTS:
			if e.is_action_pressed(name):
				change("drive" if mode == SHORTCUTS[name] else SHORTCUTS[name])
				return true
	if mode == "photo": return preview_mode or photo.consume(e)
	if mode == "pause":
		if e.is_action_pressed("go_here") and retry_available():
			click("retry_run")
			return true
		if (e.is_action_pressed("factory") or e.is_action_pressed("cancel_event")) and (events.active or events.jump):
			click("abandon")
			return true
	if e.is_action_pressed("toggle_hud") and mode == "drive":
		show_ui = not show_ui
		return true
	if e.is_action_pressed("save_shortcut"):
		hint("Профиль сохранён" if host.save_game() else "Сохранение недоступно")
		return true
	if e is InputEventMouseMotion:
		mouse = logical(e.position)
		if mode == "garage":
			if workshop.hall.orbit_drag: workshop.hall.drag(e.relative)
			if slider_id >= 0: workshop.slider(slider_id, mouse.x)
		if mode == "map": mapview.move(mouse)
		return mode != "drive"
	if e is InputEventMouseButton:
		mouse = logical(e.position)
		if e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed:
				workshop.hall.orbit_drag = false
				slider_id = -1
			else:
				for n in range(hit_zones.size() - 1, -1, -1):
					var entry: = hit_zones[n]
					if entry.bounds.has_point(mouse):
						click(entry.action, entry.value, entry.extra, e.double_click)
						return true
				if mode == "garage" and mouse.x > 588: workshop.hall.orbit_drag = true
				if mode == "map": mapview.place(mouse)
		if mode == "map" and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: mapview.clear()
		if mode == "garage" and e.button_index == MOUSE_BUTTON_RIGHT: workshop.hall.orbit_drag = e.pressed
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var dir: = -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			if mode == "garage" and mouse.x > 585: workshop.hall.zoom(dir)
			else: select(cursor + dir)
		return mode != "drive"
	if mode == "drive":
		if e.is_action_pressed("pause_game"):
			change("pause")
			return true
		return false
	if e.is_action_pressed("full_screen"):
		host.set_fullscreen( not user.prefs.fullscreen)
		return true
	if e.is_action_pressed("tab_previous", true): tab(page - 1)
	elif e.is_action_pressed("tab_next", true): tab(page + 1)
	elif e.is_action_pressed("nav_up", true): select(cursor - 1)
	elif e.is_action_pressed("nav_down", true): select(cursor + 1)
	elif e.is_action_pressed("nav_left", true): adjust(-1)
	elif e.is_action_pressed("nav_right", true): adjust(1)
	elif e.is_action_pressed("confirm"): confirm()
	elif e.is_action_pressed("go_here") and mode == "map": mapview.travel()
	elif e.is_action_pressed("stage_photo") and mode == "map": mapview.stage_photo()
	elif e.is_action_pressed("apply_item") and mode == "garage":
		if page == 1 and cursor == 5: workshop.edition()
		else: adjust(1)
	elif e.is_action_pressed("factory"):
		if mode == "garage": workshop.factory()
		elif mode == "map": mapview.clear()
	return true

func select(n: int) -> void :
	if n != cursor: host.sound.ui("tick")
	match mode:
		"pause": cursor = posmod(n, PAUSE_ITEMS.size())
		"exit": cursor = posmod(n, 2)
		"garage": workshop.select(n)
		"debug", "settings", "help": panel.select(n)
		"map": mapview.select(n)

func tab(n: int) -> void :
	host.sound.ui("focus")
	match mode:
		"garage": workshop.tab(n)
		"debug", "settings", "help": panel.tab(n)
		"map": mapview.tab(n)

func adjust(d: int) -> void :
	host.sound.ui("click")
	match mode:
		"garage": workshop.adjust(d)
		"debug", "settings", "help": panel.adjust(d)
		"map": mapview.adjust(d)
		"exit": cursor = 1 - cursor

func confirm() -> void :
	host.sound.ui("select")
	match mode:
		"pause":
			match PAUSE_MODES[cursor]:
				"save": hint("Профиль сохранён" if host.save_game() else "Сохранение недоступно")
				"hud_edit":
					if is_instance_valid(host.touch_pad): host.touch_pad.start_editor()
					else: hint("Редактор доступен в тач-режиме")
				_: change(PAUSE_MODES[cursor])
		"exit":
			if cursor == 0: change("pause")
			else: host.finish()
		"garage":
			var i: = workshop.i
			change("drive")
			host.select_car(i)
			host.save_game()
		"debug", "settings", "help": panel.confirm()
		"map": mapview.confirm()

func click(action: String, n: int = -1, side: int = -1, twice: = false) -> void :
	match action:
		"tab": tab(n)
		"option":
			var old: = cursor
			select(n)
			if mode == "garage":
				if page == 0 and twice: confirm()
				elif page == 1 and n == 5 and twice: workshop.edition()
				elif page != 0 and n == old: adjust(1)
			elif mode == "map":
				if twice: mapview.confirm()
			else: confirm()
		"adjust":
			select(n)
			adjust(side)
		"back": back()
		"retry_run":
			change("drive")
			events.cancel(false)
			host.retry()
		"abandon":
			change("drive")
			events.cancel()
		"chip": workshop.paint(n)
		"special": workshop.edition()
		"factory": workshop.factory()
		"slider":
			slider_id = n
			workshop.slider(n, mouse.x)
		"drive_car", "confirm": confirm()
		"marker": mapview.mark(n)
		"travel": mapview.travel()
		"open_sights":
			if mode == "drive" and mapview:
				change("map")
				if mode == "map": mapview.tab(mapview.SCENIC)
		"stage_photo": mapview.stage_photo()
		"clear": mapview.clear()
		"photo_save": photo.capture()
		"garage", "map", "console", "drive", "help", "settings", "debug", "photo": change(action)

func retry_available() -> bool:
	return events.active != null or events.jump != null or events.can_retry() or host.places.on_course(host.driver.position)

func pause_screen() -> void :
	backdrop(Color("03122194"))
	if mode == "exit":
		cut(449, 282, 702, 293, Color("091a2af9"), 21.0)
		txt(471, 346, "ЗАКОНЧИТЬ ПОЕЗДКУ?", 37, FG, SLANT, 658, CENTER)
		txt(472, 407, "Профиль будет сохранён", 21, PALE, BOLD, 656, CENTER)
		button(497, 472, 287, 56, "ОСТАТЬСЯ", "option", 0, cursor == 0)
		button(805, 472, 290, 56, "ВЫЙТИ", "option", 1, cursor == 1)
		return
	fill( - margin.x / unit, - margin.y / unit, 586 + margin.x / unit, 900.0 + margin.y * 2.0 / unit, Color("061422df"))
	header("ПАУЗА", "ДОЛИНА ВЕТРОВ")
	for j in PAUSE_ITEMS.size(): option(50, 206 + j * 54.0, 486, j, PAUSE_ITEMS[j], "", 51)
	if retry_available():
		var reset_key: = "Y" if has_pad else "T"
		var cancel_key: = "X" if has_pad else "BACKSPACE"
		var title: String = "ПОЛИГОН УДАРА" if host.places.on_course(host.driver.position) else events.retry_gate.spec.title.to_upper()
		cut(1093, 431, 453, 205, GLASS, 16)
		txt(1122, 464, title, 21, ICE, SLANT, 390)
		button(1122, 491, 392, 54, reset_key + "    ПОВТОРИТЬ СО СТАРТА", "retry_run", -1, true)
		if events.active or events.jump:
			button(1122, 558, 392, 52, cancel_key + "    ПРЕРВАТЬ ЗАЕЗД", "abandon")
		else: txt(1122, 584, "Автомобиль будет восстановлен", 17, FG, BOLD, 390)
	cut(1093, 650, 453, 132, GLASS, 16)
	txt(1122, 677, host.driver.spec.model.to_upper() + "    /    " + host.driver.spec.rank, 23, LIME, SLANT, 390)
	txt(1122, 717, RoadAtlas.REGIONS[host.region] + "    ·    " + weather.clock_text(), 19, FG, BOLD, 390)
	txt(1122, 752, "Пробег   " + distance_text(user.odometer) + "     Жетоны   %d/8" % events.tokens(), 17, PALE, BOLD, 398)
	footer([["↑ ↓", "Выбор"], ["ENTER", "Открыть", "confirm"], ["ESC", "Вернуться", "drive"], ["F2", "Тесты", "debug"], ["F6", "Управление", "help"]])
