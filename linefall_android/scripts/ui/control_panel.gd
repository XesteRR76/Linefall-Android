class_name TestMenu
extends RefCounted
const TEST: = ["ЛОКАЦИИ", "МАШИНЫ", "МИР", "ПОМОЩЬ", "ПРИБОРЫ", "СИСТЕМА", "ТАЧ"]
const PREFS: = ["СИСТЕМА", "ЗВУК", "ТАЧ", "ПОМОЩЬ", "ПРИБОРЫ", "МИР"]
const HELP: = ["ЕЗДА", "ГЕЙМПАД", "МЕНЮ", "ЗАЕЗДЫ"]
const ORDER: = [5, 7, 6, 3, 4, 2]
const QUALITY: = ["Лёгкая", "Высокая", "Ультра"]
const STEER_MODES: = ["Кнопки", "Слайдер", "Гироскоп"]
const PRESETS: = ["Стандарт", "Компакт", "Широкий", "Своя"]
const GUIDE: = [
	[["◀  /  ▶", "Руль (можно вести пальцем между кнопками)."], ["ГАЗ / ТОРМ", "Педали справа. На автомате удержание ТОРМ включает задний ход."], ["РУЧН", "Ручник. Для дрифта отключите стабилизацию и антипробуксовку."], ["Экран", "Свайп по центру экрана поворачивает камеру."], ["ТЕСТ", "Открывает тестовое меню (включая Полигон удара)."], ["ПОВТОР", "Повторяет краш-тест или заезд с восстановлением машины."], ["Автор", "Оригинал: Cryptopiy — https://www.youtube.com/@cryptopiy_"], ["Q − / E +", "Передачи на механике (кнопки появляются в ручном режиме)."], ["« ПЕРЕМОТ", "Удерживайте для перемотки времени до 12 секунд."]], 
	[["RT  /  LT", "Газ и тормоз. При остановке автомат включает задний ход."], ["Стики", "Левый управляет рулём, правый — взглядом. Нажатия включают гудок и вид назад."], ["A  /  B  /  X", "Ручник, передача вверх и передача вниз."], ["Y  /  LB", "Возврат на дорогу и перемотка."], ["RB  /  VIEW", "Смена камеры и гараж."], ["Крестовина", "Вверх — ремонт, вниз — тесты, вправо — карта, влево — фары."], ["MENU", "Пауза и параметры. В меню крестовина выбирает, A принимает, B возвращает."], ["LB  /  RB", "В меню меняют вкладки. На карте Y переносит к выбранной точке."], ["Фото", "Стики для движения и обзора. Бамперы меняют высоту, A делает снимок."]], 
	[["Tab  /  F1", "Машины и мастерская. Перетаскивайте машину мышью, колесо меняет масштаб."], ["Q  /  E", "Переключить вкладку. Стрелки меняют строку и значение."], ["Enter", "Выбрать машину или подтвердить действие. X сбрасывает её настройку."], ["M", "Карта. Выберите испытание или щёлкните по дороге для GPS."], ["P  /  F12", "Фоторежим и сохранение снимка. В кадр интерфейс не попадёт."], ["~  /  F10", "Консоль. Введите help для списка команд, places для списка мест."], ["F2  /  F3", "Тестовое меню и счётчик частоты кадров."], ["F4  /  U  /  N", "Скрыть интерфейс, сменить км/ч на mph, включить музыку."], ["Esc  /  F5  /  F11", "Пауза, быстрое сохранение и полноэкранный режим."]], 
	[["Радар", "Пересеките линию между яркими флагами в любом направлении."], ["Средняя скорость", "Пройдите все ворота подряд. Результат равен длине зоны, делённой на время."], ["Дрифт", "Держите занос на скорости от 32 км/ч. Непрерывный занос повышает множитель."], ["Прыжок", "Разгонитесь перед трамплином. Результат зачтётся при посадке на колёса."], ["Гонка", "Следите за флагами и обгоняйте призраков. Они не сталкиваются с игроком."], ["На время", "Кольцо ветров. Длина 21,14 км. Отсчёт начинается между стартовыми флагами."], ["Жетоны и фото", "Собирайте знаки у обочин. На панорамах нажмите P и сделайте снимок."], ["CR", "Кредиты открывают особую окраску. Ищите забытый родстер в горах."], ["Backspace  /  T", "Отмена заезда. После финиша, прыжка или отмены нажмите T для повтора."]]
]
var h: Sheet
var host: Linefall
var poi: Array
var names: Array
var mode: = 0
var list: Array = []
var last_density: = 0.30 if OS.has_feature("mobile") else 0.626

func install(ui: Sheet) -> void :
	h = ui
	host = h.host
	poi = RoadAtlas.POI.keys()
	names = h.user.assists.keys()

func show() -> void :
	tab(0)

func tab(n: int) -> void :
	var size: = HELP.size() if h.mode == "help" else (TEST.size() if h.mode == "debug" else PREFS.size())
	h.page = posmod(n, size)
	mode = ORDER[h.page] if h.mode == "settings" else h.page
	h.cursor = host.driver.index if mode == 1 and h.mode != "help" else 0
	update()

func update() -> void :
	var p: = h.user.prefs
	var d: = host.driver
	var w: = host.weather
	list.clear()
	if h.mode == "help":
		list = GUIDE[h.page].duplicate()
		return
	match mode:
		0:
			for key in poi: list.append([RoadAtlas.POI[key][0], key])
		1:
			for c in Catalog.cars: list.append([c.model + "    /    " + c.family, c.rank + "    " + c.drive])
		2:
			list = [["Часы", w.clock_text()], ["Смена дня и ночи", h.bool_text(w.cycle)], ["Погода", w.preset.title], ["Смена погоды", h.bool_text(w.weather_auto)], ["Трафик", h.bool_text(host.traffic.density > 0.001)], ["Плотность", "%d%%" % roundi(host.traffic.density * 100.0)], ["Фары", ["Авто", "Вкл", "Выкл"][d.lights_mode]], ["Камера", FollowCam.LABELS[h.cam.mode]]]
		3:
			for k: String in names:
				var label: = h.bool_text(h.user.assists[k])
				if k == "auto": label = "Автомат" if h.user.assists[k] else "Механика"
				list.append([Sheet.ASSIST_NAMES[k], label])
		4:
			list = [["Частота кадров", h.bool_text(p.show_fps)], ["Телеметрия и XYZ", h.bool_text(p.telemetry)], ["Спидометр", h.bool_text(p.speed)], ["Единицы", "mph" if p.imperial else "км/ч"], ["Тряска камеры", h.bool_text(p.shake)], ["Ремонт на месте", "F"], ["Вернуть на колёса", "R"], ["Замедление при аварии", h.bool_text(p.slow_crash)]]
		5:
			var fps_txt: String = "Макс" if int(p.fps_cap) == 0 else "%d FPS" % int(p.fps_cap)
			list = [["Графика", QUALITY[w.quality]], ["Лимит FPS", fps_txt], ["Авто-охлаждение", h.bool_text(p.auto_cool)], ["Разрешение 3D", "%d%%" % roundi(p.scale * 100.0)], ["Трафик", h.bool_text(host.traffic.density > 0.001)], ["Плотность трафика", "%d%%" % roundi(host.traffic.density * 100.0)], ["Сохранить профиль", "F5"]]
		7:
			list = [["Звук игры", "Выкл" if bool(p.muted) else "Вкл"], ["Общая громкость", "%d%%" % roundi(float(p.volume) * 100.0)], ["Двигатель", "%d%%" % roundi(float(p.motor_vol) * 100.0)], ["Эффекты и среда", "%d%%" % roundi(float(p.sfx_vol) * 100.0)], ["Радио SIGNAL 93.6", h.bool_text(p.music)], ["Громкость радио", "%d%%" % roundi(float(p.music_vol) * 100.0)]]
		6:
			list = [["Редактор кнопок (HUD)", "Открыть"], ["Тип руля", STEER_MODES[int(p.steer_mode)]], ["Пресет раскладки", PRESETS[int(p.layout_preset)]], ["Общий размер", "%d%%" % roundi(float(p.btn_scale) * 100.0)], ["Общая прозрачность", "%d%%" % roundi(float(p.btn_opacity) * 100.0)], ["Чувств. руля", "%.1f×" % float(p.steer_sens)], ["Зеркально (левша)", h.bool_text(p.swap_sides)], ["Виброотклик", h.bool_text(p.haptics)], ["Автогаз (круиз)", h.bool_text(p.auto_gas)]]

func select(n: int) -> void :
	h.cursor = posmod(n, list.size())

func adjust(dir: int) -> void :
	if h.mode == "help":
		tab(h.page + dir)
		return
	var i: = h.cursor
	var w: = host.weather
	var d: = host.driver
	var p: = h.user.prefs
	match mode:
		0: select(i + 8 * dir)
		1: select(i + dir)
		2:
			match i:
				0: w.set_hour(w.hour + dir * 0.5)
				1: w.cycle = not w.cycle
				2:
					w.change_weather(posmod(w.weather_id + dir, 5), true)
					w.till_front = 210.0
				3: w.weather_auto = not w.weather_auto
				4:
					if host.traffic.density > 0.001:
						last_density = host.traffic.density
						host.traffic.set_density(0.0)
					else:
						host.traffic.set_density(maxf(0.15, last_density))
						host.traffic.seed_around()
					p.density = host.traffic.density
				5:
					var nd2: float = clampf(snappedf(host.traffic.density + dir * 0.05, 0.05), 0.0, 1.0)
					host.traffic.set_density(nd2)
					if nd2 > 0.001: last_density = nd2
					p.density = nd2
				6:
					d.lights_mode = posmod(d.lights_mode + dir, 3)
					p.lights = d.lights_mode
					d.shell.lights(w.dark if d.lights_mode == 0 else d.lights_mode == 1, false, false)
				7:
					h.cam.mode = posmod(h.cam.mode + dir, 4)
					h.cam.recenter()
		3:
			var id: String = names[i]
			h.user.assists[id] = not h.user.assists[id]
		4:
			match i:
				0: p.show_fps = not p.show_fps
				1: p.telemetry = not p.telemetry
				2: p.speed = not p.speed
				3: p.imperial = not p.imperial
				4:
					p.shake = not p.shake
					h.cam.shake_enabled = p.shake
				5, 6: confirm()
				7: p.slow_crash = not p.slow_crash
		5:
			match i:
				0: w.set_quality(posmod(w.quality + dir, 3))
				1:
					var caps: = [30, 45, 60, 90, 120, 0]
					var idx: = caps.find(int(p.fps_cap))
					if idx < 0: idx = 2
					p.fps_cap = caps[posmod(idx + dir, caps.size())]
					host.apply_fps_cap()
				2:
					p.auto_cool = not p.auto_cool
					if not p.auto_cool:
						host.auto_scale_drop = 0.0
						host.eco_active = false
						host.set_render_scale(p.scale)
					host.apply_fps_cap()
				3: host.set_render_scale(clampf(snappedf(p.scale + dir * 0.05, 0.05), 0.40, 1.0))
				4:
					if host.traffic.density > 0.001:
						last_density = host.traffic.density
						host.traffic.set_density(0.0)
					else:
						host.traffic.set_density(maxf(0.15, last_density))
						host.traffic.seed_around()
					p.density = host.traffic.density
				5:
					var nd: float = clampf(snappedf(host.traffic.density + dir * 0.05, 0.05), 0.0, 1.0)
					host.traffic.set_density(nd)
					if nd > 0.001: last_density = nd
					p.density = nd
				6: confirm()
		7:
			match i:
				0: host.set_muted(not bool(p.muted))
				1: host.set_volume(snappedf(float(p.volume) + dir * 0.05, 0.05))
				2: p.motor_vol = clampf(snappedf(float(p.motor_vol) + dir * 0.05, 0.05), 0.0, 1.0)
				3: p.sfx_vol = clampf(snappedf(float(p.sfx_vol) + dir * 0.05, 0.05), 0.0, 1.0)
				4: p.music = not p.music
				5: p.music_vol = clampf(snappedf(float(p.music_vol) + dir * 0.05, 0.05), 0.0, 1.0)
		6:
			match i:
				0: confirm()
				1: p.steer_mode = posmod(int(p.steer_mode) + dir, 3)
				2:
					p.layout_preset = posmod(int(p.layout_preset) + dir, 4)
					if int(p.layout_preset) != 3:
						p.custom_pos = {}
						p.custom_layout = {}
				3:
					var old_sc: float = clampf(float(p.btn_scale), 0.70, 1.40)
					var new_sc: float = clampf(snappedf(old_sc + dir * 0.05, 0.05), 0.70, 1.40)
					p.btn_scale = new_sc
					var ratio: float = new_sc / maxf(0.1, old_sc)
					if p.get("custom_layout") is Dictionary and not p.custom_layout.is_empty():
						for k: String in p.custom_layout.keys():
							var arr: Variant = p.custom_layout[k]
							if arr is Array and arr.size() >= 3:
								arr[2] = clampf(float(arr[2]) * ratio, 0.50, 2.20)
				4: p.btn_opacity = clampf(snappedf(float(p.btn_opacity) + dir * 0.05, 0.05), 0.30, 1.0)
				5: p.steer_sens = clampf(snappedf(float(p.steer_sens) + dir * 0.1, 0.1), 0.50, 2.0)
				6: p.swap_sides = not p.swap_sides
				7: p.haptics = not p.haptics
				8: p.auto_gas = not p.auto_gas
	update()

func confirm() -> void :
	if h.mode == "help":
		tab(h.page + 1)
		return
	var i: = h.cursor
	if mode == 0:
		host.jump_to(poi[i])
		h.call("change", "drive")
	elif mode == 1:
		host.select_car(i)
		h.call("change", "drive")
	elif mode == 4 and i in [5, 6]:
		if i == 5: host.repair()
		else: host.reset_car()
		h.call("change", "drive")
	elif mode == 5 and i == 6:
		h.hint("Профиль сохранён" if host.save_game() else "Сохранение недоступно")
	elif mode == 6 and i == 0:
		if is_instance_valid(host.touch_pad):
			host.touch_pad.start_editor()
		else:
			h.hint("Редактор доступен в тач-режиме")
	else: adjust(1)

func draw() -> void :
	if h.mode == "help":
		draw_help()
		return
	var wide: = mode == 0
	var w: = 1182.0 if wide else 724.0
	h.backdrop(Color("030c1640"))
	h.fill( - h.margin.x / h.unit, - h.margin.y / h.unit, w + h.margin.x / h.unit, 900.0 + h.margin.y * 2.0 / h.unit, Color("041423eb"))
	h.header("ТЕСТОВОЕ МЕНЮ" if h.mode == "debug" else "ПАРАМЕТРЫ", "СВОБОДНАЯ ЕЗДА")
	h.tab_strip(TEST if h.mode == "debug" else PREFS, 49, 184, 1080.0 if wide else 626.0, h.page)
	for j in list.size():
		if wide:
			var x: = 50 + floori(j / 8.0) * 362
			var y: = 252 + (j % 8) * 61
			var chosen: bool = h.cursor == j
			var over: = h.hot(Rect2(x, y, 354.0, 56.0), "option", j)
			h.cut(x, y, 354.0, 56.0, Sheet.LIME if chosen else (Color("2d4857") if over else Color("172f40ed")))
			h.txt(x + 16, y + 27, list[j][0], 20, Sheet.INK if chosen else Sheet.FG, Sheet.BOLD, 221)
			h.txt(x + 227, y + 27, list[j][1], 16, Sheet.INK if chosen else Sheet.ICE, Sheet.BLACK, 111, Sheet.RIGHT)
		else:
			h.option(50, 253 + j * 51, 624, j, list[j][0], list[j][1], 51.0)
	if h.mode == "debug":
		h.call("telemetry", host.driver)
	if mode == 0:
		h.txt(51, 785, "Enter   /   Переместиться сразу.   Команда в консоли    tp " + list[h.cursor][1], 17, Sheet.PALE, Sheet.BOLD, 901)
	elif mode == 2:
		h.txt(51, 688, "В горах дождь переходит в снег. В каньоне возможна пыль.", 17, Sheet.PALE, Sheet.BOLD, 622)
		h.txt(51, 723, "%s     /     Множитель сцепления     × %.2f" % [host.weather.local_title(), host.weather.local_grip()], 17, Sheet.AQUA, Sheet.BOLD, 622)
	elif mode == 3:
		h.txt(53, 610, "Рекомендуется для дрифта", 19, Sheet.LIME, Sheet.BLACK, 600)
		h.txt(53, 647, "Отключите ESC и TCS, оставьте помощь рулём.", 17, Sheet.PALE, Sheet.BOLD, 600)
		h.txt(53, 682, "На механике передачи меняются клавишами Q и E.", 17, Sheet.PALE, Sheet.BOLD, 600)
	elif mode == 7:
		h.txt(51, 679, "Мастер: %s · %d%%   |   Мотор: %d%%   |   Эффекты: %d%%" % ["ВЫКЛ" if bool(host.profile.prefs.muted) else "ВКЛ", roundi(float(host.profile.prefs.volume) * 100.0), roundi(float(host.profile.prefs.motor_vol) * 100.0), roundi(float(host.profile.prefs.sfx_vol) * 100.0)], 17, Sheet.AQUA, Sheet.BLACK, 622)
		h.txt(51, 725, "Настройки звука сохраняются автоматически.", 17, Sheet.PALE, Sheet.BOLD, 622)
		h.txt(51, 759, "Автор игры: Cryptopiy — https://www.youtube.com/@cryptopiy_", 16, Sheet.ASH, Sheet.BOLD, 622)
	elif mode == 6:
		h.txt(51, 725, "Тап — выбрать, тяните — двигать, угол / 2 пальца / ползунок — размер.", 17, Sheet.PALE, Sheet.BOLD, 622)
		h.txt(51, 759, "Автор игры: Cryptopiy — https://www.youtube.com/@cryptopiy_", 16, Sheet.ASH, Sheet.BOLD, 622)
	elif mode == 4 or mode == 5:
		var renderer: = RenderingServer.get_current_rendering_method().to_upper()
		var dims: = DisplayServer.window_get_size()
		var eco_label: = " · ECO" if host.eco_active else ""
		h.txt(51, 679, "%s · %d×%d · %s%s" % [renderer, dims.x, dims.y, h.fps_text, eco_label], 19, Sheet.AQUA, Sheet.BLACK, 622)
		h.txt(51, 713, h.ms_text, 18, Sheet.PALE, Sheet.BOLD, 622)
		h.txt(51, 759, "Для 60 FPS на 1.5K экранах: Лёгкая, 40–60%, Трафик 0–20%.", 17, Sheet.PALE, Sheet.BOLD, 622)
		h.txt(51, 789, "Автор игры: Cryptopiy — https://www.youtube.com/@cryptopiy_", 16, Sheet.ASH, Sheet.BOLD, 622)
	h.footer([["↑ ↓", "Выбор"], ["← →", "Изменить"], ["Q E", "Вкладки"], ["ENTER", "Применить", "confirm"], ["ESC", "Назад", "back"]])

func draw_help() -> void :
	h.backdrop(Color("061522ef"))
	h.header("УПРАВЛЕНИЕ", "СПРАВОЧНИК")
	h.tab_strip(HELP, 51, 187, 1357, h.page)
	for i in list.size():
		var y: = 261 + i * 58.0
		h.cut(52, y, 282, 52, Sheet.LIME if h.cursor == i else Sheet.PANEL, 11.0)
		h.txt(68, y + 25, list[i][0], 20, Sheet.INK if h.cursor == i else Sheet.ICE, Sheet.BLACK, 247)
		h.txt(371, y + 25, list[i][1], 20, Sheet.FG, Sheet.BOLD, 1158)
		h.fill(363, y + 53, 1175, 1, Sheet.HAZE)
	h.footer([["Q E", "Вкладки"], ["ENTER", "Дальше", "confirm"], ["ESC", "Назад", "back"]])
