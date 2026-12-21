class_name Instruments
extends "res://scripts/ui/sheet.gd"

const MAP_POS: = Vector2(157, 738)
const MAP_R: = 113.0
const MAP_ORIGIN: = MAP_POS + Vector2(0, 26)
const KINDS: = ["trap", "speed", "drift", "jump", "race", "lap", "relic", "photo", "barn"]
const GLYPHS: Dictionary = {"trap": "V", "speed": "»", "drift": "D", "jump": "J", "race": "R", "lap": "T", "relic": "+", "photo": "P", "barn": "?"}
const LANDSCAPES: Texture2D = preload("res://art/destinations.png")
var visited_sights: = false
var mini_basis: = Transform2D.IDENTITY
var map_dist: = 288.0
var mini_timer: = 0.0
var mini_chunks: Array[Vector3i] = []
var minimap_points: = PackedVector2Array()
var left_zone: = 0.0
var damage_flash: = 0.0
var saved_damage: = 0.0
var started_drift: = false
var speed_ratio: = 0.0

func ui_step(dt: float) -> void :
	elapsed += dt
	menu_lock = maxf(0.0, menu_lock - dt)
	feedback_t = maxf(0.0, feedback_t - dt)
	sample_t -= dt
	if sample_t <= 0:
		telemetry_summary()
		sample_t = 0.275
	if mode == "drive":
		message_t = maxf(0.0, message_t - dt)
		hint_time = maxf(0.0, hint_time - dt)
		if host.driver.speed > 2.4: visited_sights = true
		if host.driver.damage > saved_damage: damage_flash = 0.46
		saved_damage = host.driver.damage
		damage_flash = maxf(0.0, damage_flash - dt)
		mini_timer -= dt
		map_dist = lerpf(map_dist, clampf(217.0 + host.driver.speed * 2.98, 217, 496.0), 1.0 - exp( - dt * 1.84))
		speed_ratio = lerpf(speed_ratio, host.driver.rpm / host.driver.spec.redline, 1.0 - exp( - dt * 12.0))
	queue_redraw()

func _map_pos() -> Vector2:
	return Vector2(118, 200) if host and host.touch_ui else MAP_POS

func _map_r() -> float:
	return 76.0 if host and host.touch_ui else MAP_R

func _map_origin() -> Vector2:
	return (_map_pos() + Vector2(0, 17)) if host and host.touch_ui else MAP_ORIGIN

func draw_hud() -> void :
	if not show_ui: return
	var car: = host.driver
	if damage_flash > 0:
		backdrop(Color(1.0, 0.091, 0.022, damage_flash * 0.36))
	location_plate()
	if host.places.on_course(car.position): test_strip(car)
	elif events.can_retry() and not host.tape.running and not host.touch_ui:
		var gate: = events.retry_gate
		var verb: String = "Повторить прыжок" if gate.spec.kind == "jump" else "Вернуться на старт"
		var fade: = minf(1.0, events.retry_time * 2.0)
		rounded(635, 801, 330, 48, Color("071524da") * Color(1.0, 1.0, 1.0, fade), 8.0)
		txt(641, 824, "T     " + verb, 19, Color(events.tint(gate.spec), fade), BLACK, 318, CENTER)
	if user.prefs.speed: cluster(car)
	mini_map(car)
	if user.prefs.telemetry:
		telemetry(car)
	elif not host.touch_ui and hint_time > 0 and car.speed < 13.0 and not car.disabled and not message_t and not host.places.on_course(car.position):
		driving_help()
	if host.tape.running:
		slant(604, 48, 392, 62, LIME)
		txt(615, 78, "<<   ПЕРЕМОТКА     %.1f с" % host.tape.remaining, 25, INK, SLANT, 370, CENTER)
	elif car.disabled:
		slant(493, 90, 614, 61, PEEL)
		txt(520, 118, "МАШИНА РАЗБИТА", 36, DEEP, SLANT, 555, CENTER)
		slant(503, 150, 594, 47, GLASS)
		txt(515, 173, "F   ремонт      R   на дорогу      Z   перемотка", 19, FG, BOLD, 565, CENTER)
	elif message_t > 0:
		var slide: = 1.0 - minf(1.0, minf(message_t, note_span - message_t) * 6.0)
		var width: = clampf(maxf(SLANT.get_string_size(message_text, LEFT, -1, 26).x + 88, BOLD.get_string_size(message_sub, LEFT, -1, 20).x + 72.0), 365.0, 674.0)
		var x: = 800.0 - width * 0.5
		var y: = (24.0 if host.touch_ui else 42.0) - slide * slide * 144
		slant(x, y, width, 48, message_tint, 11.0)
		txt(x + 20, y + 23, message_text, 26, INK, SLANT, width - 40, CENTER)
		if not message_sub.is_empty():
			slant(x - 10, y + 48, width, 41, GLASS, 9)
			txt(x + 9, y + 68, message_sub, 20, FG, BOLD, width - 38, CENTER)
	elif car.basis.y.y < 0.18 or (car.air_time > 3.0):
		slant(614, 49, 372, 51, GLASS)
		txt(629, 74, "R   ВЕРНУТЬ НА ДОРОГУ", 21, LIME, BOLD, 342, CENTER)
	draw_activities(car)
	if nav.destination != null and not events.active:
		draw_route(car)
	if user.prefs.show_fps:
		var eff_pct: = roundi(host.effective_scale() * 100.0)
		var state_tag: = "ECO" if host.eco_active else "OK"
		var pill_ink: = Color("5fe8e1") if host.eco_active else (LIME if Engine.get_frames_per_second() >= 28 else PEEL)
		if host.touch_ui:
			slant(34, 300 if nav.destination == null else 366, 286, 30, GLASS, 6.0)
			txt(46, (300 if nav.destination == null else 366) + 15, "%s · %d%% · %s" % [fps_text, eff_pct, state_tag], 14, pill_ink, BLACK, 264, LEFT)
		else:
			slant(1310, 105, 251, 33, GLASS)
			txt(1320, 121, "%s · %d%% · %s" % [fps_text, eff_pct, state_tag], 15, pill_ink, BLACK, 231, RIGHT)
	if host.unsaved:
		txt(562, 850, "Профиль не сохранён", 20, PEEL, BOLD, 476, CENTER, true)

func location_plate() -> void :
	var road: String = atlas.drives[host.road_id].title if host.road_id >= 0 else "Вне дорог"
	if host.places.on_course(host.driver.position): road = "Полигон удара"
	var name: = RoadAtlas.REGIONS[host.region] as String
	rounded(34, 30, 328, 75, Color("081727ce"), 11.0)
	draw_texture_rect(MARK, Rect2(43, 38, 59, 59), false)
	txt(115, 53, name.to_upper(), 20, FG, SLANT, 225)
	txt(115, 80, road, 17, ICE, BOLD, 225)
	if host.touch_ui:
		rounded(1214, 30, 352, 67, Color("081727ce"), 11.0)
		rounded(1224, 36, 108, 32, Color("1a3347"), 6.0)
		txt(1224, 52, "ГАРАЖ", 15, LIME, BLACK, 108, CENTER)
		rounded(1339, 36, 104, 32, Color("1a3347"), 6.0)
		txt(1339, 52, "КАРТА", 15, ICE, BLACK, 104, CENTER)
		rounded(1450, 36, 106, 32, Color("1a3347"), 6.0)
		txt(1450, 52, "КОНСОЛЬ", 14, FG, BLACK, 106, CENTER)
	else:
		rounded(1209, 30, 357, 67, Color("081727ce"), 11.0)
		tag(1224, 50, "TAB", "Гараж", 46, 16)
		tag(1341, 50, "M", "Карта", 29, 16)
		tag(1441, 50, "~", "Консоль", 26, 16)
	txt(1226, 78, weather.clock_text() + "    /    " + weather.local_title(), 16, FG, BLACK, 188)
	txt(1422, 78, "%d CR" % user.credits, 16, LIME, BLACK, 129, RIGHT)
	hot(Rect2(1218, 31, 113, 38), "garage")
	hot(Rect2(1335, 31, 94, 38), "map")
	hot(Rect2(1435, 31, 125, 38), "console")

func views_tip(fade: float) -> void :


	if visited_sights or events.active or events.jump or events.can_retry(): return
	if nav.destination != null or host.tape.running or not host.hud.mapview: return
	var opacity: = fade * (1.0 - smoothstep(0.41, 2.4, host.driver.speed))
	if opacity < 0.015: return
	var panel: = Rect2(34, 114, 328, 67)
	var hovered: = opacity > 0.65 and hot(panel, "open_sights")
	var accent: = LIME if hovered else ICE
	rounded(34, 114, 328, 67, Color(GLASS, GLASS.a * opacity), 10.0)
	draw_texture_rect_region(LANDSCAPES, Rect2(43, 123, 87, 49), Rect2(0, 0, 512, 288), Color(1.0, 1.0, 1.0, opacity))
	txt(143, 135, "ПОБЕРЕЖЬЕ И ГОРОД", 17, Color(FG, opacity), SLANT, 212)
	var route: = "Карта   /   LB   /   Виды" if has_pad else "M   затем   Q     /     Виды"
	if hovered: route = "Открыть виды на карте"
	txt(143, 159, route, 16, Color(accent, opacity), BOLD, 210)

func driving_help() -> void :
	var a: = clampf(hint_time, 0.0, 1.0)
	views_tip(a)
	rounded(445, 817, 710, 51, Color(GLASS, GLASS.a * a), 8.0)
	if has_pad:
		txt(466, 842, "RT    Газ      LT    Тормоз      A    Ручник     RB    Камера     START    Меню", 17, Color(FG, a), BOLD, 667, CENTER)
	else:
		txt(462, 842, "WASD    Ехать      ПРОБЕЛ    Ручник      C    Камера      F2    Тесты      ESC    Меню", 17, Color(FG, a), BOLD, 676, CENTER)

func cluster(car: DriveCar) -> void :
	var compact: = host != null and host.touch_ui
	if compact:
		var s: = unit * 0.72
		draw_set_transform(margin + Vector2(800.0 - 142.5 * 0.72, 886.0 - 209.0 * 0.72) * unit, 0.0, Vector2.ONE * s)
	var speed: = 0 if car.speed < 0.48 or (absf(car.forward_speed) < 0.4 and absf(car.lateral_speed) < 0.4 and car.speed < 2.0) else roundi(car.speed * (2.236936 if user.prefs.imperial else 3.6))
	var gear: = "R" if car.gear < 0 else str(car.gear)
	var x: = 0.0 if compact else 1280.0
	var y: = 0.0 if compact else 655.0
	var full: = 1.0 - car.damage
	var health: = LIME if full > 0.61 else (Color("ffbd5b") if full > 0.29 else PEEL)
	cut(x, y + 24, 285, 185, Color("081625db"), 22.0)
	slant(x + 3, y, 145, 33, LIME, 7)
	txt(x + 11, y + 15, car.spec.model.to_upper(), 19, DEEP, SLANT, 121, CENTER)
	slant(x + 145, y, 75, 33, Color("f0f6fa"), 7.0)
	txt(x + 151, y + 16, car.spec.rank, 16, DEEP, SLANT, 62, CENTER)
	slant(x + 216, y, 69, 33, Color("153447f5"), 7.0)
	txt(x + 223, y + 16, car.spec.drive, 16, FG, BLACK, 54, CENTER)
	var rpm: = clampf(speed_ratio, 0.0, 1.0) if not car.disabled else 0.0
	for j in 27:
		var live: = float(j) / 27.0 < rpm
		var red: = j > 22
		var c: = (PEEL if red else (FG if j < 18 else LIME)) if live else (Color("883d32") if red else Color("394e5d"))
		slant(x + 15.0 + float(j) * 9.33, y + 45.0, 10.5, 12.0, c, 3.0)
	var shift: = speed_ratio > 0.904
	var center: = Vector2(x + 47, y + 108)
	var gear_ink: = PEEL if shift else LIME
	ring(center, 31, gear_ink, 3.0)
	txt(x + 18, y + 107, gear, 39, gear_ink, SLANT, 57, CENTER)
	txt(x + 13, y + 155, "AT" if user.assists.auto else "MT", 14, FG, BLACK, 66, CENTER)
	txt(x + 79, y + 99, "%03d" % speed, 83, FG, SLANT, 156, RIGHT)
	txt(x + 211, y + 128, "MPH" if user.prefs.imperial else "КМ/Ч", 15, PALE, BLACK, 59, RIGHT)
	txt(x + 88, y + 155, Catalog.surfaces[car.surface].title, 16, Color(SURF_COLORS[car.surface]), BOLD, 174)
	fill(x + 16, y + 173, 249, 1, HAZE)
	txt(x + 16, y + 188, "КУЗОВ", 13, health, BLACK, 54)
	for j in 16:
		slant(x + 78 + j * 8.5, y + 184, 8.0, 9.0, health if full > float(j) / 16.0 else Color("394856"), 1.8)
	txt(x + 216, y + 188, "%d%%" % roundi(full * 100), 15, FG, BLACK, 46, RIGHT)
	var nitro_col: = Color("52e7e8") if not car.boosting else LIME
	fill(x + 16, y + 201, 249, 5, Color("203444"))
	fill(x + 16, y + 201, 249 * clampf(car.nitro, 0.0, 1.0), 5, nitro_col)
	var labels: = ["ABS", "TCS", "ESC"]
	for j in 3:
		if not user.assists[labels[j].to_lower()]: continue
		var lit: = (car.assist_active & (1 << j)) != 0
		var xx: = x + 125 + j * 54.0
		slant(xx, y - 29, 55, 25, LIME if lit else GLASS, 4.0)
		txt(xx + 4, y - 17, labels[j], 13, INK if lit else FG, BLACK, 45, CENTER)
	if car.damage > 0.012:
		var count: = car.shell.lost.size()
		if user.prefs.telemetry:
			slant(x - 1, y - 68, 287, 33, Color("632c24e5"))
			txt(x + 9, y - 52, "F   Ремонт     /     Потеряно деталей  %d" % count, 15, FG, BOLD, 265, CENTER)
		elif not host.touch_ui: damage_readout(car, x, y - 147.0)
		else:
			slant(x + 1, y - 66, 283, 32, Color("632c24e5"))
			txt(x + 9, y - 50, "Удар · потеряно деталей: %d" % count, 15, FG, BOLD, 265, CENTER)
	if compact:
		draw_set_transform(margin, 0.0, Vector2.ONE * unit)

func test_strip(car: DriveCar) -> void :
	var at: = host.places.test_wall.affine_inverse() * car.position
	var d: = maxf(0.0, at.z - 1.462 - car.spec.size.z * 0.483)
	var after: = car.damage > 0.01 and d < 35.0
	var msg: String
	if after: msg = "T     Ещё раз           F     Ремонт           R     На дорогу"
	elif car.speed < 4.0: msg = "W    Разгон        /        %d м до стены        /        T    Сначала" % roundi(d)
	else: msg = "%d м до стены        /        T    Повтор" % roundi(d)
	if host.touch_ui:
		if after: msg = "Повтор (↺)   ·   Ремонт (РЕМ)"
		elif car.speed < 4.0: msg = "%d м до стены   ·   Жмите ГАЗ" % roundi(d)
		else: msg = "%d м до стены" % roundi(d)
		rounded(580, 178, 440, 42, Color("071524da"), 8.0)
		txt(590, 199, msg, 18, Color("ffcd5e"), BLACK, 420, CENTER)
	else:
		rounded(489, 799, 622, 51, Color("071524da"), 8.0)
		txt(502, 824, msg, 19, Color("ffcd5e"), BLACK, 596, CENTER)

func body_color(car: DriveCar, key: String, local: Vector3) -> Color:
	if car.shell.lost.has(key): return Color("ff5433")
	var wear: = 0.0
	for b in car.shell.bends:
		wear = maxf(wear, clampf((1.0 - (local * car.spec.size).distance_to(b.p) / b.r) * b.d * 4.6, 0.0, 1.0))
	return Color("748f9d").lerp(Color("ffd558"), smoothstep(0.0, 0.285, wear)).lerp(PEEL, smoothstep(0.31, 1.0, wear))

func damage_readout(car: DriveCar, x: float, y: float) -> void :
	var count: = car.shell.lost.size()
	cut(x, y, 285, 111, Color("091826ec"), 14)
	var shell: = car.shell
	var p: = x + 45
	var q: = y + 55
	rounded(p - 14, q - 43, 28.0, 6.0, body_color(car, "Bumper_F", Vector3(0, 0.32, - 0.489)), 3.0)
	rounded(p - 14, q - 34, 28.0, 15.0, body_color(car, "Hood", Vector3(0, 0.59, - 0.365)), 3.0)
	rounded(p - 14, q - 16, 28.0, 7.0, body_color(car, "Glass_F", Vector3(0, 0.81, - 0.187)), 2.0)
	rounded(p - 14, q - 6, 28.0, 20.0, body_color(car, "Roof", Vector3(0, 1.0, 0)), 3.0)
	rounded(p - 14, q + 17, 28.0, 7.0, body_color(car, "Glass_Back", Vector3(0, 0.81, 0.185)), 2.0)
	rounded(p - 14, q + 27, 28.0, 8.0, body_color(car, "Hatch", Vector3(0, 0.63, 0.378)), 2.0)
	rounded(p - 14, q + 38, 28.0, 6.0, body_color(car, "Bumper_R", Vector3(0, 0.39, 0.475)), 3.0)
	for side: int in [-1, 1]:
		var suffix: String = "L" if side == -1 else "R"
		var sx: = p + side * 20.0 - 3.0
		rounded(sx, q - 14.0, 6.0, 31.0, body_color(car, "Door_" + suffix, Vector3(side * 0.481, 0.41, 0.0)), 2.0)
		for signum: int in [-1, 1]:
			var pos: = q + signum * 27.0
			var tag: = ("R" if signum == 1 else "F") + suffix
			var pt: = Vector3(side * 0.461, 0.384, signum * 0.361)
			rounded(sx, pos - 7.0, 6.0, 15.0, body_color(car, "Panel_" + tag, pt), 2.0)
			rounded(sx + side * 8.0, pos - 7.0, 5.0, 15.0, Color("ff5831") if shell.lost.has("Wheel_" + tag) else ASH, 2.0)
	var hint: = "УДАР   " + speed_text(car.impact_speed * 3.6) if car.impact_speed > 0.0 else "ПОВРЕЖДЕНИЯ"
	txt(x + 89, y + 23, hint, 18, PEEL, BLACK, 184)
	txt(x + 89, y + 52, "Потеряно деталей   %d" % count, 16, FG, BOLD, 184)
	tag(x + 89, y + 82, "F", "Ремонт", 28.0, 16, LIME)

func cache_mini(pos: Vector3) -> void :
	mini_chunks.clear()
	for j in atlas.drives.size():
		var r: = atlas.drives[j]
		var buffer: = map_dist + 238.0
		for k in range(0, r.num - 1, 36):
			if r.points[k].distance_squared_to(pos) > buffer * buffer: continue
			mini_chunks.append(Vector3i(j, k, mini(k + 36, r.num - 1)))
	mini_timer = 0.518

func mini_point(point: Vector3) -> Vector2:
	return mini_basis * Vector2(point.x, point.z)

func clip_line(a: Vector2, b: Vector2, ink: Color, thick: float) -> void :
	var mp: = _map_pos()
	var mr: = _map_r()
	var aa: = a - mp
	var bb: = b - mp
	var v: = bb - aa
	var vv: = v.length_squared()
	if vv < 0.0003: return
	var radius: = mr * mr
	if aa.length_squared() > radius or bb.length_squared() > radius:
		var t: = - aa.dot(v) / vv
		var left: = radius - (aa + t * v).length_squared()
		if left <= 0: return
		var width: = sqrt(left / vv)
		if t + width <= 0 or t - width >= 1: return
		b = a + v * minf(1.0, t + width)
		a = a + v * maxf(0.0, t - width)
	draw_line(a, b, ink, thick, true)

func mini_map(car: DriveCar) -> void :
	var mp: = _map_pos()
	var mr: = _map_r()
	var mo: = _map_origin()
	var point: = car.position
	var yaw: = - atan2( - car.basis.z.x, car.basis.z.z)
	var zoom: = mr / map_dist
	mini_basis = Transform2D(yaw, Vector2.ZERO).scaled(Vector2.ONE * zoom)
	mini_basis.origin = mo - mini_basis * Vector2(point.x, point.z)
	if mini_timer <= 0.0: cache_mini(point)
	circle(mp + Vector2(1, 3), mr + 6, Color("09162277"))
	circle(mp, mr + 2, Color("0a1c2cdf"))
	ring(mp, mr + 3, Color("faffff9a"), 2.5)
	for k in 8:
		var n: = Vector2.UP.rotated(yaw + k * PI * 0.25)
		if k == 0:
			circle(mp + n * (mr + 1), 11 if host.touch_ui else 12, Color("f2f8fc"))
			var p: = mp + n * (mr + 1)
			txt(p.x - 10, p.y, "N", 13 if host.touch_ui else 14, INK, BLACK, 20, CENTER)
		else: line(mp + n * (mr - 7), mp + n * (mr - 1), HAZE, 2.0)
	if atlas.scenic.has("crash"):
		var end: = mini_point(host.places.test_wall.origin)
		var start: = mini_point(atlas.roads[0].at(18800.0).origin)
		var turn: = mini_point(atlas.scenic.crash.origin)
		clip_line(start, turn, Color("f7b851"), 3.1)
		clip_line(turn, end, Color("f7b851"), 5.4)
		if end.distance_to(mp) < mr - 10.0:
			diamond(end, 8.0, PEEL)
			txt(end.x - 7, end.y, "X", 10, DEEP, BLACK, 14, CENTER)
	for section in mini_chunks:
		var road: = atlas.drives[section.x]
		var col: = Color("e2e8eb") if road.kind == 0 else Color("e9b078")
		var thick: = 4.6 if road.width > 8.0 else (3.3 if road.kind == 0 else 2.2)
		var prev: = mini_point(road.points[section.y])
		for j in range(section.y + 3, section.z + 3, 3):
			var after: = mini_point(road.points[mini(j, section.z)])
			clip_line(prev, after, col, thick)
			prev = after
	var route: = events.track if events.active else nav.points
	if not route.is_empty():
		var begin: = 0 if events.active else nav.vertex
		for i in range(begin, mini(begin + 115, route.size() - 1)):
			clip_line(mini_point(route[i]), mini_point(route[i + 1]), AQUA, 6.0)
	for c in host.traffic.pool:
		if c.running:
			var p: = mini_point(c.position)
			if p.distance_squared_to(mp) < (mr - 4.0) * (mr - 4.0):
				circle(p, 3.7, DEEP)
				circle(p, 2.37, Color("ffa967") if not c.crashed else PEEL)
	for g in events.gates:
		if user.collected.has(g.spec.key) or user.photos.has(g.spec.key) or g.spec.kind == "barn": continue
		var p: = mini_point(g.frame.origin)
		if p.distance_to(mp) > mr - 8.0: continue
		diamond(p, 11.0, DEEP)
		diamond(p, 9.0, events.tint(g.spec))
		txt(p.x - 6, p.y, GLYPHS[g.spec.kind], 10, INK, BLACK, 12, CENTER)
	if nav.destination != null:
		var delta: = mini_point(nav.destination) - mp
		var p: = mp + delta.limit_length(mr - 6.0)
		circle(p, 8.0, INK)
		circle(p, 5.5, AQUA)
	arrow(mo, 0.0, 12.0 if host.touch_ui else 15.0, INK)
	arrow(mo, 0.0, 9.5 if host.touch_ui else 11.67, LIME)
	hot(Rect2(mp.x - mr - 5.0, mp.y - mr - 5.0, (mr + 5.0) * 2.0, (mr + 5.0) * 2.0), "map")

func draw_route(car: DriveCar) -> void :
	var distance: = distance_text(nav.remaining)
	var left_text: = distance
	var turn: = nav.next_turn
	var wrong: = false
	if nav.vertex + 4 < nav.points.size():
		wrong = (nav.points[nav.vertex + 4] - car.position).normalized().dot( - car.basis.z) < - 0.406
	var ry: = 294.0 if host.touch_ui else 544.0
	var rx: = 34.0 if host.touch_ui else 40.0
	rounded(rx, ry, 258, 64, GLASS)
	if wrong:
		txt(rx + 13, ry + 19, "РАЗВОРОТ", 17, AQUA, BLACK)
	elif turn != 0:
		txt(rx + 13, ry + 19, ("Налево  " if turn < 0 else "Направо  ") + distance_text(nav.turn_in), 17, AQUA, BLACK, 141)
	else: txt(rx + 13, ry + 19, "ПРЯМО", 17, AQUA, BLACK)
	txt(rx + 154, ry + 19, left_text, 17, FG, BLACK, 91, RIGHT)
	txt(rx + 13, ry + 45, nav.name_hint, 16, PALE, BOLD, 226)

func draw_activities(car: DriveCar) -> void :
	var show: = events.active != null or events.jump != null
	if show:
		var e: = events.jump.spec if events.jump else events.active
		var ax: = 216.0 if host.touch_ui else 35.0
		var ay: = 122.0 if host.touch_ui else 126.0
		cut(ax, ay, 329, 121, Color("071a29ea"), 15.0)
		fill(ax, ay, 5, 121, events.tint(e))
		txt(ax + 20, ay + 21, e.title.to_upper(), 18, events.tint(e), BLACK, 293)
		var value: = ""
		var detail: = ""
		if events.jump:
			value = events.format_score(e, events.jump_m)
			detail = "Цель    " + events.format_score(e, e.gold)
		else:
			var remaining: = events.length_m - events.sector
			detail = distance_text(remaining) + "    /    " + str(events.current) + " из " + str(events.checkpoints.size())
			if e.kind == "speed": value = events.format_score(e, 3.6 * events.sector / maxf(events.time, 0.01))
			elif e.kind == "drift": value = events.format_score(e, events.drift) + "    ×%.1f" % events.combo
			elif e.kind == "race": value = RoadEvents.stopwatch(events.time) + "    %d/4" % events.rivals.place
			else: value = RoadEvents.stopwatch(events.time)
			smallbar(ax + 20, ay + 103, 283, events.sector / events.length_m, events.tint(e), 4.0)
			if events.outside > 0.62: detail = "Вернитесь к флагу    %.1f с" % (5.15 - events.outside)
		txt(ax + 20, ay + 52, value, 29, FG, SLANT, 290)
		txt(ax + 20, ay + 85, detail, 16, PEEL if events.outside > 0.62 and not events.jump else PALE, BOLD, 290)
		if events.active:
			var check: = events.checkpoints[events.current]
			var dist: = car.position.distance_to(check.frame.origin)
			if dist > 7 and dist < 245: world_pin(check.frame.origin, "КП " + str(events.current + 1), dist, events.tint(events.active))
	elif events.panorama:
		slant(556, 727, 488, 45, GLASS)
		txt(570, 749, "P   Снимите панораму  ·  " + events.panorama.spec.title, 20, ICE, BLACK, 460, CENTER)
	elif events.near_event and events.near_m < 192 and events.near_m > 6:
		var gate: = events.near_event
		var spec: = gate.spec
		world_pin(gate.frame.origin, RoadEvents.TYPES[spec.kind], events.near_m, events.tint(spec))

func world_pin(p: Vector3, label: String, d: float, ink: Color) -> void :
	if cam.is_position_behind(p): return
	var anchor: = logical(cam.unproject_position(p + Vector3.UP * (4.7 + d * 0.026)))
	if anchor.x < 150 or anchor.x > 1450 or anchor.y > 478: return
	anchor.y = maxf(170.0 if message_t > 0 else 135.0, anchor.y - 21.0)
	var w: = clampf(BLACK.get_string_size(label, LEFT, -1, 16).x + 98, 120.0, 266.0)
	slant(anchor.x - w * 0.5, anchor.y - 16, w, 32, GLASS, 6.0)
	txt(anchor.x - w * 0.5 + 8, anchor.y - 0.5, label, 15, ink, BLACK, w - 77, CENTER)
	txt(anchor.x + w * 0.5 - 71, anchor.y - 0.5, distance_text(d), 15, FG, BOLD, 58, RIGHT)
	line(anchor + Vector2(0, 16), anchor + Vector2(0, 34), ink, 2.0)
	diamond(anchor + Vector2(0, 35), 4.0, ink)

func telemetry(car: DriveCar) -> void :
	var x: = 1238.0
	var y: = 151.0
	var road: = host.road_id
	var line1: = "%.1f   %.1f   %.1f" % [car.position.x, car.position.y, car.position.z]
	var lines: Array = [
		["FPS", fps_text + "    /    " + str(Engine.get_physics_frames() % 100000)], 
		["XYZ", line1], 
		["Скорость", "%.1f км/ч" % [car.speed * 3.6]], 
		["Мотор", "%d об/мин   ·   %s" % [car.rpm, car.spec.drive]], 
		["Скольжение", "%.2f    ·    %.1f°" % [car.slip, rad_to_deg(atan2(absf(car.lateral_speed), absf(car.forward_speed) + 0.1))]], 
		["Сцепление", "%.2f    /    %.2f" % [car.traction, weather.local_grip()]], 
		["Покрытие", Catalog.surfaces[car.surface].title], 
		["Контакт", "%d / 4     ·    %.2f с" % [car.contacts, car.air_time]], 
		["Трафик", "%d     ·    %d вблизи" % [host.traffic.active, host.traffic.nearby]], 
		["Тайлы", "%d    /    %d" % [host.ground.full_mesh.size(), host.ground.waiting.size()]], 
		["Отрисовка", "%d выз.   ·   %d тыс." % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000)]], 
		["Трасса", atlas.drives[road].title if road >= 0 else "Вне сети"], 
	]
	cut(x, y, 327, 332, GLASS, 13.0)
	for i in lines.size():
		var sy: = y + 20 + i * 24.0
		txt(x + 16, sy, lines[i][0], 15, PALE, BOLD, 98)
		txt(x + 110, sy, lines[i][1], 16, FG, BLACK, 199, RIGHT)
	txt(x + 16, y + 309, ms_text, 15, AQUA, BOLD, 291)
