class_name TripMap
extends RefCounted

const PAPER: Texture2D = preload("res://art/map.png")
const AREA: = Rect2(772, 35, 759, 759)
const SCALE: = 759.0 / 4000.0
const PAGES: = ["ВСЕ", "ТЕМП", "ЗАЕЗДЫ", "ПОИСК", "МЕСТА", "ВИДЫ"]
const SCENIC: = 5
const PREVIEWS: Texture2D = preload("res://art/destinations.png")

const LABEL_OFFSETS: = {
	"cape": Vector2(-45, -33), "surf": Vector2(-32, 24), "cliff": Vector2(-38, 14), 
	"palms": Vector2(-42, -25), "oldtown": Vector2(45, -16), "woodlane": Vector2(-35, 47), 
	"bell": Vector2(-39, -28), "lane": Vector2(42, -30), "square": Vector2(7, 46), 
	"mainst": Vector2(34, -21), 
}


const SIGHTS: = {
	"cape": [13.21, 1, "Морская дымка"], 
	"palms": [6.97, 0, "Рассвет"], 
	"mainst": [9.537, 0, "Ясное утро"], 
	"bell": [8.457, 0, "Утреннее солнце"], 
	"oldtown": [13.4, 2, "Дождь"], 
	"surf": [14.32, 1, "Низкие облака"], 
	"cliff": [14.13, 1, "Лёгкая дымка"], 
	"square": [9.276, 0, "Ясное утро"], 
	"woodlane": [9.86, 3, "Туман"], 
	"lane": [17.07, 0, "Вечернее солнце"], 
}
const FILTERS: = [[], ["trap", "speed", "drift", "jump"], ["race", "lap"], ["relic", "photo", "barn"], ["poi"]]
const G: Dictionary = {"trap": "V", "speed": "»", "drift": "D", "jump": "J", "race": "R", "lap": "T", "relic": "+", "photo": "P", "barn": "?", "poi": "·"}
const OFFSET: = Vector3(-68.0, 0, 91.0)
var h: Sheet
var host: Linefall
var markers: Array[Dictionary] = []
var projected: Array[PackedVector2Array] = []
var filtered: = PackedInt32Array()
var value: = 0
var hover: = -1
var selected: = 0
var first: = 0
var selected_way: = PackedVector2Array()
var planned: = PackedVector2Array()
var dest: = Vector3.ZERO
var time: = 0.0
var pointer: = Vector2.ZERO
var using_stick: = false
var nudge: = Vector2.ZERO

func install(ui: Sheet) -> void :
	h = ui
	host = h.host
	for road in h.atlas.drives:
		var line: = PackedVector2Array()
		for i in range(0, road.num, 3): line.append(project(road.points[i]))
		line.append(project(road.points[-1]))
		projected.append(line)
	for e in h.events.specs:
		var gate: RoadEvents.Gate = h.events.entrances[e.key]
		var point: = gate.frame.origin
		if e.kind == "barn": point += OFFSET
		markers.append({"name": e.title, "key": e.key, "kind": e.kind, "color": h.events.tint(e), "p": point, "xy": project(point), "e": e})
	for key: String in RoadAtlas.destinations:
		var p: = h.atlas.poi_pose(key).origin
		markers.append({"name": RoadAtlas.destinations[key][0], "key": key, "kind": "poi", "color": Sheet.ICE, "p": p, "xy": project(p), "e": null})

func project(p: Vector3) -> Vector2:
	return AREA.get_center() + Vector2(p.x, p.z) * SCALE

func to_world(p: Vector2) -> Vector3:
	var pos: = (p - AREA.get_center()) / SCALE
	return Vector3(pos.x, h.atlas.height(pos.x, pos.y), pos.y)

func show() -> void :
	var dist: = INF
	var id: = 0
	using_stick = false
	pointer = project(host.driver.position)
	hover = -1
	for i in h.events.specs.size():
		var d: = host.driver.position.distance_squared_to(markers[i].p)
		if d < dist:
			id = i
			dist = d
	tab(0)
	select(id)
	refresh()

func tab(n: int) -> void :
	hover = -1
	h.page = posmod(n, PAGES.size())
	filtered.clear()
	if h.page == SCENIC:
		h.visited_sights = true
		for key: String in SIGHTS:
			for i in markers.size():
				if markers[i].kind == "poi" and markers[i].key == key:
					filtered.append(i)
					break
	else:
		for i in markers.size():
			if (h.page == 0 and markers[i].kind != "poi") or markers[i].kind in FILTERS[h.page]: filtered.append(i)
	first = 0
	select(0)

func select(n: int) -> void :
	h.cursor = posmod(n, filtered.size())
	selected = filtered[h.cursor]
	var m: = markers[selected]
	if h.cursor < first: first = h.cursor
	if h.cursor >= first + 7: first = h.cursor - 6
	first = clampi(first, 0, maxi(0, filtered.size() - 7))
	selected_way.clear()
	var e: EventSpec = m.e
	if e and e.kind in RoadEvents.MULTI:
		var r: = h.atlas.roads[e.road]
		for j in ceili(e.length / 9.0):
			selected_way.append(project(r.at(e.distance + j * e.dir * 9.0).origin))
		selected_way.append(project(r.at(e.distance + e.length * e.dir).origin))
	if using_stick:
		pointer = marker_position(m)
		hover = selected

func marker_position(m: Dictionary) -> Vector2:
	if h.page == SCENIC: return m.xy + LABEL_OFFSETS.get(m.key, Vector2.ZERO)
	return m.xy

func adjust(direction: int) -> void :
	select(h.cursor + 7 * direction)

func move(p: Vector2) -> void :
	using_stick = false
	hover = -1
	var best: = 17.0
	for i in filtered:
		var d: = p.distance_to(marker_position(markers[i]))
		if d < best:
			best = d
			hover = i

func step(dt: float) -> void :
	time += dt
	var stick: = Input.get_vector("left_car", "right_car", "gas", "stop_car")
	if Input.get_connected_joypads().is_empty(): return
	stick = Vector2(Input.get_joy_axis(Input.get_connected_joypads()[0], JOY_AXIS_LEFT_X), Input.get_joy_axis(Input.get_connected_joypads()[0], JOY_AXIS_LEFT_Y))
	if stick.length() > 0.23:
		pointer = (pointer + stick * dt * 422.0).clamp(AREA.position, AREA.end)
		move(pointer)
		using_stick = true

func mark(n: int) -> void :
	var index: = filtered.find(n)
	if index >= 0: select(index)
	using_stick = false
	confirm()

func refresh() -> void :
	planned.clear()
	for i in range(h.nav.vertex, h.nav.points.size(), 2):
		planned.append(project(h.nav.points[i]))
	if h.nav.destination != null: planned.append(project(h.nav.destination))

func place(pos: Vector2) -> void :
	if not AREA.has_point(pos): return
	var point: = to_world(pos)
	host.nav.plot(host.driver.position, point)
	refresh()
	h.hint("Маршрут проложен    /    " + h.distance_text(h.nav.remaining))

func clear() -> void :
	h.nav.clear()
	planned.clear()
	h.hint("Маршрут сброшен")

func confirm() -> void :
	if using_stick and hover < 0:
		place(pointer)
		return
	if using_stick and hover >= 0: select(filtered.find(hover))
	var entry: = markers[selected]
	var goal: Vector3 = entry.p
	if entry.kind in ["race", "lap", "jump"]:
		goal = h.events.approach(entry.key, 95.0).origin
	h.nav.plot(host.driver.position, goal, entry.name)
	refresh()
	h.hint(entry.name + "    /    " + h.distance_text(h.nav.remaining))

func travel() -> void :
	var item: = markers[selected]
	var key: String = item.key
	if item.kind == "barn":
		host.relocate(h.atlas.closest_pose(item.p))
	elif item.kind == "photo": host.relocate(h.events.entrances[key].frame.translated_local(Vector3(1.74, 0.11, 0.0)))
	elif item.kind == "relic": host.relocate(h.events.approach(key, 14.0))
	elif item.e:
		if host.driver.disabled: host.repair()
		host.jump_to(key)
	else: host.jump_to(key)
	host.nav.clear()
	h.call("change", "drive")

func stage_photo() -> void :
	if h.page != SCENIC: return
	if using_stick and hover >= 0: select(filtered.find(hover))
	var key: String = markers[selected].key
	if not SIGHTS.has(key) or not RoadAtlas.DISTRICTS.has(key): return
	var spec: Array = SIGHTS[key]
	host.weather.set_hour(spec[0])
	host.weather.change_weather(spec[1])
	host.traffic.current_hour = host.weather.hour
	host.traffic.night = host.weather.dark
	host.traffic.wet = host.weather.water
	host.jump_to(key, true)
	host.nav.clear()
	h.call("compose", key)

func completed(m: Dictionary) -> bool:
	return h.user.photos.has(m.key) or h.user.collected.has(m.key) or h.user.best.has(m.key)

func draw() -> void :
	h.backdrop(Color("081726fa"))
	h.draw_texture_rect(Sheet.MARK, Rect2(51, 32, 53, 53), false)
	h.txt(119, 46, "LINEFALL   /   АТЛАС", 21, Sheet.LIME, Sheet.SLANT)
	h.txt(119, 75, ("4 × 4 КМ     /     %.2f КМ ДОРОГ" % (h.atlas.total * 0.001)).replace(".", ","), 15, Sheet.PALE, Sheet.BLACK)
	h.txt(397, 55, "ЖЕТОНЫ %d/8    ФОТО %d/4    ЗОЛОТО %d/24" % [h.events.tokens(), h.user.photos.size(), h.events.golds], 15, Sheet.ICE, Sheet.BLACK, 326, Sheet.RIGHT)
	h.tab_strip(PAGES, 50, 115, 676, h.page)
	var m: = markers[selected]
	var c: Color = m.color
	var e: EventSpec = m.e
	var scenic: = h.page == SCENIC
	var wide: = 427 if scenic else 652
	if scenic:
		var frame: = Rect2(493, 172, 224, 126)
		var clip: = Rect2(512 * (h.cursor % 2), 288 * floori(h.cursor / 2.0), 512, 288)
		var active: = h.hot(frame, "stage_photo")
		h.draw_rect(frame.grow(2.0), Sheet.LIME if active else Sheet.PANEL)
		h.draw_texture_rect_region(PREVIEWS, frame, clip)
	h.txt(51, 201, m.name.to_upper(), 36, Sheet.FG, Sheet.SLANT, wide)
	var dist: float = host.driver.position.distance_to(m.p)
	var subtitle: String = RoadEvents.TYPES.get(m.kind, "Место")
	h.txt(52, 245, subtitle + "    ·    " + h.distance_text(dist) + " по прямой", 18, c, Sheet.BLACK, wide)
	var hint: String = h.atlas.drives[RoadAtlas.destinations[m.key][1]].title if m.kind == "poi" else ""
	if h.page == SCENIC:
		var recipe: Array = SIGHTS[m.key]
		var minutes: = floori(float(recipe[0]) * 60.0)
		hint = "%s     ·     %02d:%02d     ·     %s" % [hint, floori(minutes / 60.0), minutes % 60, recipe[2]]
	if e:
		if e.kind == "photo": hint = "Снимок готов" if completed(m) else "Сфотографируйте вид рядом с точкой"
		elif e.kind == "relic": hint = "Жетон найден" if completed(m) else "Съедьте с дороги к вращающемуся знаку"
		elif e.kind == "barn": hint = "Кортеза открыта" if completed(m) else "Обыщите окрестности отмеченного участка"
		else:
			var best: String = h.events.format_score(e, h.user.best[e.key]) if h.user.best.has(e.key) else "—"
			hint = "Золото    " + h.events.format_score(e, e.gold) + "       Рекорд    " + best
			if e.length > 0: hint += "      " + h.distance_text(e.length)
	h.txt(52, 281, hint, 18, Sheet.PALE, Sheet.BOLD, wide if scenic else 671)
	for n in range(first, mini(first + 7, filtered.size())):
		var index: = filtered[n]
		var row: = markers[index]
		var y: = 316 + (n - first) * 49.0
		var over: = h.hot(Rect2(50, y, 667, 45), "option", n)
		var on: = index == selected
		h.cut(50, y, 667, 45, Sheet.LIME if on else (Color("305061") if over else Sheet.PANEL), 8.0)
		if scenic:
			h.circle(Vector2(76, y + 22), 14.0, Sheet.INK if on else row.color)
			h.txt(63, y + 22, str(n + 1), 14, Sheet.LIME if on else Sheet.DEEP, Sheet.BLACK, 26, Sheet.CENTER)
		else:
			h.diamond(Vector2(76, y + 22), 13.0, Sheet.INK if on else row.color)
			h.txt(68, y + 21, G[row.kind], 14, row.color if on else Sheet.DEEP, Sheet.BLACK, 16, Sheet.CENTER)
		h.txt(105, y + 21, row.name, 19, Sheet.DEEP if on else Sheet.FG, Sheet.BOLD, 314)
		var kind: String = RoadEvents.TYPES.get(row.kind, RoadAtlas.REGIONS[RoadAtlas.region(row.p)])
		if h.page == SCENIC: kind = SIGHTS[row.key][2]
		h.txt(424, y + 22, kind, 16, Sheet.INK if on else Sheet.ASH, Sheet.BOLD, 218, Sheet.RIGHT)
		if completed(row): h.circle(Vector2(686, y + 22), 5.3, Sheet.INK if on else Sheet.LIME)
	h.fill(725, 316, 3, 339, Sheet.HAZE)
	h.fill(725, 316 + 339.0 * first / filtered.size(), 3, 339.0 * minf(7.0, filtered.size()) / filtered.size(), c)
	if h.page == SCENIC:
		h.button(50, 681, 165, 51, "МАРШРУТ", "confirm")
		h.button(225, 681, 224, 51, "ПЕРЕМЕСТИТЬСЯ", "travel")
		h.button(459, 681, 257, 51, "СВЕТ И КАДР", "stage_photo", -1, true)
	else:
		h.button(50, 681, 320, 51, "ПОСТРОИТЬ МАРШРУТ", "confirm", -1, true)
		h.button(385, 681, 331, 51, "ПЕРЕМЕСТИТЬСЯ", "travel")
	if h.page == SCENIC:
		h.txt(52, 769, "«Свет и кадр» меняет время и погоду и открывает фоторежим", 17, Sheet.PALE, Sheet.BOLD, 672)
	elif h.nav.destination != null:
		h.txt(52, 769, "GPS    /    " + h.nav.name_hint + "    ·    " + h.distance_text(h.nav.remaining), 18, Sheet.AQUA, Sheet.BOLD, 657)
	else:
		h.txt(52, 769, "Щёлкните по дороге, чтобы задать свою цель", 17, Sheet.ASH, Sheet.BOLD, 657)
	draw_map()
	var keys: = [["Q E", "Вкладки"], ["↑ ↓", "Выбор"], ["ENTER", "GPS", "confirm"], ["T", "Перенос", "travel"], ["X", "Очистить", "clear"], ["ESC", "Вернуться", "back"]]
	if h.page == SCENIC: keys.insert(4, ["R3" if h.has_pad else "ПРОБЕЛ", "Свет и кадр", "stage_photo"])
	h.footer(keys)

func draw_map() -> void :
	h.draw_texture_rect(PAPER, AREA, false)
	for i in 7:
		var pos: = AREA.position + Vector2.ONE * ((i + 1) * AREA.size.x / 8.0)
		h.line(Vector2(pos.x, AREA.position.y), Vector2(pos.x, AREA.end.y), Color("c4fffc1f"), 1.0)
		h.line(Vector2(AREA.position.x, pos.y), Vector2(AREA.end.x, pos.y), Color("c4fffc1f"), 1.0)
	var names: Array = [[Vector2(957, 174), "БЕЛЫЕ ВЕРШИНЫ"], [Vector2(981, 641), "МЕДНЫЙ КАНЬОН"], [Vector2(1217, 459), "ЯНТАРНАЯ ДОЛИНА"], [Vector2(1407, 277), "ЛАЗУРНЫЙ БЕРЕГ"]]
	for j in projected.size():
		var r: = h.atlas.drives[j]
		var ink: = Color("c6d7d8") if r.kind == 0 else Color("ffac74")
		var width: = 3.8 if r.width > 8.5 else (2.6 if r.kind == 0 else 2.0)
		h.draw_polyline(projected[j], Color("071626bf"), width + 2.5, true)
		h.draw_polyline(projected[j], ink, width, true)
	if h.atlas.scenic.has("crash"):
		var a: = project(h.atlas.roads[0].at(18800.0).origin)
		var b: = project(h.atlas.scenic.crash.origin)
		var c: = project(host.places.test_wall.origin)
		h.line(a, b, Sheet.PEEL, 2.7)
		h.line(b, c, Sheet.PEEL, 3.9)
		h.diamond(c, 5.6, Sheet.PEEL)
	if selected_way.size() > 1:
		h.draw_polyline(selected_way, markers[selected].color, 5.1, true)
	if planned.size() > 1:
		h.draw_polyline(planned, Sheet.AQUA, 5.7, true)
	for row: Array in names:
		h.txt(row[0].x - 104, row[0].y, row[1], 16, Color("e2f2f9df"), Sheet.BLACK, 208, Sheet.CENTER, true)
	if h.page == SCENIC:
		for id in filtered:
			var spot: = markers[id]
			var label: = marker_position(spot)
			var tone: = Sheet.LIME if selected == id else Sheet.ICE
			h.line(spot.xy, label, Sheet.DEEP, 5.0)
			h.line(spot.xy, label, tone, 1.8)
			h.circle(spot.xy, 5.6, Sheet.DEEP)
			h.circle(spot.xy, 3.8, tone)
	for id in filtered:
		var m: = markers[id]
		var p: = marker_position(m)
		var col: Color = m.color
		if h.page == SCENIC:
			var n: = filtered.find(id)
			h.circle(p, 17.0, Sheet.DEEP)
			h.circle(p, 14.4, Sheet.LIME if selected == id else col)
			h.txt(p.x - 14, p.y, str(n + 1), 15, Sheet.INK, Sheet.BLACK, 28, Sheet.CENTER)
			h.hot(Rect2(p - Vector2.ONE * 17, Vector2.ONE * 34), "option", n)
			continue
		if m.kind == "barn":
			h.circle(p, 34.0, Color(col, 0.32))
			h.ring(p, 34.0, col, 1.5)
		h.diamond(p, 14.0, Sheet.DEEP)
		h.diamond(p, 11.7, col if not completed(m) else Sheet.DEEP)
		h.txt(p.x - 8, p.y, G[m.kind], 13, Sheet.INK if not completed(m) else col, Sheet.BLACK, 16, Sheet.CENTER)
		h.hot(Rect2(p - Vector2.ONE * 14, Vector2.ONE * 28), "marker", id)
	var car: = host.driver
	var player: = project(car.position)
	var angle: = atan2( - car.basis.z.x, car.basis.z.z)
	h.arrow(player, angle, 14.8, Sheet.DEEP)
	h.arrow(player, angle, 11.1, Sheet.LIME)
	if h.nav.destination != null:
		var p: = project(h.nav.destination)
		h.circle(p, 8.0, Sheet.INK)
		h.circle(p, 6.0, Sheet.AQUA)
	var picked: = markers[selected]
	h.ring(marker_position(picked), 20.0 + 2.0 * sin(time * 4.3), Sheet.LIME, 3.0)
	if hover >= 0:
		var active: = markers[hover]
		var p: = marker_position(active)
		var x: = clampf(p.x - 110, AREA.position.x, AREA.end.x - 220)
		var y: = maxf(37.0, p.y - 58)
		h.cut(x, y, 220, 36, Sheet.INK, 7.0)
		h.txt(x + 9, y + 17, active.name, 16, active.color, Sheet.BOLD, 202, Sheet.CENTER)
	h.txt(794, 58, "N", 17, Sheet.FG, Sheet.BLACK, 27, Sheet.CENTER, true)
	h.arrow(Vector2(807, 85), 0.0, 9.0, Sheet.FG)
	h.fill(1352, 759, 95, 3, Sheet.FG)
	h.txt(1458, 758, "500 м", 14, Sheet.FG, Sheet.BLACK, 59)
	h.draw_rect(AREA, Sheet.HAZE, false, 2.0)
	if using_stick:
		h.ring(pointer, 12.0, Sheet.FG, 1.6)
		h.circle(pointer, 3.0, Sheet.FG)
