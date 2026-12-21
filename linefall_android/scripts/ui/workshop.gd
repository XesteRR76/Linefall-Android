class_name Workshop
extends RefCounted
const Hall = preload("res://scripts/ui/pavilion.gd")
const PAGES: = ["МАШИНЫ", "СТИЛЬ", "ДЕТАЛИ", "ТЮНИНГ"]
const TITLES: = ["ГАРАЖ", "МАСТЕРСКАЯ", "УЛУЧШЕНИЯ", "НАСТРОЙКА"]
const NAMES: = ["Огонь", "Лимон", "Кармин", "Море", "Лазурь", "Шторм", "Лаванда", "Хаки", "Лёд", "Серебро", "Уголь", "Медь"]
const ALLOY: = ["Сатин", "Графит", "Бронза", "Слоновая кость", "Коралл", "Сапфир"]
const EDITIONS: = ["Айсберг", "Закат", "Туманность", "Кортеза"]
const SPECIALS: = ["80dffa", "e15b77", "714296", "1b8270"]
const FEES: = [1250, 2100, 3000, 0]
const UPGRADE_NAMES: = ["Завод", "Спорт", "Трек", "Профи"]
const TIP: = ["Короче передачи — выше тяга на колёсах", "Давление меняет сцепление и крен шины", "Отрицательный угол наклоняет колёса внутрь", "Жёсткость определяет ход под нагрузкой", "Демпфирование гасит раскачку", "Стабилизатор перераспределяет нагрузку", "Больше прижима увеличивает сопротивление", "Смещение тормозного усилия на переднюю ось"]
var h: Sheet
var game: Linefall
var hall: = Hall.new()
var i: = 3
var special: = 0
var config: Dictionary
var after: Dictionary
var base: Dictionary
var modified: = false
var current: CarSpec
var original_paint: String
var swatches: Array = []
var dirty: Dictionary = {}

func install(sheet: Sheet) -> void :
	h = sheet
	game = h.host
	game.add_child(hall)
	hall.setup(game)

func show() -> void :
	i = game.driver.index
	h.cursor = i
	h.page = 0
	modified = false
	dirty.clear()
	hall.enter(i)
	update()

func update() -> void :
	config = h.user.configs[i]
	current = Catalog.cars[i]
	original_paint = current.paint.to_html(false)


	swatches = Catalog.CHIPS.duplicate()
	if not swatches.has(original_paint): swatches.append(original_paint)
	after = Catalog.computed(i, config)
	base = Catalog.computed(i, Catalog.standard(i))
	hall.show_model(i)

func hide() -> void :
	hall.leave()
	if dirty.has(game.driver.index): game.driver.refresh(h.user.configs[game.driver.index])
	if modified: game.save_game()

func tab(n: int) -> void :
	h.page = posmod(n, PAGES.size())
	h.cursor = i if h.page == 0 else 0

func size() -> int:
	return [Catalog.FLEET.size(), 6, 6, 8][h.page]

func select(n: int) -> void :
	h.cursor = posmod(n, size())
	if h.page == 0:
		i = h.cursor
		update()

func adjust(dir: int) -> void :
	var row: = h.cursor
	match h.page:
		0:
			select(i + dir)
			return
		1:
			match row:
				0:
					var index: = swatches.find(config.paint)
					if index < 0 and dir < 0: index = 0
					config.paint = swatches[posmod(index + dir, swatches.size())]
				1: config.finish = posmod(config.finish + dir, 3)
				2: config.stripe = not config.stripe
				3: config.style = 1 - config.style
				4: config.rim = posmod(config.rim + dir, Catalog.ALLOYS.size())
				5:
					special = posmod(special + dir, 4)
					return
		2:
			var k: = Catalog.UPGRADES[row] as String
			config.stages[k] = clampi(config.stages[k] + dir, 0, 3)
		3:
			var t: = Catalog.tunes[row]
			config.tune[t.key] = clampf(snappedf(float(config.tune[t.key]) + t.step * dir, t.step), t.minimum, t.maximum)
	changed()

func paint(index: int) -> void :
	if h.cursor == 4:
		if index < 0 or index >= Catalog.ALLOYS.size(): return
		config.rim = index
	else:
		if index < 0 or index >= swatches.size(): return
		config.paint = swatches[index]
	changed()

func changed() -> void :
	modified = true
	dirty[i] = true
	update()

func factory() -> void :
	h.user.configs[i] = Catalog.standard(i)
	changed()
	h.hint("Заводские настройки   /   " + current.model)

func special_available(index: int) -> bool:
	if index == 3: return h.user.collected.has("lido")
	return h.user.purchased.has(SPECIALS[index])

func edition() -> void :
	var code: = SPECIALS[special] as String
	if not special_available(special):
		if special == 3:
			h.hint("Найдите забытый Lido на Облачной тропе")
			return
		if h.user.credits < FEES[special]:
			h.hint("Нужно ещё %d CR. Пройдите испытания." % (FEES[special] - h.user.credits))
			return
		h.user.credits -= FEES[special]
		h.user.purchased[code] = true
	config.paint = code
	config.finish = 2
	config.stripe = true
	config.style = 1
	config.rim = [1, 3, 5, 2][special]
	changed()
	h.hint("Установлен комплект «" + EDITIONS[special] + "»")

func draw() -> void :
	h.fill( - h.margin.x / h.unit, - h.margin.y / h.unit, 585 + h.margin.x / h.unit, 900.0 + h.margin.y * 2.0 / h.unit, Color("061523eb"))
	h.fill(585, 0, 2, 828, Sheet.HAZE)

	h.fill(587, - h.margin.y / h.unit, 1020.0 + h.margin.x / h.unit, h.margin.y / h.unit, Color("061323c5"))
	for band in 46:
		var opacity: = 0.773 * (1.0 - smoothstep(0.0, 46.0, float(band)))
		h.fill(587, band * 5.0, 1020.0 + h.margin.x / h.unit, 5.0, Color(Color("061323"), opacity))
	h.header(TITLES[h.page], "АВТОПАРК   /   %d МОДЕЛЕЙ" % Catalog.FLEET.size())
	h.tab_strip(PAGES, 49, 185, 492, h.page)
	if h.page == 0: roster()
	elif h.page == 1: styling()
	elif h.page == 2: upgrades()
	else: tuning()
	h.txt(638, 76, current.model.to_upper(), 62, Sheet.FG, Sheet.SLANT, 412, Sheet.LEFT, true)
	h.slant(638, 123, 89, 35, Sheet.LIME)
	h.txt(646, 140, current.rank, 20, Sheet.DEEP, Sheet.SLANT, 73, Sheet.CENTER)
	h.slant(724, 123, 335, 35, Sheet.GLASS)
	h.txt(737, 140, current.family + "    /    " + current.drive + "    /    " + ("%d цил." % current.cylinders), 17, Sheet.FG, Sheet.BLACK, 301, Sheet.CENTER)
	h.txt(1180, 114, "МЫШЬ   /   Вращение и зум", 15, Sheet.PALE, Sheet.BLACK, 367, Sheet.RIGHT, true)
	statistics()
	h.footer([["↑ ↓", "Выбор"], ["← →", "Изменить"], ["Q E", "Вкладки"], ["X", "Завод", "factory"], ["ENTER", "Выехать", "drive_car"], ["ESC", "Закрыть", "back"]])

func roster() -> void :
	h.txt(64, 256, "МОДЕЛЬ", 14, Sheet.ASH, Sheet.BLACK)
	h.txt(250, 256, "КЛАСС", 14, Sheet.ASH, Sheet.BLACK, 81, Sheet.CENTER)
	h.txt(357, 256, "ПРИВОД", 14, Sheet.ASH, Sheet.BLACK)
	h.txt(459, 256, "КВТ", 14, Sheet.ASH, Sheet.BLACK, 56, Sheet.RIGHT)
	for j in Catalog.FLEET.size():
		var y: = 272 + j * 45.5
		var c: = Catalog.cars[j]
		var active: = i == j
		var hovered: = h.hot(Rect2(50, y, 489, 42), "option", j)
		var ink: = Sheet.DEEP if active else Sheet.FG
		h.cut(50, y, 489, 42, Sheet.LIME if active else (Color("2b485a") if hovered else Color("162c3eda")), 8.0)
		h.slant(65, y + 11, 20, 20, Color(h.user.configs[j].paint), 4.0)
		h.txt(96, y + 19, c.model.to_upper(), 20, ink, Sheet.SLANT, 143)
		h.slant(248, y + 7, 84, 27, Color(Sheet.DEEP, 0.9) if active else Color("2e485a"), 6.0)
		h.txt(253, y + 20, c.rank, 15, Sheet.FG, Sheet.SLANT, 74, Sheet.CENTER)
		h.txt(357, y + 20, c.drive, 16, ink, Sheet.BOLD)
		var kw: = float(Catalog.computed(j, h.user.configs[j]).kw)
		h.txt(448, y + 20, "%d" % kw, 17, ink, Sheet.BLACK, 67, Sheet.RIGHT)
		if j == game.driver.index: h.fill(50, y + 5, 5, 32, Sheet.PEEL if active else Sheet.AQUA)
	h.txt(53, 797, "Текущая машина    /    " + game.driver.spec.model, 16, Sheet.ASH, Sheet.BOLD, 459)

func styling() -> void :
	var finish: = Catalog.FINISHES[config.finish] as String
	var id: = Catalog.CHIPS.find(config.paint)
	var col: String = NAMES[id] if id >= 0 else "#" + config.paint
	if config.paint == original_paint:
		if id >= 0: col = NAMES[id] + " · завод"
		else: col = "Серебро Strale" if current.model == "Strale" else "Заводская"
	if SPECIALS.has(config.paint): col = EDITIONS[SPECIALS.find(config.paint)]
	var stack: Array = [["Краска", col], ["Покрытие", finish], ["Гоночные полосы", h.bool_text(config.stripe)], ["Диски", "Турбина" if config.style else "Спицы"], ["Цвет дисков", ALLOY[config.rim]], ["Особый комплект", EDITIONS[special]]]
	for j in stack.size():
		h.option(50, 261 + j * 54, 490, j, stack[j][0], stack[j][1], 54)
	if h.cursor == 5:
		var owned: = special_available(special)
		var txt: String = "Установить" if owned else ("Найти Lido в горах" if special == 3 else "Купить за %d CR" % FEES[special])
		h.fill(55, 608, 54, 54, Color(SPECIALS[special]))
		h.button(126, 608, 410, 54, txt, "special", -1, true)
		h.txt(54, 701, "Металлик, полосы и особые диски", 18, Sheet.FG, Sheet.BOLD, 465)
		h.txt(54, 730, "Купленный комплект подходит всей коллекции", 16, Sheet.ASH, Sheet.BOLD, 465)
	else:
		var color_set: Array = Catalog.ALLOYS if h.cursor == 4 else Catalog.CHIPS
		for n in color_set.size():
			var col_rect: = Rect2(57 + (n % 6) * 81, 610 + floori(n / 6.0) * 63, 68, 49)
			var hover: = h.hot(col_rect, "chip", n)
			var chosen: bool = config.rim == n if h.cursor == 4 else config.paint == color_set[n]
			if chosen or hover: h.draw_rect(col_rect.grow(4), Sheet.LIME if chosen else Sheet.FG, false, 3.0)
			h.draw_rect(col_rect, Color(color_set[n]))
		if h.cursor != 4:
			var row: = Rect2(57, 740, 473, 46)
			var over: = h.hot(row, "chip", swatches.find(original_paint))
			var original: bool = config.paint == original_paint
			h.draw_rect(row, Sheet.PANEL if not over else Sheet.HAZE)
			if original or over: h.draw_rect(row.grow(3), Sheet.LIME if original else Sheet.FG, false, 2.0)
			h.fill(57, 740, 68, 46, Color(original_paint))
			h.txt(142, 763, "Заводская краска", 18, Sheet.LIME if original else Sheet.FG, Sheet.BLACK, 233)
			h.txt(379, 763, "#" + original_paint.to_upper(), 17, Sheet.PALE, Sheet.BOLD, 133, Sheet.RIGHT)
			h.txt(55, 807, "Свой цвет    /    консоль   paint #rrggbb", 16, Sheet.ASH, Sheet.BOLD)
		else:
			h.txt(55, 761, "Палитра применяется сразу", 16, Sheet.ASH, Sheet.BOLD)

func upgrades() -> void :
	for n in 6:
		var u: = Catalog.upgrades[n]
		var level: int = config.stages[u.key]
		var y: = 257 + n * 76
		h.option(50, y, 490, n, u.title, UPGRADE_NAMES[level], 51.0)
		for j in 3: h.fill(51 + j * 164, y + 50, 158, 5, Sheet.AQUA if level > j else Sheet.HAZE)
	var u: = Catalog.upgrades[h.cursor]
	var n: int = config.stages[u.key]
	h.txt(53, 731, "Ступень %d / 3     ·     %+.1f%%" % [n, n * u.effect * 100], 22, Sheet.LIME, Sheet.BLACK, 470)
	h.txt(53, 766, u.units.capitalize() + "     /     к заводской версии", 17, Sheet.PALE, Sheet.BOLD, 473)
	h.txt(53, 797, "Улучшения доступны без покупки", 15, Sheet.ASH, Sheet.BOLD)

func tuning() -> void :
	for n in 8:
		var t: = Catalog.tunes[n]
		var value: float = config.tune[t.key]
		var y: = 250 + n * 64.0
		var s: = "%.2f %s" % [value, t.units]
		if t.key == "bias": s = "%.0f%% вперёд" % (after.bias * 100.0)
		if t.key == "gearing": s = "%.2f   /   %.2f×" % [after.gear, value]
		h.option(50, y, 490, n, t.title, s, 48)
		h.smallbar(52, y + 48, 486, inverse_lerp(t.minimum, t.maximum, value), Sheet.AQUA, 4)
		h.fill(51 + 486 * inverse_lerp(t.minimum, t.maximum, t.standard), y + 45, 2, 10, Sheet.FG)
		h.hot(Rect2(51, y + 45, 488, 14), "slider", n)
	h.txt(50, 782, TIP[h.cursor], 17, Sheet.PALE, Sheet.BOLD, 491)
	h.txt(50, 807, "Белая риска   /   заводское значение", 14, Sheet.ASH, Sheet.BOLD)

func slider(n: int, x: float) -> void :
	var t: = Catalog.tunes[n]
	config.tune[t.key] = snappedf(lerpf(t.minimum, t.maximum, clampf((x - 51.0) / 488.0, 0, 1)), t.step)
	select(n)
	changed()

func statistics() -> void :
	var fields: Array = [
		["МОЩНОСТЬ", "kw", 1.0, "кВт"], ["МАССА", "mass", 1.0, "кг"], ["СКОРОСТЬ", "speed", 0.621371 if h.user.prefs.imperial else 1.0, "mph" if h.user.prefs.imperial else "км/ч"], ["СЦЕПЛЕНИЕ", "grip", 100.0, "%"]]
	if h.page == 2 and h.cursor >= 2:
		var specific: Array = [["", "", 1.0, ""], ["", "", 1.0, ""], ["ПРУЖИНЫ", "spring", 0.001, "кН/м"], ["ТОРМОЗА", "brake", 100.0, "%"], ["МАССА", "mass", 1.0, "кг"], ["ПРИЖИМ", "df", 100.0, ""]][h.cursor]
		if h.cursor != 4: fields[3] = specific
	if h.page == 3:
		fields = [["ПЕРЕДАЧА", "gear", 100.0, ""], ["ПРУЖИНЫ", "spring", 0.001, "кН/м"], ["ПРИЖИМ", "df", 100.0, ""], ["ТОРМОЗА", "bias", 100.0, "%"]]
	h.cut(628, 679, 921, 116, Color("071623ee"), 18)
	for j in fields.size():
		var field: Array = fields[j]
		var x: = 653 + j * 224.0
		var key: = field[1] as String
		var before: = roundi(base[key] * field[2])
		var now: = roundi(after[key] * field[2])
		var diff: = now - before
		var c: = Sheet.LIME if diff * (1 if key != "mass" else -1) > 0 else Sheet.PEEL
		h.txt(x, 703, field[0], 15, Sheet.PALE, Sheet.BLACK, 190)
		var speed: String = ("%.2f" % (now * 0.01)) if key in ["gear", "df"] else str(now)
		h.txt(x, 736, speed + " " + str(field[3]), 30, Sheet.FG, Sheet.SLANT, 193)
		var comparison: String = "ЗАВОД" if diff == 0 else (("%+.2f" % (diff * 0.01)) if key in ["gear", "df"] else "%+d" % diff) + "   ОТ БАЗЫ"
		h.txt(x, 772, comparison, 14, Sheet.ASH if diff == 0 else c, Sheet.BLACK, 188)
		if j < 3: h.fill(x + 195, 703, 1, 68, Sheet.HAZE)
