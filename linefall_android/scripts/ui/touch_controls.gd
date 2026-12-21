class_name TouchControls
extends Control

const INK := Color("0b1b29")
const GLASS := Color("081726b8")
const GLASS_HOT := Color("16344ce0")
const LIME := Color("e1ff50")
const PEEL := Color("ff7546")
const AQUA := Color("52e7e8")
const ICE := Color("a6eff5")
const FG := Color("f6f9fc")
const SLANT_FONT: Font = preload("res://art/fonts/OpenSans-ExtraBoldItalic.ttf")
const BLACK_FONT: Font = preload("res://art/fonts/OpenSans-ExtraBold.ttf")

var host: Linefall
var hud: Sheet
var active_touches: Dictionary = {} # finger_id -> control_id
var held_actions: Dictionary = {} # action_name -> ref_count
var buttons: Array[Dictionary] = []
var camera_finger: int = -1
var steer_finger: int = -1
var steer_value: float = 0.0
var slider_rect := Rect2()
var steer_rect := Rect2()
var gyro_zero: float = 0.0
var editing: bool = false
var drag_group: String = ""
var drag_offset := Vector2.ZERO
var last_mode: String = ""
var last_manual: bool = false
var last_retry: bool = false
var last_sig: String = ""
var last_size: Vector2 = Vector2.ZERO
var dp: float = 1.0
var _style_cache: Dictionary = {}
var _last_nitro_draw: float = -1.0

func setup(game: Linefall) -> void:
	host = game
	hud = host.hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild_layout()

func start_editor() -> void:
	_release_all()
	editing = true
	if is_instance_valid(hud) and hud.mode != "drive":
		hud.change("drive")
	get_tree().paused = true
	_rebuild_layout()

func stop_editor(save_now: bool) -> void:
	editing = false
	drag_group = ""
	if save_now and is_instance_valid(host):
		host.save_game()
		host.say("РАСКЛАДКА", "Сохранена")
	get_tree().paused = false
	_rebuild_layout()

func calibrate_gyro() -> void:
	var g := Input.get_gravity()
	if g.length_squared() < 1.0:
		g = Input.get_accelerometer()
	gyro_zero = g.y if absf(g.x) >= absf(g.y) else g.x
	if is_instance_valid(host):
		host.say("ГИРОСКОП", "Откалиброван")

func _prefs() -> Dictionary:
	return host.profile.prefs if is_instance_valid(host) and is_instance_valid(host.profile) else {}

func _pref_sig() -> String:
	var p := _prefs()
	if p.is_empty(): return ""
	return "%d|%.2f|%.2f|%.2f|%s|%s|%d|%s" % [
		int(p.get("steer_mode", 0)),
		float(p.get("btn_scale", 1.0)),
		float(p.get("btn_opacity", 0.85)),
		float(p.get("steer_sens", 1.0)),
		str(p.get("swap_sides", false)),
		str(p.get("auto_gas", false)),
		int(p.get("layout_preset", 0)),
		str(editing),
	]

func _group_center(group: String, default_pos: Vector2) -> Vector2:
	var p := _prefs()
	var preset: int = int(p.get("layout_preset", 0))
	if preset == 3:
		var custom: Variant = p.get("custom_pos", {})
		if custom is Dictionary and custom.has(group):
			var arr: Variant = custom[group]
			if arr is Array and arr.size() == 2:
				return Vector2(clampf(float(arr[0]), 0.05, 0.95) * size.x, clampf(float(arr[1]), 0.12, 0.94) * size.y)
	return default_pos

func _set_group_center(group: String, pos: Vector2) -> void:
	var p := _prefs()
	if p.is_empty(): return
	if not (p.get("custom_pos") is Dictionary):
		p["custom_pos"] = {}
	p["custom_pos"][group] = [clampf(pos.x / maxf(1.0, size.x), 0.06, 0.94), clampf(pos.y / maxf(1.0, size.y), 0.14, 0.93)]
	p["layout_preset"] = 3

func _preset_mult() -> float:
	var preset: int = int(_prefs().get("layout_preset", 0))
	if preset == 1: return 0.84 # Компакт
	if preset == 2: return 1.15 # Широкий
	return 1.0

func _rebuild_layout() -> void:
	buttons.clear()
	_style_cache.clear()
	var w: float = size.x
	var h: float = size.y
	if w <= 10.0 or h <= 10.0:
		return
	last_size = size
	var p := _prefs()
	var sc: float = clampf(float(p.get("btn_scale", 1.0)), 0.70, 1.40) * _preset_mult()
	var steer_mode: int = int(p.get("steer_mode", 0))
	var swap: bool = bool(p.get("swap_sides", false))
	var auto_gas: bool = bool(p.get("auto_gas", false))
	last_sig = _pref_sig()
	dp = clampf(h / 900.0, 0.55, 2.2)

	var m: float = (22.0 if int(p.get("layout_preset", 0)) == 1 else (36.0 if int(p.get("layout_preset", 0)) == 2 else 26.0)) * dp
	var mode: String = hud.mode if is_instance_valid(hud) else "drive"
	last_mode = mode

	if editing:
		buttons.append(_btn("ed_save", Rect2(w * 0.5 - 210.0 * dp, m + 16.0 * dp, 195.0 * dp, 56.0 * dp), "СОХРАНИТЬ", "ed_save", LIME, true, false, ""))
		buttons.append(_btn("ed_reset", Rect2(w * 0.5 + 15.0 * dp, m + 16.0 * dp, 195.0 * dp, 56.0 * dp), "СБРОС", "ed_reset", PEEL, false, false, ""))
	elif mode == "console":
		buttons.append(_btn("close_console", Rect2(w - m - 170.0 * dp, m, 170.0 * dp, 58.0 * dp), "ЗАКРЫТЬ", "tap_back", PEEL, false, false, ""))
		queue_redraw()
		return
	elif mode == "photo":
		var bw: float = 130.0 * dp
		var bh: float = 60.0 * dp
		buttons.append(_btn("photo_back", Rect2(m, m, bw, bh), "НАЗАД", "tap_back", GLASS_HOT, false, false, ""))
		buttons.append(_btn("photo_snap", Rect2(w - m - bw * 1.15, h - m - bh * 1.2, bw * 1.15, bh * 1.2), "СНИМОК", "tap_snap", LIME, true, false, ""))
		buttons.append(_btn("photo_up", Rect2(w - m - 84.0 * dp, h - m - 230.0 * dp, 84.0 * dp, 64.0 * dp), "▲", "photo_up", GLASS_HOT, false, true, ""))
		buttons.append(_btn("photo_down", Rect2(w - m - 84.0 * dp, h - m - 156.0 * dp, 84.0 * dp, 64.0 * dp), "▼", "photo_down", GLASS_HOT, false, true, ""))
		var pad: float = 92.0 * dp
		var bx: float = m + 10.0 * dp
		var by: float = h - m - pad * 2.0 - 14.0 * dp
		buttons.append(_btn("p_fwd", Rect2(bx + pad, by, pad, pad), "▲", "gas", GLASS_HOT, false, true, ""))
		buttons.append(_btn("p_back", Rect2(bx + pad, by + pad + 12.0 * dp, pad, pad), "▼", "stop_car", GLASS_HOT, false, true, ""))
		buttons.append(_btn("p_left", Rect2(bx, by + pad + 12.0 * dp, pad, pad), "◀", "left_car", GLASS_HOT, false, true, ""))
		buttons.append(_btn("p_right", Rect2(bx + pad * 2.0, by + pad + 12.0 * dp, pad, pad), "▶", "right_car", GLASS_HOT, false, true, ""))
		queue_redraw()
		return
	elif mode != "drive" or not is_instance_valid(hud) or not hud.show_ui:
		queue_redraw()
		return

	var gap: float = 14.0 * dp * sc
	var sw: float = 140.0 * dp * sc
	var sh: float = 152.0 * dp * sc
	var gw: float = 144.0 * dp * sc
	var gh: float = 212.0 * dp * sc
	var bw_p: float = 118.0 * dp * sc
	var bh_p: float = 152.0 * dp * sc

	# Default group anchors (mirror cleanly if swap_sides is true)
	var def_steer_x: float = (w - m - sw - gap * 0.5) if swap else (m + sw + gap * 0.5)
	var def_steer := Vector2(def_steer_x, h - m - sh * 0.5)
	var def_gas_x: float = (m + gw * 0.5) if swap else (w - m - gw * 0.5)
	var def_gas := Vector2(def_gas_x, h - m - gh * 0.5)
	var def_brk_x: float = (m + gw + gap + bw_p * 0.5) if swap else (w - m - gw - gap - bw_p * 0.5)
	var def_brk := Vector2(def_brk_x, h - m - bh_p * 0.5)
	var def_hb := Vector2(def_brk_x, h - m - bh_p - gap - 36.0 * dp * sc)
	var def_nitro := Vector2(def_gas_x, h - m - gh - gap - 36.0 * dp * sc)
	var def_rw := Vector2(def_steer_x - (sw * 0.45 if not swap else -sw * 0.45), h - m - sh - gap - 28.0 * dp * sc)

	var c_steer := _group_center("steer", def_steer)
	var c_gas := _group_center("gas", def_gas)
	var c_brk := _group_center("brake", def_brk)
	var c_hb := _group_center("handbrake", def_hb)
	var c_nitro := _group_center("nitro", def_nitro)
	var c_rw := _group_center("rewind", def_rw)

	# Steering group
	slider_rect = Rect2()
	steer_rect = Rect2()
	if steer_mode == 0 or editing:
		var r_left := Rect2(c_steer.x - sw - gap * 0.5, c_steer.y - sh * 0.5, sw, sh)
		var r_right := Rect2(c_steer.x + gap * 0.5, c_steer.y - sh * 0.5, sw, sh)
		steer_rect = r_left.merge(r_right).grow(22.0 * dp)
		var lbl_s: String = "РУЛЬ" if editing else "◀"
		buttons.append(_btn("left", r_left, lbl_s, "left_car", FG, false, true, "steer"))
		buttons.append(_btn("right", r_right, "▶", "right_car", FG, false, true, "steer"))
	elif steer_mode == 1:
		var bar_w: float = (sw * 2.0 + gap)
		var bar_h: float = 112.0 * dp * sc
		slider_rect = Rect2(c_steer.x - bar_w * 0.5, c_steer.y - bar_h * 0.5, bar_w, bar_h)
		buttons.append(_btn("slider", slider_rect, "◀   РУЛЬ   ▶", "steer_slider", ICE, false, true, "steer"))
	else:
		# Gyroscope mode: show compact calibrate button in steer slot
		var gw_c: float = 156.0 * dp * sc
		var gh_c: float = 56.0 * dp * sc
		buttons.append(_btn("gyro_cal", Rect2(c_steer.x - gw_c * 0.5, c_steer.y - gh_c * 0.5, gw_c, gh_c), "КАЛИБР ГИРО", "tap_gyro_cal", AQUA, false, false, "steer"))

	# Rewind + manual shift buttons
	var uw: float = 126.0 * dp * sc
	var uh: float = 54.0 * dp * sc
	buttons.append(_btn("rewind", Rect2(c_rw.x - uw * 0.5, c_rw.y - uh * 0.5, uw, uh), "« ПЕРЕМОТ", "rewind", ICE, false, true, "rewind"))
	last_manual = is_instance_valid(host.profile) and not bool(host.profile.assists.auto)
	if last_manual and not editing:
		var sh_w: float = 78.0 * dp * sc
		buttons.append(_btn("shift_dn", Rect2(c_rw.x + uw * 0.5 + 10.0 * dp, c_rw.y - uh * 0.5, sh_w, uh), "Q −", "tap_shift_down", AQUA, false, false, ""))
		buttons.append(_btn("shift_up", Rect2(c_rw.x + uw * 0.5 + 18.0 * dp + sh_w, c_rw.y - uh * 0.5, sh_w, uh), "E +", "tap_shift_up", LIME, false, false, ""))

	# Pedals + Nitro + Handbrake
	buttons.append(_btn("gas", Rect2(c_gas.x - gw * 0.5, c_gas.y - gh * 0.5, gw, gh), "АВТО" if auto_gas else "ГАЗ", "gas", LIME, auto_gas, true, "gas"))
	buttons.append(_btn("brake", Rect2(c_brk.x - bw_p * 0.5, c_brk.y - bh_p * 0.5, bw_p, bh_p), "ТОРМ", "stop_car", PEEL, false, true, "brake"))
	buttons.append(_btn("handbrake", Rect2(c_hb.x - bw_p * 0.5, c_hb.y - 36.0 * dp * sc, bw_p, 72.0 * dp * sc), "РУЧН", "park_brake", AQUA, false, true, "handbrake"))
	buttons.append(_btn("nitro", Rect2(c_nitro.x - gw * 0.5, c_nitro.y - 34.0 * dp * sc, gw, 68.0 * dp * sc), "НИТРО", "boost", Color("52e7e8"), false, true, "nitro"))

	if not editing:
		# Quick action bar below the HUD top-right plate
		var qh: float = 48.0 * dp
		var qy: float = 112.0 * dp
		var qg: float = 7.0 * dp
		var right_x: float = w - 26.0 * dp
		var top_items: Array = [
			["pause", 88.0, "ПАУЗА", "tap_pause", LIME],
			["tests", 80.0, "ТЕСТ", "tap_debug", ICE],
			["cam", 74.0, "КАМ", "tap_cam", FG],
			["fix", 74.0, "РЕМ", "tap_fix", FG],
			["reset", 82.0, "СБРОС", "tap_reset", FG],
			["cruise", 76.0, "АВТО", "tap_cruise", LIME if auto_gas else FG],
			["lights", 76.0, "СВЕТ", "tap_lights", FG],
			["photo", 76.0, "ФОТО", "tap_photo", FG],
		]
		for item in top_items:
			var iw: float = float(item[1]) * dp
			right_x -= iw
			buttons.append(_btn(item[0], Rect2(right_x, qy, iw, qh), item[2], item[3], item[4], item[0] == "cruise" and auto_gas, false, ""))
			right_x -= qg

		last_retry = hud.retry_available() if hud.has_method("retry_available") else false
		if last_retry:
			buttons.append(_btn("retry", Rect2(w - 26.0 * dp - 186.0 * dp, qy + qh + 10.0 * dp, 186.0 * dp, 50.0 * dp), "↺ ПОВТОР (T)", "tap_retry", Color("ffcd5e"), false, false, ""))

	queue_redraw()

func _btn(id: String, rect: Rect2, label: String, action: String, accent: Color, solid: bool, hold: bool, group: String) -> Dictionary:
	return {"id": id, "rect": rect, "label": label, "action": action, "accent": accent, "solid": solid, "hold": hold, "group": group}

func _process(_dt: float) -> void:
	if not is_instance_valid(hud) or not is_instance_valid(host) or not host.loaded:
		return
	var cur_mode: String = hud.mode
	var cur_manual: bool = not bool(host.profile.assists.auto)
	var cur_retry: bool = bool(hud.retry_available()) if cur_mode == "drive" and hud.has_method("retry_available") else false
	var cur_sig: String = _pref_sig()
	if cur_mode != last_mode or cur_manual != last_manual or cur_retry != last_retry or cur_sig != last_sig or size != last_size:
		if cur_mode != "drive" and last_mode == "drive" and not editing:
			_release_all()
		_rebuild_layout()

	# Gyroscope steering feed
	if cur_mode == "drive" and not editing and int(_prefs().get("steer_mode", 0)) == 2 and is_instance_valid(host.driver):
		var g := Input.get_gravity()
		if g.length_squared() < 1.0:
			g = Input.get_accelerometer()
		var raw_axis: float = (g.y if absf(g.x) >= absf(g.y) else g.x) - gyro_zero
		var sens: float = float(_prefs().get("steer_sens", 1.0))
		var norm: float = clampf((raw_axis / 4.2) * sens, -1.0, 1.0)
		if absf(norm) < 0.06: norm = 0.0
		_apply_analog_steer(norm)
	elif cur_mode == "drive" and not editing and int(_prefs().get("steer_mode", 0)) == 1 and steer_finger >= 0:
		_apply_analog_steer(steer_value)

	# Refresh Nitro button fill softly if changed meaningfully
	if cur_mode == "drive" and not editing and is_instance_valid(host.driver):
		var n: float = host.driver.nitro
		if absf(n - _last_nitro_draw) > 0.03:
			_last_nitro_draw = n
			queue_redraw()

func _apply_analog_steer(axis: float) -> void:
	if axis < -0.02:
		if not Input.is_action_pressed("left_car"): Input.action_press("left_car", -axis)
		else: Input.action_press("left_car", -axis)
		if Input.is_action_pressed("right_car"): Input.action_release("right_car")
	elif axis > 0.02:
		if not Input.is_action_pressed("right_car"): Input.action_press("right_car", axis)
		else: Input.action_press("right_car", axis)
		if Input.is_action_pressed("left_car"): Input.action_release("left_car")
	else:
		if Input.is_action_pressed("left_car"): Input.action_release("left_car")
		if Input.is_action_pressed("right_car"): Input.action_release("right_car")

func _release_all() -> void:
	for k: String in held_actions.keys():
		if int(held_actions[k]) > 0:
			Input.action_release(k)
	held_actions.clear()
	active_touches.clear()
	steer_finger = -1
	steer_value = 0.0
	if Input.is_action_pressed("left_car"): Input.action_release("left_car")
	if Input.is_action_pressed("right_car"): Input.action_release("right_car")
	if camera_finger >= 0:
		camera_finger = -1
		if is_instance_valid(host.camera):
			host.camera.rotating = false
	queue_redraw()

func _hold_action(action: String, down: bool) -> void:
	if action == "steer_slider":
		return
	var c: int = int(held_actions.get(action, 0))
	if down:
		if c == 0:
			Input.action_press(action)
			if is_instance_valid(host):
				host.vibrate(32 if action == "boost" else 10)
		held_actions[action] = c + 1
	else:
		c = maxi(0, c - 1)
		held_actions[action] = c
		if c == 0:
			Input.action_release(action)

func _hit_button(pos: Vector2) -> int:
	for i in range(buttons.size() - 1, -1, -1):
		if (buttons[i].rect as Rect2).grow(8.0 * dp).has_point(pos):
			return i
	return -1

func _is_hud_plate_point(pos: Vector2) -> bool:
	if not is_instance_valid(hud):
		return false
	var lp: Vector2 = hud.logical(pos)
	if Rect2(1205, 24, 365, 80).has_point(lp):
		return true
	if Rect2(32, 114, 175, 175).has_point(lp):
		return true
	return false

func _trigger_tap(action: String) -> void:
	if is_instance_valid(host): host.vibrate(10)
	match action:
		"ed_save": stop_editor(true)
		"ed_reset":
			var p := _prefs()
			p["custom_pos"] = {}
			p["layout_preset"] = 0
			_rebuild_layout()
		"tap_gyro_cal": calibrate_gyro()
		"tap_cruise":
			var p := _prefs()
			p["auto_gas"] = not bool(p.get("auto_gas", false))
			host.say("АВТОГАЗ", "Включён" if bool(p["auto_gas"]) else "Выключен")
			_rebuild_layout()
		"tap_pause": hud.change("pause")
		"tap_debug": hud.change("debug")
		"tap_photo": hud.change("photo")
		"tap_back":
			if hud.mode == "console": hud.change("drive")
			else: hud.back()
		"tap_snap":
			if hud.photo: hud.photo.capture()
		"tap_cam":
			host.camera.cycle()
			hud.hint_time = 0.0
			host.say("КАМЕРА", FollowCam.LABELS[host.camera.mode])
		"tap_fix": host.repair()
		"tap_reset": host.reset_car()
		"tap_retry": host.retry()
		"tap_lights":
			host.driver.lights_mode = (host.driver.lights_mode + 1) % 3
			host.profile.prefs.lights = host.driver.lights_mode
			host.say("ФАРЫ", ["Авто", "Включены", "Выключены"][host.driver.lights_mode])
		"tap_shift_up":
			if not host.driver.assists.auto: host.driver.shift(1)
		"tap_shift_down":
			if not host.driver.assists.auto: host.driver.shift(-1)

func _assign_steer_from_pos(fid: int, pos: Vector2) -> void:
	var steer_mode: int = int(_prefs().get("steer_mode", 0))
	if steer_mode == 1 and slider_rect.size.x > 1.0:
		var raw: float = (pos.x - slider_rect.get_center().x) / maxf(1.0, slider_rect.size.x * 0.44)
		steer_value = clampf(raw * float(_prefs().get("steer_sens", 1.0)), -1.0, 1.0)
		if absf(steer_value) < 0.05: steer_value = 0.0
		_apply_analog_steer(steer_value)
		queue_redraw()
		return
	var prev: String = active_touches.get(fid, "")
	var next: String = "left_car" if pos.x < steer_rect.get_center().x else "right_car"
	if prev == next:
		return
	if prev == "left_car" or prev == "right_car":
		_hold_action(prev, false)
	active_touches[fid] = next
	_hold_action(next, true)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(host) or not host.loaded or not is_instance_valid(hud):
		return
	var mode: String = hud.mode
	if not editing and mode != "drive" and mode != "photo" and mode != "console":
		return

	if editing:
		if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
			var pos: Vector2 = event.position
			if event.pressed:
				var idx: int = _hit_button(pos)
				if idx >= 0:
					var b: Dictionary = buttons[idx]
					if str(b.group) == "":
						_trigger_tap(str(b.action))
					else:
						drag_group = str(b.group)
						drag_offset = _group_center(drag_group, (b.rect as Rect2).get_center()) - pos
					get_viewport().set_input_as_handled()
			else:
				drag_group = ""
		elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and not drag_group.is_empty():
			_set_group_center(drag_group, event.position + drag_offset)
			_rebuild_layout()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var fid: int = event.index
		var pos: Vector2 = event.position
		if event.pressed:
			var idx: int = _hit_button(pos)
			if idx >= 0:
				var b: Dictionary = buttons[idx]
				if b.hold:
					if mode == "drive" and b.id in ["left", "right", "slider"]:
						steer_finger = fid
						_assign_steer_from_pos(fid, pos)
					else:
						active_touches[fid] = str(b.action)
						_hold_action(str(b.action), true)
						queue_redraw()
				else:
					_trigger_tap(str(b.action))
				get_viewport().set_input_as_handled()
				return
			if mode == "drive" and not _is_hud_plate_point(pos) and camera_finger < 0:
				camera_finger = fid
				host.camera.rotating = true
				get_viewport().set_input_as_handled()
		else:
			if fid == steer_finger:
				steer_finger = -1
				steer_value = 0.0
				if int(_prefs().get("steer_mode", 0)) == 1:
					_apply_analog_steer(0.0)
					queue_redraw()
			if active_touches.has(fid):
				var act: String = str(active_touches[fid])
				active_touches.erase(fid)
				_hold_action(act, false)
				queue_redraw()
				get_viewport().set_input_as_handled()
			elif fid == camera_finger:
				camera_finger = -1
				host.camera.rotating = false
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var fid: int = event.index
		if mode == "drive" and fid == steer_finger:
			_assign_steer_from_pos(fid, event.position)
			get_viewport().set_input_as_handled()
		elif mode == "drive" and fid == camera_finger:
			host.camera.mouse_motion(event.relative)
			get_viewport().set_input_as_handled()
		elif mode == "photo" and not active_touches.has(fid):
			host.camera.mouse_motion(event.relative)
			get_viewport().set_input_as_handled()

func _style(bg: Color, border: Color, bw: int, r: int) -> StyleBoxFlat:
	var key := "%08x_%08x_%d_%d" % [bg.to_rgba32(), border.to_rgba32(), bw, r]
	var sb: StyleBoxFlat = _style_cache.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(r)
		_style_cache[key] = sb
	return sb

func _draw() -> void:
	if buttons.is_empty():
		return
	var opacity: float = clampf(float(_prefs().get("btn_opacity", 0.85)), 0.30, 1.0)
	var held_set: Dictionary = {}
	for v: String in active_touches.values():
		held_set[v] = true
	if editing:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.06, 0.1, 0.45))
		var tip := "ПЕРЕТАСКИВАЙТЕ КНОПКИ ПАЛЬЦЕМ"
		var tp := maxi(14, roundi(20.0 * dp))
		draw_string(BLACK_FONT, Vector2(0, 134.0 * dp), tip, HORIZONTAL_ALIGNMENT_CENTER, size.x, tp, LIME)

	for b: Dictionary in buttons:
		var r: Rect2 = b.rect
		var accent: Color = b.accent
		var is_down: bool = bool(b.hold) and held_set.has(str(b.action))
		var alpha: float = 1.0 if (editing or str(b.id) in ["ed_save", "ed_reset"]) else opacity
		var bg: Color
		var fg: Color
		if bool(b.solid):
			bg = Color(accent.r, accent.g, accent.b, alpha)
			fg = Color(INK.r, INK.g, INK.b, alpha)
		elif is_down:
			bg = Color(accent.r, accent.g, accent.b, minf(1.0, 0.45 * alpha + 0.15))
			fg = INK if accent == LIME else FG
		else:
			bg = Color(GLASS.r, GLASS.g, GLASS.b, GLASS.a * alpha)
			var use_acc: bool = str(b.id) in ["gas", "brake", "handbrake", "nitro", "retry", "pause", "gyro_cal", "ed_reset"]
			fg = Color(accent.r, accent.g, accent.b, alpha) if use_acc else Color(FG.r, FG.g, FG.b, alpha)
		var border_col := Color(accent.r, accent.g, accent.b, (0.95 if (is_down or editing) else 0.48) * alpha)
		draw_style_box(_style(bg, border_col, maxi(1, roundi((3.0 if is_down else 1.5) * dp)), roundi(12.0 * dp)), r)

		# Nitro charge fill bar inside button
		if str(b.id) == "nitro" and is_instance_valid(host.driver):
			var n: float = clampf(host.driver.nitro, 0.0, 1.0)
			var fill_r := Rect2(r.position.x + 6.0 * dp, r.end.y - 10.0 * dp, (r.size.x - 12.0 * dp) * n, 5.0 * dp)
			draw_rect(fill_r, LIME if host.driver.boosting else Color(accent.r, accent.g, accent.b, 0.9 * alpha))

		# Analog steering slider thumb
		if str(b.id) == "slider":
			var cx: float = r.get_center().x + steer_value * r.size.x * 0.42
			var th := Rect2(cx - 18.0 * dp, r.position.y + 8.0 * dp, 36.0 * dp, r.size.y - 16.0 * dp)
			draw_style_box(_style(Color(LIME.r, LIME.g, LIME.b, 0.85 * alpha), Color(INK, alpha), 1, roundi(8.0 * dp)), th)

		var pt: int = maxi(12, roundi((38.0 if str(b.id) in ["left", "right"] and not editing else (26.0 if str(b.id) in ["gas", "brake"] else 15.0)) * dp))
		var font: Font = SLANT_FONT if str(b.id) in ["gas", "brake", "handbrake", "nitro", "photo_snap"] else BLACK_FONT
		var measured: float = font.get_string_size(str(b.label), HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x
		if measured > r.size.x - 14.0 * dp:
			pt = maxi(10, floori(pt * (r.size.x - 14.0 * dp) / measured))
		var base := Vector2(roundf(r.position.x), roundf(r.get_center().y + (font.get_ascent(pt) - font.get_descent(pt)) * 0.5))
		draw_string(font, base, str(b.label), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, pt, fg)

func _exit_tree() -> void:
	_release_all()
