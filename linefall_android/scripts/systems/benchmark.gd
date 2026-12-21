extends Node


const Pilot = preload("res://scripts/systems/road_pilot.gd")
const ROUTES: Array = [
	["Парк и трафик", 1, 1718.0, 16.24, 0, 25.0], 
	["Серпантин", 0, 4848.0, 7.24, 1, 19.0], 
	["Виадук в дождь", 0, 16131.0, 20.5, 2, 21.0], 
	["Магистраль", 1, 3110.0, 13.4, 0, 55.0]
]

const SCENIC_ROUTES: Array = [
	["Морские скалы", 0, 17519.0, 14.4, 1, 16.0], 
	["Пальмовый бульвар", 0, 14694.0, 16.1, 0, 14.0], 
	["Старая площадь", 3, 1138.0, 15.1, 0, 12.0], 
	["Главная улица", 3, 1813.0, 15.6, 0, 14.0], 
	["Дождь у порта", 0, 15209.0, 13.4, 2, 13.0], 
	["Ночной мост", 0, 16111.0, 22.3, 2, 21.0]
]
const AVENUES: Array = [
	["Бульвар на рассвете", 0, 14663.0, 6.97, 0, 9.0], 
	["Ратушная улица", 3, 1116.0, 9.26, 0, 9.0], 
	["Кафе у развилки", 17, 140.0, 8.394, 0, 9.0], 
	["Площадь в дождь", 17, 177.0, 16.22, 2, 9.0], 
	["Торговый квартал", 3, 1785.0, 9.48, 0, 9.0], 
	["Старые лавки в дождь", 0, 15321.0, 13.4, 2, 9.0], 
	["Вечерние витрины", 3, 1776.0, 21.65, 2, 11.0]
]
const HEADLAND_ROUTES: Array = [
	["Спуск к прибою", 15, 334.0, 14.32, 1, 11.0], 
	["На закате", 15, 188.0, 17.54, 0, 13.0], 
	["Северный мыс", 15, 615.0, 14.48, 1, 12.0], 
	["На западном склоне", 15, 968.0, 14.4, 2, 12.0], 
	["Шторм", 15, 303.0, 22.1, 4, 10.0]
]
const TERRAIN_ROUTES: Array = [
	["Сухой каньон", 0, 2061.0, 16.12, 0, 19.0], 
	["Каменный разрез", 10, 970.0, 15.54, 0, 15.0], 
	["Зимний перевал", 11, 462.0, 12.5, 1, 13.0], 
	["Залив", 0, 15605.0, 14.1, 1, 13.0], 
	["Портовые краны", 0, 14817.0, 15.2, 0, 12.0]
]
var measured: = false
var actual: = 0
var scenic: = false
var sample_seconds: = 7.0
var routes: = ROUTES
var host: Linefall
var robot: Pilot
var results: Array[Dictionary] = []
var file: FileAccess
var title: String = ""
var short: = false
var quality: = 1
var aborted: = false
var limit: = 0.0
var ok: = true
var info: Dictionary = {}
const FrameTimes = preload("res://scripts/systems/frame_times.gd")
var timing: FrameTimes

func start(game: Linefall) -> void :
	host = game
	var args: = OS.get_cmdline_user_args()
	short = args.has("--brief")
	scenic = args.has("--scenic")
	if args.has("--headland"): routes = HEADLAND_ROUTES
	elif args.has("--avenues"): routes = AVENUES
	elif scenic: routes = SCENIC_ROUTES
	elif args.has("--terrain"): routes = TERRAIN_ROUTES
	if args.has("--quick"): sample_seconds = 1.6
	if args.has("--low"): quality = 0
	elif args.has("--ultra"): quality = 2
	host.weather.cycle = false
	host.weather.weather_auto = false
	host.weather.set_quality(quality)
	host.profile.prefs.show_fps = true
	host.hud.hint_time = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	probe.call_deferred()

func frame_ready() -> void :
	actual += 1

func _physics_process(_delta: float) -> void :
	if robot != null and not robot.pilot(limit):
		host.driver.accelerator = 0.0
		host.driver.brake_key = 1.0
		ok = false
		robot = null

func report(line: String) -> void :
	print(line)
	if file:
		file.store_line(line)
		file.flush()

func probe() -> void :
	var graphic: = DisplayServer.get_name() != "headless"
	var size: = get_tree().root.size
	var path: = "user://Linefall_benchmark"
	file = FileAccess.open(path + ".txt", FileAccess.WRITE)
	info = {"version": Engine.get_version_info().string, "cpu": OS.get_processor_name(), "gpu": RenderingServer.get_video_adapter_name() if graphic else "headless", "driver": RenderingServer.get_current_rendering_driver_name() if graphic else "headless", "method": RenderingServer.get_current_rendering_method(), "os": OS.get_name(), "resolution": [size.x, size.y], "quality": quality, "traffic": host.traffic.density, "brief": short, "startup_ms": host.startup_ms, "date": Time.get_datetime_string_from_system()}
	report("LINEFALL   /   " + info.date + "   /   " + info.os + "   /   Godot " + info.version)
	report("%s   /   %s" % [info.cpu, info.gpu])
	report("%d x %d   %s   %s   %s   /   %d ms" % [size.x, size.y, info.method, info.driver, ["Лёгкая", "Высокая", "Ультра"][quality], host.startup_ms])
	report("Замер кадра в миллисекундах. Меньше — лучше. Бюджет 60 FPS = 16,67 мс, 30 FPS = 33,33 мс.")
	if short: report("Сокращённая выборка. Используйте полный заезд для оценки производительности.")
	if not graphic: report("Нет графики. Результат не характеризует частоту кадров в игре.")
	if graphic:
		RenderingServer.viewport_set_measure_render_time(host.get_viewport().get_viewport_rid(), true)
		RenderingServer.frame_post_draw.connect(frame_ready)
		measured = true
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var real_size: = get_tree().root.get_texture().get_image().get_size()
		info.resolution = [real_size.x, real_size.y]
		info.render_scale = host.get_viewport().scaling_3d_scale
		report("Буфер %d x %d   /   масштаб %.3f" % [real_size.x, real_size.y, info.render_scale])
	if graphic and OS.get_cmdline_user_args().has("--frame-log"):
		timing = FrameTimes.new()
		timing.attach(host)
	info.scenic = scenic
	info.terrain = routes == TERRAIN_ROUTES
	info.avenues = routes == AVENUES
	info.headland = routes == HEADLAND_ROUTES
	info.seconds_per_route = sample_seconds
	for row: Array in routes:
		if host.quit_handled or aborted: break
		await run_stage(row)
	info.samples = results
	if timing:
		var frame_path: = "user://Linefall_frame_times.json"
		if timing.save(frame_path):
			info.frame_times = frame_path
			report("Время каждого кадра сохранено в " + ProjectSettings.globalize_path(frame_path))
		else: report("Не удалось записать " + frame_path)
	var data: = FileAccess.open(path + ".json", FileAccess.WRITE)
	if data:
		data.store_string(JSON.stringify(info, "  "))
		data.close()
	report("Отчёт сохранён в " + ProjectSettings.globalize_path(path + ".json"))
	if file: file.close()
	host.finish()

func run_stage(row: Array) -> void :
	robot = null
	title = row[0]
	var road: RoadAtlas.Road = host.atlas.drives[row[1]]
	var start: float = row[2]
	limit = row[5]
	var lateral: = road.lane(start)
	var xf: = road.at(start, 1, lateral, 0.073)
	host.weather.set_hour(row[3])
	host.weather.change_weather(row[4])
	host.traffic.current_hour = row[3]
	host.traffic.night = host.weather.dark
	host.driver.repair()
	host.relocate(xf)
	host.driver.teleport(xf, - xf.basis.z * limit)
	host.camera.recenter()
	host.say("ТЕСТ   /   %d ИЗ %d" % [1 + results.size(), routes.size()], title)
	robot = Pilot.new(host.driver, road, start)
	robot.grip = 5.31
	robot.lane_offset = lateral
	ok = true
	var vals: = PackedFloat64Array()
	var draws: = 0.0
	var tris: = 0.0
	var memory: = 0.0
	var physics_ms: = 0.0
	var cpu_ms: = 0.0
	var traffic: = 0
	var start_t: = Time.get_ticks_usec()
	for i in (5 if short else 190):
		await get_tree().process_frame
		if not short and i >= 8 and (Time.get_ticks_usec() - start_t) > (620000 if sample_seconds < 3.0 else 1250000): break
	if timing: timing.start(title)
	var last: = Time.get_ticks_usec()
	start_t = last
	var n: = 0
	var draws_at_start: = actual
	var frames_at_start: = Engine.get_frames_drawn()
	var gpu_ms: = 0.0
	var max_ms: = 0.0
	var sum: = 0.0
	var worst_speed: = INF
	var fastest: = 0.0
	while n < 4800:
		await get_tree().process_frame
		var now: = Time.get_ticks_usec()
		var dt: = (now - last) * 0.001
		if timing: timing.record(host, last, now)
		last = now
		vals.append(dt)
		max_ms = maxf(max_ms, dt)
		sum += dt
		memory = maxf(memory, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
		physics_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		cpu_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		if measured: gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(host.get_viewport().get_viewport_rid())
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		traffic = maxi(traffic, host.traffic.active)
		worst_speed = minf(worst_speed, host.driver.speed * 3.6)
		fastest = maxf(fastest, host.driver.speed * 3.6)
		n += 1
		if short and n >= 16: break
		if not short and now - start_t > sample_seconds * 1000000.0 and n >= 30: break
		if host.quit_handled: return
	robot = null
	if timing: timing.enabled = false
	vals.sort()
	var line: = {"title": title, "valid": ok and host.driver.damage < 0.01, "frames": n, "seconds": snappedf(sum * 0.001, 0.001), "fps": snappedf(n * 1000.0 / maxf(0.001, sum), 0.01), "engine_fps": Engine.get_frames_per_second(), "p50_ms": snappedf(vals[floori(0.5 * n)], 0.001), "p95_ms": snappedf(vals[ceili(0.95 * n) - 1], 0.001), "p99_ms": snappedf(vals[ceili(0.99 * n) - 1], 0.001), "max_ms": snappedf(max_ms, 0.001), "physics_ms": snappedf(physics_ms / n, 0.001), "process_ms": snappedf(cpu_ms / n, 0.001), "draws": roundi(draws / n), "primitives": roundi(tris / n), "ram_static_mib": snappedf(memory, 0.01), "traffic_peak": traffic, "min_kmh": roundi(worst_speed), "max_kmh": roundi(fastest)}
	line.over_60hz = n - vals.bsearch(1000.0 / 60.0, false)
	line.over_30hz = n - vals.bsearch(1000.0 / 30.0, false)
	line.over_100ms = n - vals.bsearch(100.0, false)
	line.drawn = Engine.get_frames_drawn() - frames_at_start
	line.post_draw = actual - draws_at_start
	line.gpu_ms = snappedf(gpu_ms / n, 0.001)
	line.rendered_fps = snappedf(line.post_draw * 1000.0 / maxf(0.001, sum), 0.01)
	results.append(line)
	report("")
	report("STAGE   %s   /   %d кадров   /   %.2f с   /   %d–%d км/ч   /   трафик %d" % [title, n, sum * 0.001, line.min_kmh, line.max_kmh, traffic])
	report("FPS %.2f (Godot %d)    p50 %.2f    p95 %.2f    p99 %.2f    max %.2f ms" % [line.fps, line.engine_fps, line.p50_ms, line.p95_ms, line.p99_ms, max_ms])
	report("Кадры дольше 16,67 мс   %d  ·  дольше 33,33 мс   %d  ·  дольше 100 мс   %d" % [line.over_60hz, line.over_30hz, line.over_100ms])
	var mem: = "   /   статическая память %.1f МиБ" % line.ram_static_mib if memory > 0.0 else ""
	report("Рисование %d   /   примитивы %d   /   физика %.3f мс" % [line.draws, line.primitives, line.physics_ms] + mem)
	if measured: report("Рендер %d, сигналов %d, %.2f кадр/с, GPU основного окна %.3f мс" % [line.drawn, line.post_draw, line.rendered_fps, line.gpu_ms])
	if not line.valid: report("Есть отклонение от маршрута или повреждение. Заезд может быть несопоставим с остальными.")
