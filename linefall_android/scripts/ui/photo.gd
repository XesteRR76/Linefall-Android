class_name PhotoBooth
extends RefCounted
var h: Sheet
var host: Linefall
var cam: FollowCam
var shown: = true
var row: = 0
var capturing: = false
var drag: = false
var counter: = 0
var path: = ""
var exposure: = 1.133
var flash: = 0.0
var forward: = false
var name_hint: = ""
var scenic: = ""
var ready_tick: = 0
var ready_frame: = 0
var banner_time: = 0.0
var fallback: MeshInstance3D
var mat: ShaderMaterial
var resize: = 0.0
const LABELS: = ["Поле зрения", "Крен", "Фокус", "Размытие", "Экспозиция", "Время", "Погода"]

func install(ui: Sheet) -> void :
	h = ui
	host = h.host
	cam = h.cam
	forward = RenderingServer.get_current_rendering_method() == "forward_plus"

func show() -> void :
	shown = true
	row = 0
	drag = false
	cam.photo_start()
	host.weather.time_hold = true


	if h.previous != "drive" and not h.preview_mode: host.light_photograph()
	exposure = host.weather.env.tonemap_exposure
	name_hint = h.events.panorama.spec.title if h.events.panorama else ""

func prepare(key: String) -> void :
	scenic = key
	ready_tick = Engine.get_physics_frames() + 28
	ready_frame = Engine.get_process_frames() + 4
	shown = false

func settled() -> bool:
	return Engine.get_physics_frames() >= ready_tick and Engine.get_process_frames() >= ready_frame

func frame_view() -> void :
	cam.landscape(scenic)
	name_hint = h.events.panorama.spec.title if h.events.panorama else ""
	banner_time = 4.25

func hide() -> void :
	scenic = ""
	banner_time = 0.0
	host.weather.time_hold = false
	host.weather.env.tonemap_exposure = exposure
	if fallback: fallback.visible = false
	cam.photo_end()

func adjust(dir: int) -> void :
	var compensation: = host.weather.env.tonemap_exposure - exposure
	match row:
		0: cam.photo_fov = clampf(cam.photo_fov + dir * 2.0, 14.0, 99.0)
		1: cam.photo_roll = clampf(cam.photo_roll + deg_to_rad(1.5) * dir, - 0.94, 0.94)
		2: cam.photo_focus = clampf(cam.photo_focus * (1.0 if dir == 0 else (1.076 if dir > 0 else 0.929)), 0.32, 125.0)
		3: cam.photo_blur = clampf(cam.photo_blur + dir * 0.036, 0.0, 0.792)
		4: host.weather.env.tonemap_exposure = clampf(host.weather.env.tonemap_exposure + dir * 0.052, 0.46, 2.11)
		5: host.weather.set_hour(host.weather.hour + dir * 0.333333)
		6: host.weather.change_weather(posmod(host.weather.weather_id + dir, 5))
	if row in [5, 6]:
		exposure = host.weather.env.tonemap_exposure
		host.weather.env.tonemap_exposure = clampf(exposure + compensation, 0.46, 2.11)
		host.light_photograph()
	if not forward: refresh_dof()

func refresh_dof() -> void :
	if not fallback and cam.photo_blur > 0.001:
		fallback = MeshInstance3D.new()
		var quad: = QuadMesh.new()
		quad.size = Vector2(2, 2)
		fallback.mesh = quad
		fallback.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fallback.extra_cull_margin = 16384.0
		fallback.position = Vector3(0, 0, -1)
		mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/lens.gdshader")
		mat.render_priority = 127
		fallback.material_override = mat
		cam.add_child(fallback)
	if not fallback: return
	fallback.visible = cam.photo_blur > 0.001
	mat.set_shader_parameter("focus", cam.photo_focus)
	mat.set_shader_parameter("strength", cam.photo_blur)

func consume(e: InputEvent) -> bool:
	if capturing: return true
	if e.is_action_pressed("photo_ui"):
		banner_time = 0.0
		shown = not shown
	elif e.is_action_pressed("snap"): capture()
	elif e.is_action_pressed("photo_less", true): adjust(-1)
	elif e.is_action_pressed("photo_more", true): adjust(1)
	elif e.is_action_pressed("photo_previous", true): row = posmod(row - 1, LABELS.size())
	elif e.is_action_pressed("photo_next", true): row = posmod(row + 1, LABELS.size())
	elif e is InputEventMouseButton:
		h.mouse = h.logical(e.position)
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			cam.photo_fov = clampf(cam.photo_fov + (-2.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 2.0), 14.0, 99.0)
		elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if e.button_index == MOUSE_BUTTON_LEFT and e.pressed and shown:
				for j in range(h.hit_zones.size() - 1, -1, -1):
					var pick: = h.hit_zones[j]
					if pick.bounds.has_point(h.mouse):
						match pick.action:
							"photo_save": capture()
							"back": h.call("back")
							"option": row = pick.value
							"adjust":
								row = pick.value
								adjust(pick.extra)
						return true
			drag = e.pressed
	elif e is InputEventMouseMotion:
		h.mouse = h.logical(e.position)
		if drag: cam.mouse_motion(e.relative)
	return true

func capture() -> void :
	if capturing or DisplayServer.get_name() == "headless": return
	capturing = true
	h.feedback_t = 0.0
	h.queue_redraw()

	await h.get_tree().process_frame
	await RenderingServer.frame_post_draw
	if h.mode != "photo":
		capturing = false
		return
	var image: = h.get_viewport().get_texture().get_image()
	var folder: = "user://photos/"
	var dir: = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	counter += 1
	var stamp: = Time.get_datetime_string_from_system().replace(":", "-")
	var filename: = "Linefall_%s_%03d.png" % [stamp, counter]
	var new_path: = folder + filename
	if dir == OK and image and not image.is_empty() and image.save_png(new_path) == OK:
		path = ProjectSettings.globalize_path(new_path)
		print("PHOTO ", path, " ", image.get_size())
		h.events.take_photo()
		if not name_hint.is_empty(): name_hint = "Снято   ·   " + h.events.panorama.spec.title
		host.save_game()
		h.hint("Сохранено   /   Linefall   /   photos   /   " + filename)
	else: h.hint("Снимок не сохранён. Проверьте доступ к папке photos.")
	capturing = false

func draw() -> void :
	if capturing: return
	if not shown:
		if banner_time > 0.0:
			var a: = smoothstep(0.0, 0.45, banner_time)
			h.cut(751, 817, 802, 48, Color(0.028, 0.073, 0.118, 0.817 * a), 11.0)
			var label: String = RoadAtlas.destinations[scenic][0]
			h.txt(775, 840, label, 17, Color(Sheet.ICE, a), Sheet.BOLD, 244)
			var tip: = "Y  Настройки    ·    A  Снимок    ·    B  Назад" if h.has_pad else "F4  Настройки    ·    F12  Снимок    ·    Esc  Назад"
			h.txt(1035, 840, tip, 17, Color(Sheet.FG, a), Sheet.BOLD, 491, Sheet.RIGHT)
		return
	h.cursor = row
	h.cut(36, 34, 421, 496, Color("071523dd"), 17.0)
	h.txt(57, 77, "ФОТОРЕЖИМ", 30, Sheet.FG, Sheet.SLANT)
	h.txt(57, 111, name_hint if not name_hint.is_empty() else "Время и движение остановлены", 16, Sheet.AQUA, Sheet.BOLD, 376)
	var labels: = ["%d°" % roundi(cam.photo_fov), "%.1f°" % rad_to_deg(cam.photo_roll), "%.1f м" % cam.photo_focus, "%d%%" % roundi(cam.photo_blur * 100), "%.2f" % host.weather.env.tonemap_exposure, host.weather.clock_text(), host.weather.preset.title]
	for j in LABELS.size(): h.option(53, 143 + 44 * j, 386, j, LABELS[j], labels[j], 44.0)
	h.button(53, 464, 386, 49, "СДЕЛАТЬ СНИМОК   /   F12", "photo_save", -1, true)
	for side: int in [-1, 1]:
		h.line(Sheet.AXIS + Vector2(6 * side, 0), Sheet.AXIS + Vector2(16 * side, 0), Color("ffffff8a"), 1.5)
		h.line(Sheet.AXIS + Vector2(0, 6 * side), Sheet.AXIS + Vector2(0, 16 * side), Color("ffffff8a"), 1.5)
	h.footer([["WASD", "Полёт"], ["Q E", "Высота"], ["ПКМ", "Обзор"], ["↑ ↓", "Выбор"], ["← →", "Настроить"], ["F4", "Скрыть"], ["ESC", "Назад", "back"]])
