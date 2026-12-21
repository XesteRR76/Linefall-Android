class_name Linefall
extends Node3D

const SkySystem = preload("res://scripts/systems/climate.gd")
const Flow = preload("res://scripts/world/traffic.gd")
const Bank = preload("res://scripts/world/art_bank.gd")
const Activities = preload("res://scripts/systems/events.gd")
const History = preload("res://scripts/systems/rewind.gd")
signal message(header: String, sub: String, tint: Color)
signal changed_car(index: int)
signal relocated

var atlas: = RoadAtlas.new()
var ground: = Landscape.new()
var roads: = Roadworks.new()
var traffic: = Flow.new()
var weather: = SkySystem.new()
var street_glass: = preload("res://scripts/systems/street_glass.gd").new()
var local_reflections: = preload("res://scripts/systems/reflections.gd").new()
var rearview: = preload("res://scripts/systems/rearview.gd").new()
var puddles: = preload("res://scripts/systems/puddles.gd").new()
var harbour_reflection: = preload("res://scripts/systems/puddles.gd").new()
var driver: DriveCar
var camera: = FollowCam.new()
var configs: Array[Dictionary] = []
var profile: = RoadProfile.new()
var nav: = Navigator.new()
var events: = Activities.new()
var bank: = Bank.new()
var routekit: = preload("res://scripts/world/routekit.gd").new()
var places: = preload("res://scripts/world/places.gd").new()
var groves: = preload("res://scripts/world/groves.gd").new()
var tape: = History.new()
var effects: = preload("res://scripts/systems/effects.gd").new()
var sound: = preload("res://scripts/systems/sound.gd").new()
var loaded: = false
var debug_scripted: = false
var touch_ui: = false
var touch_pad
var hud
var eco_active: = false
var auto_scale_drop: = 0.0
var _frame_accum: = 0.0
var _frame_count: = 0
var _gov_timer: = 0.0
var _cool_streak: = 0
var _last_max_fps: = -1
var autosave: = 18.0
var timers: = 0.0
var region: = -1
var road_id: = -1
var region_lock: = 0.0
var road_refresh: = 0.0
var session_time: = 0.0
var quit_handled: = false
var open_ui: = false
var cinematic: = 0.0
var unsaved: = false
var startup_ms: = 0
var initial_load: = 0

func _ready() -> void :
	initial_load = Time.get_ticks_msec()
	get_tree().auto_accept_quit = false
	Catalog.boot()
	Bindings.install()
	var validation: = OS.get_cmdline_user_args().has("--check-build")
	var benchmark: = OS.get_cmdline_user_args().has("--benchmark")
	if (benchmark or validation) and OS.get_cmdline_user_args().has("--qhd") and DisplayServer.get_name() != "headless":
		get_window().borderless = true
		get_window().size = Vector2i(2560, 1440)
	debug_scripted = debug_scripted or validation or benchmark or OS.get_cmdline_args().has("--script") or OS.get_cmdline_user_args().has("--test")
	profile.initialize( not debug_scripted)
	configs = profile.configs
	atlas.read()
	var initial: = profile.spawn(atlas)
	print("Road graph loaded in ", Time.get_ticks_msec() - initial_load)
	add_child(ground)
	ground.setup(atlas, initial.origin)
	print("Terrain ready at ", Time.get_ticks_msec() - initial_load)
	places.read()
	roads.driveways = places.layout.approaches
	add_child(roads)
	roads.setup(atlas)
	routekit.driveways = places.layout.approaches
	add_child(routekit)
	routekit.setup(atlas, roads, bank)
	add_child(groves)
	groves.setup(atlas, bank, initial.origin, profile.prefs.quality)
	add_child(places)
	places.setup(atlas, routekit, bank)
	places.waiting.connect( func(): say("ПУЛЬС   /   СЕРВИС", "Остановитесь на 2 секунды для бесплатного ремонта"))
	places.serviced.connect(repair)
	add_child(weather)
	weather.setup(ground, roads)
	add_child(local_reflections)
	local_reflections.setup()
	add_child(camera)
	add_child(nav)
	nav.setup(atlas)
	nav.arrived.connect( func(): say("МАРШРУТ", "Вы у цели", Color("64e8f8")))
	add_child(events)
	events.setup(atlas, profile, bank)
	events.notice.connect(say)
	events.result.connect( func(_k: String, _s: float, _r: bool): autosave = 1.12)
	events.picked.connect( func(_k: String): autosave = 1.12)
	switch_car(profile.index, initial)
	add_child(traffic)
	traffic.setup(atlas, camera)
	add_child(street_glass)
	street_glass.setup(places.quarters, traffic)
	restore_preferences()
	if profile.damage_map.has(driver.spec.model):
		driver.load_damage(profile.damage_map[driver.spec.model])
	traffic.seed_around()
	if profile.destination is Vector3: nav.plot(driver.position, profile.destination)
	update_region(0.0)
	add_child(effects)
	effects.setup(self)
	setup_interface()
	add_child(puddles)
	puddles.setup(self)
	add_child(harbour_reflection)
	harbour_reflection.setup(self, true)
	add_child(rearview)
	rearview.setup(self)
	add_child(sound)
	sound.setup(self)
	if DisplayServer.get_name() != "headless" and weather.renderer == "gl_compatibility":
		preload("res://scripts/systems/lights_preview.gd").prepare(self)
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_keep_on(true)
	loaded = true
	startup_ms = Time.get_ticks_msec() - initial_load
	print("LINEFALL free drive / ", startup_ms, " ms ", driver.position, " / ", driver.spec.model, " saved ", profile.restored)

	if validation:
		var check: = preload("res://scripts/systems/validation.gd").new()
		add_child(check)
		check.start(self)
	elif benchmark:
		var probe: = preload("res://scripts/systems/benchmark.gd").new()
		add_child(probe)
		probe.start(self)

func setup_interface() -> void :
	var layer: = CanvasLayer.new()
	layer.name = "Dashboard"
	layer.layer = 2
	add_child(layer)
	hud = load("res://scripts/ui/ui.gd").new()
	layer.add_child(hud)
	hud.setup(self)
	touch_ui = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	if touch_ui:
		var tlayer: = CanvasLayer.new()
		tlayer.name = "TouchLayer"
		tlayer.layer = 3
		add_child(tlayer)
		touch_pad = load("res://scripts/ui/touch_controls.gd").new()
		tlayer.add_child(touch_pad)
		touch_pad.setup(self)

func restore_preferences() -> void :
	var p: = profile.prefs
	camera.mode = p.camera
	camera.shake_enabled = p.shake
	driver.lights_mode = p.lights
	camera.recenter()
	weather.set_quality(p.quality)
	weather.set_hour(p.hour)
	weather.change_weather(p.weather)
	weather.cycle = p.cycle
	weather.weather_auto = p.dynamic
	traffic.current_hour = weather.hour
	traffic.set_density(p.density)
	nav.show_line = profile.assists.line
	set_volume(p.volume)
	set_render_scale(p.scale)
	apply_fps_cap()
	if p.fullscreen and not debug_scripted: set_fullscreen(true)

func apply_fps_cap() -> void :
	if DisplayServer.get_name() == "headless": return
	var want: int = 0
	if is_instance_valid(hud) and hud.mode != "drive":
		want = 24 if OS.has_feature("mobile") else int(profile.prefs.fps_cap)
	elif eco_active and bool(profile.prefs.auto_cool):
		var user_cap: int = int(profile.prefs.fps_cap)
		want = 30 if user_cap == 0 or user_cap > 30 else user_cap
	else:
		want = int(profile.prefs.fps_cap)
	if want != _last_max_fps:
		_last_max_fps = want
		Engine.max_fps = want

func vibrate(ms: int) -> void :
	if OS.has_feature("mobile") and bool(profile.prefs.haptics):
		Input.vibrate_handheld(ms)

func effective_scale() -> float:
	return clampf(float(profile.prefs.scale) - auto_scale_drop, 0.40, 1.0)

func set_render_scale(v: float) -> void :
	profile.prefs.scale = clampf(v, 0.40, 1.0)
	auto_scale_drop = 0.0
	eco_active = false
	get_viewport().scaling_3d_scale = effective_scale()
	apply_fps_cap()

func set_volume(v: float) -> void :
	profile.prefs.volume = clampf(v, 0.0, 1.0)
	var mute_now: bool = bool(profile.prefs.get("muted", false)) or profile.prefs.volume <= 0.001
	AudioServer.set_bus_mute(0, mute_now)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, profile.prefs.volume)))

func set_muted(b: bool) -> void :
	profile.prefs.muted = b
	set_volume(float(profile.prefs.volume))

func set_fullscreen(b: bool) -> void :
	if OS.has_feature("mobile"):
		return
	profile.prefs.fullscreen = b
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if b else Window.MODE_WINDOWED

func switch_car(i: int, where: Transform3D) -> void :
	end_slow_motion()
	if i < 0 or i >= Catalog.FLEET.size(): return
	if is_instance_valid(driver):
		profile.damage_map[driver.spec.model] = driver.shell.snapshot()
		driver.remove_debris()
		driver.free()
	driver = DriveCar.new()
	driver.name = "Driver" + str(i)
	add_child(driver)
	profile.index = i
	driver.initialize(i, configs[i])
	driver.wrecked.connect(on_total_loss)
	driver.repaired.connect(end_slow_motion)
	driver.shifted.connect( func(_u: bool): vibrate(12))
	driver.impact.connect( func(_p: Vector3, force: float, _d: float): vibrate(clampi(int(force * 3.5), 18, 90)))
	driver.assists = profile.assists
	driver.lights_mode = profile.prefs.lights
	driver.teleport(where)
	if loaded and profile.damage_map.has(driver.spec.model): driver.load_damage(profile.damage_map[driver.spec.model])
	camera.attach(driver)
	traffic.player = driver
	tape.clear()
	events.reset()
	changed_car.emit(i)

func on_total_loss() -> void :
	if not profile.prefs.slow_crash or tape.running: return
	if debug_scripted and not OS.get_cmdline_user_args().has("--slow-motion"): return


	cinematic = 1.78
	Engine.time_scale = 0.291

func end_slow_motion() -> void :
	if cinematic > 0.0:
		cinematic = 0.0
		Engine.time_scale = 1.0

func select_car(i: int) -> void :
	if i == driver.index:
		driver.refresh(configs[i])
		return
	var p: = driver.global_transform
	if p.basis.y.y < 0.69 or driver.air_time > 0.28:
		p = atlas.closest_pose(p.origin, - p.basis.z)
	else:
		p.origin += p.basis.y * 0.107
	switch_car(i, p)
	say(Catalog.FLEET[i].to_upper(), driver.spec.family + "   ·   " + driver.spec.drive)
	autosave = 0.61

func repair() -> void :
	if driver.damage > 0.002 and loaded: sound.one("repair", 0.327)
	driver.repair()
	profile.damage_map.erase(driver.spec.model)
	say("РЕМОНТ", "Кузов и ходовая восстановлены")
	autosave = 1.37

func say(header: String, sub: String = "", tint: = Color("ddff42")) -> void :
	message.emit(header, sub, tint)

func reset_car() -> void :
	relocate(atlas.closest_pose(driver.position, - driver.global_basis.z))
	repair()

func jump_to(key: String, photograph: = false) -> void :
	if RoadAtlas.destinations.has(key):
		relocate(atlas.poi_pose(key), photograph and key == "palms")
		if key == "crash":
			say("ПОЛИГОН УДАРА", "270 м   ·   ГАЗ — разгон      ↺ — повтор" if touch_ui else "270 м   ·   W   разгон      T   повтор со старта", Color("ffc052"))
		else: say(RoadAtlas.destinations[key][0].to_upper(), atlas.drives[RoadAtlas.destinations[key][1]].title)
	elif events.by_id.has(key):
		relocate(events.approach(key, 181.0))
		var e: EventSpec = events.by_id[key]
		var tip: String = {"jump": "W    Разгон к трамплину", "photo": "Остановитесь у панорамы и нажмите P", "relic": "Ищите жетон рядом с дорогой", "barn": "Найдите спрятанную машину"}.get(e.kind, "Проедьте через старт")
		say(e.title.to_upper(), tip, events.tint(e))
	else: return

func retry() -> void :
	if tape.running: return
	if places.on_course(driver.position):
		repair()
		jump_to("crash")
	elif events.can_retry():
		var gate: = events.retry_gate
		var pose: = events.approach_from(gate)
		gate.cooldown = 0.0
		for other in events.gates:
			if other.spec == gate.spec: other.cooldown = 0.0
		repair()
		relocate(pose)
		say(gate.spec.title.to_upper(), "Повтор    /    W    Разгон", events.tint(gate.spec))

func relocate(pose: Transform3D, promenade: = false) -> void :
	end_slow_motion()
	if tape.running: stop_rewind()
	ground.request(pose.origin, true)
	groves.refresh(pose.origin, true)
	routekit.step(0.0, pose.origin, weather.dark, weather.quality, true)
	driver.teleport(pose)
	driver.remove_debris()
	camera.recenter()
	traffic.seed_around(promenade)
	events.reset()
	tape.clear()
	if nav.destination != null: nav.recalculate(pose.origin)
	region = -1
	region_lock = 0.0
	update_region(0.0)
	autosave = 2.5
	relocated.emit()

func track_location() -> void :
	if not is_instance_valid(driver) or tape.running: return
	profile.index = driver.index
	profile.location = driver.position
	profile.heading = - driver.global_basis.z
	profile.destination = nav.destination
	profile.prefs.hour = weather.hour
	profile.prefs.weather = weather.weather_id
	profile.prefs.quality = weather.quality
	profile.prefs.cycle = weather.cycle
	profile.prefs.dynamic = weather.weather_auto
	profile.prefs.camera = camera.mode
	profile.prefs.lights = driver.lights_mode
	profile.prefs.density = traffic.density
	profile.damage_map[driver.spec.model] = driver.shell.snapshot()

func save_game() -> bool:
	if not profile.is_enabled or not loaded: return false
	track_location()
	unsaved = not profile.save()
	if unsaved: say("НЕ УДАЛОСЬ СОХРАНИТЬ", "Проверьте доступ к папке Linefall", Color("ff7555"))
	autosave = 17.5
	return not unsaved

func finish() -> void :
	if quit_handled: return
	quit_handled = true
	if is_instance_valid(street_glass):
		street_glass.enabled = false
		street_glass.clear()
		street_glass.queue_free()
	if is_instance_valid(local_reflections):
		local_reflections.configured = false
		local_reflections.release()
		local_reflections.queue_free()
	if tape.running: stop_rewind()
	save_game()
	get_tree().paused = true
	sound.shut_down()

	var release_ms: = maxi(55, ceili(2000.0 * AudioServer.get_time_to_next_mix()) + 25)
	var deadline: = Time.get_ticks_msec() + mini(223, release_ms)
	while Time.get_ticks_msec() < deadline: await get_tree().process_frame
	get_tree().quit()

func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_CLOSE_REQUEST and loaded: finish()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and loaded and is_instance_valid(hud):
		if hud.mode == "drive": hud.change("pause")
		else: hud.back()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and loaded and not debug_scripted and not get_tree().paused and is_instance_valid(hud):
		if tape.running: stop_rewind()
		hud.change("pause")

func _exit_tree() -> void :
	end_slow_motion()
	if not quit_handled and loaded and not debug_scripted and is_instance_valid(driver) and driver.is_inside_tree(): save_game()

func _input(event: InputEvent) -> void :
	if not loaded or get_tree().paused: return
	if is_instance_valid(hud) and hud.consume(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and not touch_ui: camera.mouse_motion(event.relative)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not touch_ui: camera.rotating = event.pressed
	if event.is_action_pressed("camera"):
		camera.cycle()
		hud.hint_time = 0.0
		say("КАМЕРА", FollowCam.LABELS[camera.mode])
	if event.is_action_pressed("lamps"):
		driver.lights_mode = (driver.lights_mode + 1) % 3
		profile.prefs.lights = driver.lights_mode
		say("ФАРЫ", ["Авто", "Включены", "Выключены"][driver.lights_mode])
	if event.is_action_pressed("fix_car"): repair()
	if event.is_action_pressed("restart_test"): retry()
	if event.is_action_pressed("reset_road"): reset_car()
	if event.is_action_pressed("cancel_event"): events.cancel()
	if event.is_action_pressed("speed_units"): profile.prefs.imperial = not profile.prefs.imperial
	if event.is_action_pressed("switch_audio"):
		profile.prefs.music = not profile.prefs.music
		say("РАДИО", "SIGNAL 93.6" if profile.prefs.music else "Выключено")
	if event.is_action_pressed("toggle_fps"): profile.prefs.show_fps = not profile.prefs.show_fps
	if event.is_action_pressed("full_screen"): set_fullscreen( not profile.prefs.fullscreen)
	if event.is_action_pressed("shift_up") or event.is_action_pressed("shift_down"):
		if not driver.assists.auto: driver.shift(1 if event.is_action_pressed("shift_up") else -1)
		else: say("АВТОМАТ", "F2   ·   Помощь   ·   Переключение")

func stop_rewind() -> void :
	if not tape.running: return
	tape.release(driver)
	traffic.disabled = false
	traffic.seed_around()
	events.reset()
	if nav.destination != null: nav.recalculate(driver.position)
	relocated.emit()

func _physics_process(dt: float) -> void :
	if not loaded: return
	if hud.preview_mode:
		driver.accelerator = 0.0
		driver.brake_key = 0.0
		driver.wheel_input = 0.0
		driver.hand = 0.0
	elif not debug_scripted:
		if Input.is_action_pressed("rewind"):
			if not tape.running and tape.start(driver):
				end_slow_motion()
				traffic.clear()
				traffic.disabled = true
				events.reset()
			if tape.running:
				tape.scrub(dt, driver)
				return
		elif tape.running:
			stop_rewind()
		Bindings.feed(driver)
		if bool(profile.prefs.auto_gas) and driver.brake_key < 0.08 and driver.hand < 0.2 and not driver.disabled:
			driver.accelerator = maxf(driver.accelerator, 1.0)
	driver.shell.imperial = profile.prefs.imperial
	weather.open_sky = move_toward(weather.open_sky, 0.0 if effects.under_cover else 1.0, dt * 3.46)
	weather.sample_biome(driver.position)
	driver.grip_weather = weather.local_grip()
	driver.wetness = weather.water
	driver.is_night = weather.dark or effects.under_cover or weather.mist > 0.005
	traffic.current_hour = weather.hour
	traffic.night = weather.dark
	traffic.wet = weather.water
	if driver.position.y < - 0.52 or maxf(absf(driver.position.x), absf(driver.position.z)) > 1994:
		reset_car()
		return
	tape.record(driver)
	profile.odometer += driver.speed * dt
	events.step(dt, driver)
	nav.show_line = profile.assists.line
	nav.step(dt, driver, events.track)
	update_region(dt)



func light_photograph() -> void :
	if not loaded or not is_instance_valid(driver): return
	driver.is_night = weather.dark or effects.under_cover or weather.mist > 0.005
	driver.shell.moisten(weather.water)
	driver.shell.meter_lights(0.0 if effects.under_cover else smoothstep( - 0.02, 0.231, weather.sun_height))
	driver.refresh_lights()
	traffic.current_hour = weather.hour
	traffic.night = weather.dark
	traffic.wet = weather.water
	for car: Civilian in traffic.pool:
		if car.running: car.relight(weather.dark, weather.water)
	bank.light(weather.water, 1.0 - smoothstep( - 0.134, 0.155, weather.sun_height), session_time)
	groves.moisten(weather.water)
	places.update(0.0, driver, bank.darkness, weather.water, weather.hour)
	routekit.step(0.0, driver.position, weather.dark, weather.quality, true)
	street_glass.relight(driver.position, weather, atlas)
	local_reflections.step(0.0, driver, weather, true)

func update_region(dt: float) -> void :
	if region < 0:
		weather.sample_biome(driver.position)
	road_refresh -= dt
	region_lock -= dt
	if road_refresh <= 0 or region < 0:
		road_refresh = 0.26
		var n: = RoadAtlas.region(driver.position)
		if n != region and region_lock <= 0:
			if region >= 0: say("НОВЫЙ РЕГИОН", RoadAtlas.REGIONS[n], Color("5fe8e1"))
			region = n
			region_lock = 3.0
			weather.region = n
			weather.apply()
		var pt: = atlas.near(driver.position, true)
		road_id = pt.x if atlas.drives[pt.x].points[pt.y].distance_to(driver.position) < atlas.drives[pt.x].width + 5.5 else -1

func _process(dt: float) -> void :
	if not loaded: return
	if cinematic > 0.0:
		var remain: = cinematic - dt / Engine.time_scale
		if remain <= 0.0 or not driver.disabled: end_slow_motion()
		else:
			cinematic = remain
			Engine.time_scale = lerpf(0.291, 1.0, 1.0 - smoothstep(0.0, 0.695, cinematic))
	session_time += dt
	ground.request(driver.position + driver.linear_velocity * 0.66)
	ground.pump()
	driver.shell.moisten(weather.water)
	driver.shell.meter_lights(0.0 if effects.under_cover else smoothstep( - 0.02, 0.231, weather.sun_height))
	street_glass.step(dt, driver.position, weather, atlas)
	local_reflections.step(dt, driver, weather)
	weather.motion_response(driver.speed)
	groves.update(dt, driver.position + driver.linear_velocity * 0.17, weather.water, session_time, weather.quality)
	events.animate(dt, driver.position)
	routekit.step(dt, driver.position, weather.dark, weather.quality)
	bank.light(weather.water, 1.0 - smoothstep( - 0.134, 0.155, weather.sun_height), session_time)
	places.update(dt, driver, bank.darkness, weather.water, weather.hour)
	autosave -= dt
	if autosave <= 0 and profile.is_enabled: save_game()
	apply_fps_cap()
	if OS.has_feature("mobile") and bool(profile.prefs.auto_cool) and is_instance_valid(hud) and hud.mode == "drive":
		_frame_accum += dt
		_frame_count += 1
		_gov_timer += dt
		if _gov_timer >= 2.0 and _frame_count > 10:
			var avg_ms: float = (_frame_accum / float(_frame_count)) * 1000.0
			var cap: int = int(profile.prefs.fps_cap)
			var target_ms: float = 1000.0 / float(cap if cap > 0 else 60)
			if avg_ms > target_ms * 1.18:
				_cool_streak = 0
				if effective_scale() > 0.41:
					auto_scale_drop = minf(0.45, auto_scale_drop + 0.06)
					get_viewport().scaling_3d_scale = effective_scale()
				else:
					eco_active = true
					apply_fps_cap()
			elif avg_ms < target_ms * 0.80:
				_cool_streak += 1
				if _cool_streak >= 3 and (auto_scale_drop > 0.0 or eco_active):
					auto_scale_drop = maxf(0.0, auto_scale_drop - 0.05)
					if auto_scale_drop <= 0.01:
						auto_scale_drop = 0.0
						eco_active = false
					get_viewport().scaling_3d_scale = effective_scale()
					apply_fps_cap()
					_cool_streak = 0
			else:
				_cool_streak = 0
			_frame_accum = 0.0
			_frame_count = 0
			_gov_timer = 0.0
	if is_instance_valid(camera):
		camera.far = (1600.0 if weather.quality == 0 else (2400.0 if weather.quality == 1 else 3600.0)) if (OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")) else 5900.0
