extends Node


var game: Linefall
var ran: = 0
var failures: = 0
var graphics: = false
var captures: = 0
var destination: = "user://checks/"
var start_ms: = 0

func start(host: Linefall) -> void :
	game = host
	process_mode = Node.PROCESS_MODE_ALWAYS
	graphics = DisplayServer.get_name() != "headless"
	if OS.get_cmdline_user_args().has("--views"):
		destination = "user://checks-views/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination))
	run.call_deferred()

func wait_steps(n: int) -> void :
	for i in n: await get_tree().physics_frame

func check(ok: bool, what: String) -> void :
	ran += 1
	if not ok:
		failures += 1
		print("FAILED ", what)

func inspect(label: String) -> void :
	if not graphics: return
	for i in 2:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var image: = get_viewport().get_texture().get_image()
	var result: = image != null and not image.is_empty() and image.save_png(destination + label + ".png") == OK
	check(result, "capture " + label)
	print("VIEW ", label, " ", image.get_size(), " / draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " / triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if result: captures += 1

func run() -> void :
	start_ms = Time.get_ticks_msec()
	print("BUILD CHECK / ", OS.get_name(), " / ", Engine.get_version_info().string, " / ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_video_adapter_name(), " / ", ProjectSettings.globalize_path(destination))
	check( not game.profile.is_enabled, "test isolation")
	game.weather.cycle = false
	game.weather.weather_auto = false
	await wait_steps(14)
	check(game.loaded and game.driver.contacts == 4 and game.driver.index == 3, "spawn")
	check(game.traffic.active > 1 and game.ground != null and game.atlas.roads.size() == 15, "world")
	await inspect("01-start")
	var ui = game.hud
	ui.change("garage")
	check(ui.mode == "garage" and ui.workshop.hall.visible, "garage")
	await inspect("02-garage")
	ui.change("map")
	check(ui.mode == "map" and game.events.by_id.size() >= 37, "map")
	await inspect("03-map")
	ui.change("console")
	var cmd: DriveCommands = ui.console
	check(cmd.execute("cars").contains("Strale"), "console")
	cmd.execute("traffic 0")
	for k in 10:
		cmd.execute("car " + str(k + 1))
		check(game.driver.index == k and game.driver.shell.wheels.size() == 4 and game.driver.shell.nodes.size() > 37, "car " + str(k))
	cmd.execute("car 4")
	cmd.execute("time 20.25")
	cmd.execute("weather rain")
	cmd.execute("tp bridge")
	cmd.execute("gps lighthouse")
	ui.change("drive")
	ui.hint_time = 0.0
	ui.message_t = 0.0
	var spawn: = game.atlas.poi_pose("bridge")
	game.driver.teleport(spawn, - spawn.basis.z * 28.0)
	game.driver.accelerator = 0.54
	await wait_steps(21)
	check(game.driver.contacts >= 3 and game.driver.speed > 20.0 and game.driver.position.distance_to(spawn.origin) > 3.4, "drive")
	check(game.weather.weather_id == 2 and game.effects.rain.active and game.nav.remaining > 0, "rain GPS")
	await inspect("04-bridge")
	game.driver.accelerator = 0.0
	game.nav.clear()
	cmd.execute("weather clear")
	cmd.execute("time 16.5")
	cmd.execute("tp valley")
	ui.message_t = 0.0
	await wait_steps(3)
	game.driver.absorb(Vector3( - 0.69, 0.6, -2.06), 19.0, Vector3.ZERO)
	await wait_steps(15)
	check(game.driver.shell.lost.has("Hood") and game.driver.damage > 0.175, "damage")
	game.driver.absorb(Vector3(0.86, 0.6, 0.3), 51.0, Vector3.ZERO)
	await wait_steps(25)
	check(game.driver.disabled and game.driver.shell.lost.size() > 21 and game.effects.fire.count > 1, "wreck")
	await inspect("05-impact")
	game.reset_car()
	await wait_steps(6)
	check( not game.driver.disabled and game.driver.shell.debris.is_empty(), "repair")
	cmd.execute("time 13")
	cmd.execute("weather storm")
	game.relocate(game.atlas.roads[0].at(7920.0, 1, 2.1, 0.065))
	ui.message_t = 0.0
	await wait_steps(24)
	check(game.weather.local_title() == "Метель" and game.driver.grip_weather < 0.69 and game.effects.rain.active, "alpine")
	await inspect("06-snow")
	cmd.execute("tp canyon")
	cmd.execute("weather cloudy")
	ui.message_t = 0.0
	await wait_steps(24)
	check(game.weather.dust() > 0.95 and game.effects.rain.active and not game.effects.rain.lens.visible, "dust")
	await inspect("07-canyon")
	if OS.get_cmdline_user_args().has("--views"): await check_scenic()
	print("BUILD RESULT checks ", ran, " failures ", failures, " captures ", captures, " elapsed_ms ", Time.get_ticks_msec() - start_ms)
	game.finish()




func check_scenic() -> void :
	var ui = game.hud
	game.traffic.set_density(0.7)
	var index: = 0
	var driving_mode: = game.camera.mode
	for key: String in ui.mapview.SIGHTS:
		ui.change("map")
		ui.tab(-1)
		ui.select(index)
		var m = ui.mapview
		var setting: Array = m.SIGHTS[key]
		check(m.markers[m.selected].key == key, "map " + key)
		if index == 0: await inspect("08-views")
		ui.click("stage_photo")
		for tick in 160:
			await get_tree().process_frame
			if not ui.preview_mode: break
		check(get_tree().paused and ui.mode == "photo" and game.camera.photo, "pose " + key)
		check(game.driver.contacts == 4 and not game.driver.disabled and game.driver.damage == 0.0, "parking " + key)
		check(absf(game.weather.hour - float(setting[0])) < 0.001 and game.weather.weather_id == int(setting[1]), "lighting " + key)
		ui.photo.banner_time = 0.0
		await inspect("%02d-%s" % [9 + index, key])
		ui.back()
		check(ui.mode == "drive" and not get_tree().paused and game.camera.mode == driving_mode and not game.weather.time_hold, "resume " + key)
		index += 1
	check(index == 10, "all scenic views")
