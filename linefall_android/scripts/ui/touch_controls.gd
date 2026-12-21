class_name TouchControls
extends Control

const INK := Color("0b1b29")
const GLASS := Color("081726c4")
const GLASS_HOT := Color("16344ce6")
const PANEL_BG := Color("061422eb")
const LIME := Color("e1ff50")
const PEEL := Color("ff7546")
const AQUA := Color("52e7e8")
const ICE := Color("a6eff5")
const FG := Color("f6f9fc")
const SLANT_FONT: Font = preload("res://art/fonts/OpenSans-ExtraBoldItalic.ttf")
const BLACK_FONT: Font = preload("res://art/fonts/OpenSans-ExtraBold.ttf")

const GROUP_TITLES: Dictionary = {
	"steer": "РУЛЬ",
	"gas": "ГАЗ",
	"brake": "ТОРМОЗ",
	"handbrake": "РУЧНИК",
	"nitro": "НИТРО",
	"rewind": "ПЕРЕМОТКА",
	"pause": "ПАУЗА",
	"tests": "ТЕСТ",
	"cam": "КАМЕРА",
	"fix": "РЕМОНТ",
	"reset": "СБРОС",
	"cruise": "АВТОГАЗ",
	"lights": "СВЕТ",
	"photo": "ФОТО",
	"retry": "ПОВТОР",
	"shift_dn": "ПЕРЕДАЧА −",
	"shift_up": "ПЕРЕДАЧА +",
}

var host: Linefall
var hud: Sheet
var active_touches: Dictionary = {}
var held_actions: Dictionary = {}
var buttons: Array[Dictionary] = []
var camera_finger: int = -1
var steer_finger: int = -1
var steer_value: float = 0.0
var slider_rect := Rect2()
var steer_rect := Rect2()
var gyro_zero: float = 0.0

# Standoff 2-style HUD editor state
var editing: bool = false
var selected_group: String = "gas"
var editor_drag_mode: String = "" # "", "move", "resize", "pinch", "slider_size", "slider_alpha"
var editor_pointer_id: int = -999
var drag_offset := Vector2.ZERO
var resize_start_pos := Vector2.ZERO
var resize_start_scale: float = 1.0
var _resize_sign := Vector2.ONE
var _editor_touches: Dictionary = {}
var _pinch_start_dist: float = 1.0
var _backup_layout: Dictionary = {}
var _backup_preset: int = 0
var _panel_rect := Rect2()
var _panel_controls: Array[Dictionary] = []
var _resize_handle := Rect2()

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
	var p := _prefs()
	_backup_layout = (p.get("custom_layout", {}) as Dictionary).duplicate(true) if p.get("custom_layout") is Dictionary else {}
	_backup_preset = int(p.get("layout_preset", 0))
	editing = true
	selected_group = "gas"
	editor_drag_mode = ""
	editor_pointer_id = -999
	_editor_touches.clear()
	if is_instance_valid(hud) and hud.mode != "drive":
		hud.change("drive")
	get_tree().paused = true
	_rebuild_layout()

func stop_editor(save_now: bool) -> void:
	var p := _prefs()
	if not save_now and not p.is_empty():
		p["custom_layout"] = _backup_layout.duplicate(true)
		p["layout_preset"] = _backup_preset
	editing = false
	editor_drag_mode = ""
	editor_pointer_id = -999
	_editor_touches.clear()
	if save_now and is_instance_valid(host):
		host.save_game()
		host.say("HUD СОХРАНЁН", "Настройки кнопок применены")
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
	return "%d|%.2f|%.2f|%.2f|%s|%s|%d|%s|%s" % [
		int(p.get("steer_mode", 0)),
		float(p.get("btn_scale", 1.0)),
		float(p.get("btn_opacity", 0.85)),
		float(p.get("steer_sens", 1.0)),
		str(p.get("swap_sides", false)),
		str(p.get("auto_gas", false)),
		int(p.get("layout_preset", 0)),
		str(editing),
		selected_group,
	]

func _preset_mult() -> float:
	var preset: int = int(_prefs().get("layout_preset", 0))
	if preset == 1: return 0.84
	if preset == 2: return 1.15
	return 1.0

func _layout_dict() -> Dictionary:
	var p := _prefs()
	if not (p.get("custom_layout") is Dictionary):
		p["custom_layout"] = {}
	return p["custom_layout"]

func _get_item_cfg(group: String, def_pos: Vector2) -> Dictionary:
	var p := _prefs()
	var base_sc: float = clampf(float(p.get("btn_scale", 1.0)), 0.70, 1.40) * _preset_mult()
	var base_op: float = clampf(float(p.get("btn_opacity", 0.85)), 0.25, 1.0)
	var pos := def_pos
	var sc: float = base_sc
	var op: float = base_op
	var custom: Variant = p.get("custom_layout", {})
	if custom is Dictionary and custom.has(group):
		var arr: Variant = custom[group]
		if arr is Array and arr.size() >= 2:
			pos = Vector2(clampf(float(arr[0]), 0.04, 0.96) * size.x, clampf(float(arr[1]), 0.06, 0.94) * size.y)
		if arr is Array and arr.size() >= 3:
			sc = clampf(float(arr[2]), 0.50, 2.20)
		if arr is Array and arr.size() >= 4:
			op = clampf(float(arr[3]), 0.20, 1.0)
	elif int(p.get("layout_preset", 0)) == 3:
		var old: Variant = p.get("custom_pos", {})
		if old is Dictionary and old.has(group):
			var oarr: Variant = old[group]
			if oarr is Array and oarr.size() == 2:
				pos = Vector2(clampf(float(oarr[0]), 0.04, 0.96) * size.x, clampf(float(oarr[1]), 0.06, 0.94) * size.y)
	return {"pos": pos, "scale": sc, "opacity": op}

func _set_item_cfg(group: String, pos: Vector2, sc: float, op: float) -> void:
	var p := _prefs()
	if p.is_empty(): return
	var d := _layout_dict()
	d[group] = [
		clampf(pos.x / maxf(1.0, size.x), 0.04, 0.96),
		clampf(pos.y / maxf(1.0, size.y), 0.06, 0.94),
		clampf(sc, 0.50, 2.20),
		clampf(op, 0.20, 1.0),
	]
	p["layout_preset"] = 3

func _ensure_selected_cfg() -> Dictionary:
	for b: Dictionary in buttons:
		if str(b.group) == selected_group:
			return _get_item_cfg(selected_group, (b.def_pos as Vector2))
	return _get_item_cfg(selected_group, size * 0.5)

func _selected_def_pos() -> Vector2:
	for b: Dictionary in buttons:
		if str(b.group) == selected_group:
			return b.def_pos as Vector2
	return size * 0.5

func _rebuild_layout() -> void:
	buttons.clear()
	_panel_controls.clear()
	_resize_handle = Rect2()
	_style_cache.clear()
	var w: float = size.x
	var h: float = size.y
	if w <= 10.0 or h <= 10.0:
		return
	last_size = size
	var p := _prefs()
	var steer_mode: int = int(p.get("steer_mode", 0))
	var swap: bool = bool(p.get("swap_sides", false))
	var auto_gas: bool = bool(p.get("auto_gas", false))
	var base_sc: float = clampf(float(p.get("btn_scale", 1.0)), 0.70, 1.40) * _preset_mult()
	last_sig = _pref_sig()
	dp = clampf(h / 900.0, 0.55, 2.2)

	var m: float = (22.0 if int(p.get("layout_preset", 0)) == 1 else (36.0 if int(p.get("layout_preset", 0)) == 2 else 26.0)) * dp
	var mode: String = hud.mode if is_instance_valid(hud) else "drive"
	last_mode = mode

	if not editing and mode == "console":
		buttons.append(_btn("close_console", Rect2(w - m - 170.0 * dp, m, 170.0 * dp, 58.0 * dp), "ЗАКРЫТЬ", "tap_back", PEEL, false, false, "", Vector2.ZERO, 1.0, 1.0))
		queue_redraw()
		return
	if not editing and mode == "photo":
		var bw: float = 130.0 * dp
		var bh: float = 60.0 * dp
		buttons.append(_btn("photo_back", Rect2(m, m, bw, bh), "НАЗАД", "tap_back", GLASS_HOT, false, false, "", Vector2.ZERO, 1.0, 1.0))
		buttons.append(_btn("photo_snap", Rect2(w - m - bw * 1.15, h - m - bh * 1.2, bw * 1.15, bh * 1.2), "СНИМОК", "tap_snap", LIME, true, false, "", Vector2.ZERO, 1.0, 1.0))
		buttons.append(_btn("photo_up", Rect2(w - m - 84.0 * dp, h - m - 230.0 * dp, 84.0 * dp, 64.0 * dp), "▲", "photo_up", GLASS_HOT, false, true, "", Vector2.ZERO, 1.0, 1.0))
		buttons.append(_btn("photo_down", Rect2(w - m - 84.0 * dp, h - m - 156.0 * dp, 84.0 * dp, 64.0 * dp), "▼", "photo_down", GLASS_HOT, false, true, "", Vector2.ZERO, 1.0, 1.0))
		var pad: float = 92.0 * dp
		var bx: float = m + 10.0 * dp
		var by: float = h - m - pad * 2.0 - 14.0 * dp
		buttons.append(_btn("p_fwd", Rect2(bx + pad, by, pad, pad), "▲", "gas", GLASS_HOT, false, true, "", Vector2.ZERO, 1.0, 1.0))
		buttons.append(_btn("p_back", Rect2(bx + pad, by + pad + 12.0 * dp, pad, pad), "▼", "stop_car", GLASS_HOT, false, true, "", Vector2.ZERO, 1.0, 1.0))
		buttons.append(_btn("p_left", Rect2(bx, by + pad + 12.0 * dp, pad, pad), "◀", "left_car", GLASS_HOT, false, true, "", Vector2.ZERO, 1.0, 1.0))
		buttons.append(_btn("p_right", Rect2(bx + pad * 2.0, by + pad + 12.0 * dp, pad, pad), "▶", "right_car", GLASS_HOT, false, true, "", Vector2.ZERO, 1.0, 1.0))
		queue_redraw()
		return
	if not editing and (mode != "drive" or not is_instance_valid(hud) or not hud.show_ui):
		queue_redraw()
		return

	var gap0: float = 14.0 * dp * base_sc
	var def_steer_x: float = (w - m - 140.0 * dp * base_sc - gap0 * 0.5) if swap else (m + 140.0 * dp * base_sc + gap0 * 0.5)
	var def_steer := Vector2(def_steer_x, h - m - 76.0 * dp * base_sc)
	var def_gas_x: float = (m + 72.0 * dp * base_sc) if swap else (w - m - 72.0 * dp * base_sc)
	var def_gas := Vector2(def_gas_x, h - m - 106.0 * dp * base_sc)
	var def_brk_x: float = (m + 144.0 * dp * base_sc + gap0 + 59.0 * dp * base_sc) if swap else (w - m - 144.0 * dp * base_sc - gap0 - 59.0 * dp * base_sc)
	var def_brk := Vector2(def_brk_x, h - m - 76.0 * dp * base_sc)
	var def_hb := Vector2(def_brk_x, h - m - 152.0 * dp * base_sc - gap0 - 36.0 * dp * base_sc)
	var def_nitro := Vector2(def_gas_x, h - m - 212.0 * dp * base_sc - gap0 - 36.0 * dp * base_sc)
	var def_rw := Vector2(def_steer_x - (63.0 * dp * base_sc if not swap else -63.0 * dp * base_sc), h - m - 152.0 * dp * base_sc - gap0 - 28.0 * dp * base_sc)

	# Steering group (per-button scale & opacity!)
	var cs := _get_item_cfg("steer", def_steer)
	var ssc: float = cs.scale
	var sw: float = 140.0 * dp * ssc
	var sh: float = 152.0 * dp * ssc
	var sgap: float = 14.0 * dp * ssc
	var sp: Vector2 = cs.pos
	slider_rect = Rect2()
	steer_rect = Rect2()
	if steer_mode == 0 or editing:
		var r_left := Rect2(sp.x - sw - sgap * 0.5, sp.y - sh * 0.5, sw, sh)
		var r_right := Rect2(sp.x + sgap * 0.5, sp.y - sh * 0.5, sw, sh)
		steer_rect = r_left.merge(r_right).grow(20.0 * dp)
		buttons.append(_btn("left", r_left, "РУЛЬ ◀" if editing else "◀", "left_car", FG, false, true, "steer", def_steer, ssc, cs.opacity))
		buttons.append(_btn("right", r_right, "▶", "right_car", FG, false, true, "steer", def_steer, ssc, cs.opacity))
	elif steer_mode == 1:
		var bar_w: float = sw * 2.0 + sgap
		var bar_h: float = 112.0 * dp * ssc
		slider_rect = Rect2(sp.x - bar_w * 0.5, sp.y - bar_h * 0.5, bar_w, bar_h)
		buttons.append(_btn("slider", slider_rect, "◀   РУЛЬ   ▶", "steer_slider", ICE, false, true, "steer", def_steer, ssc, cs.opacity))
	else:
		var gw_c: float = 156.0 * dp * ssc
		var gh_c: float = 56.0 * dp * ssc
		buttons.append(_btn("gyro_cal", Rect2(sp.x - gw_c * 0.5, sp.y - gh_c * 0.5, gw_c, gh_c), "КАЛИБР ГИРО", "tap_gyro_cal", AQUA, false, false, "steer", def_steer, ssc, cs.opacity))

	# Rewind
	var crw := _get_item_cfg("rewind", def_rw)
	var rw_w: float = 126.0 * dp * crw.scale
	var rw_h: float = 54.0 * dp * crw.scale
	buttons.append(_btn("rewind", Rect2(crw.pos.x - rw_w * 0.5, crw.pos.y - rw_h * 0.5, rw_w, rw_h), "« ПЕРЕМОТ", "rewind", ICE, false, true, "rewind", def_rw, crw.scale, crw.opacity))

	# Manual shift buttons (independently draggable in editor!)
	last_manual = is_instance_valid(host.profile) and not bool(host.profile.assists.auto)
	if last_manual:
		var def_sd := def_rw + Vector2(115.0 * dp * base_sc, 0.0)
		var def_su := def_sd + Vector2(90.0 * dp * base_sc, 0.0)
		var csd := _get_item_cfg("shift_dn", def_sd)
		var csu := _get_item_cfg("shift_up", def_su)
		buttons.append(_btn("shift_dn", Rect2(csd.pos.x - 39.0 * dp * csd.scale, csd.pos.y - 27.0 * dp * csd.scale, 78.0 * dp * csd.scale, 54.0 * dp * csd.scale), "Q −", "tap_shift_down", AQUA, false, false, "shift_dn", def_sd, csd.scale, csd.opacity))
		buttons.append(_btn("shift_up", Rect2(csu.pos.x - 42.0 * dp * csu.scale, csu.pos.y - 27.0 * dp * csu.scale, 84.0 * dp * csu.scale, 54.0 * dp * csu.scale), "E +", "tap_shift_up", LIME, false, false, "shift_up", def_su, csu.scale, csu.opacity))

	# Gas, Brake, Handbrake, Nitro (each independently sized & placed!)
	var cg := _get_item_cfg("gas", def_gas)
	var gw: float = 144.0 * dp * cg.scale
	var gh: float = 212.0 * dp * cg.scale
	buttons.append(_btn("gas", Rect2(cg.pos.x - gw * 0.5, cg.pos.y - gh * 0.5, gw, gh), "АВТО" if auto_gas else "ГАЗ", "gas", LIME, auto_gas, true, "gas", def_gas, cg.scale, cg.opacity))

	var cb := _get_item_cfg("brake", def_brk)
	var bw_p: float = 118.0 * dp * cb.scale
	var bh_p: float = 152.0 * dp * cb.scale
	buttons.append(_btn("brake", Rect2(cb.pos.x - bw_p * 0.5, cb.pos.y - bh_p * 0.5, bw_p, bh_p), "ТОРМ", "stop_car", PEEL, false, true, "brake", def_brk, cb.scale, cb.opacity))

	var chb := _get_item_cfg("handbrake", def_hb)
	var hb_w: float = 118.0 * dp * chb.scale
	var hb_h: float = 72.0 * dp * chb.scale
	buttons.append(_btn("handbrake", Rect2(chb.pos.x - hb_w * 0.5, chb.pos.y - hb_h * 0.5, hb_w, hb_h), "РУЧН", "park_brake", AQUA, false, true, "handbrake", def_hb, chb.scale, chb.opacity))

	var cn := _get_item_cfg("nitro", def_nitro)
	var ni_w: float = 144.0 * dp * cn.scale
	var ni_h: float = 68.0 * dp * cn.scale
	buttons.append(_btn("nitro", Rect2(cn.pos.x - ni_w * 0.5, cn.pos.y - ni_h * 0.5, ni_w, ni_h), "НИТРО", "boost", Color("52e7e8"), false, true, "nitro", def_nitro, cn.scale, cn.opacity))

	# Top quick buttons (EVERY single one independently movable & resizable in editor!)
	var qh: float = 48.0 * dp
	var qy: float = 136.0 * dp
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
		var s_def: float = clampf(base_sc, 0.70, 1.20)
		var iw_s: float = float(item[1]) * dp * s_def
		var def_p := Vector2(right_x - iw_s * 0.5, qy)
		right_x -= iw_s + qg
		var key_i: String = str(item[0])
		var ci := _get_item_cfg(key_i, def_p)
		var s_i: float = clampf(ci.scale, 0.50, 2.20) if _layout_dict().has(key_i) else s_def
		var rw_i: float = float(item[1]) * dp * s_i
		var rh_i: float = qh * s_i
		buttons.append(_btn(key_i, Rect2(ci.pos.x - rw_i * 0.5, ci.pos.y - rh_i * 0.5, rw_i, rh_i), str(item[2]), str(item[3]), item[4], key_i == "cruise" and auto_gas, false, key_i, def_p, s_i, ci.opacity))

	last_retry = hud.retry_available() if hud.has_method("retry_available") else false
	if last_retry or editing:
		var s_rt_def: float = clampf(base_sc, 0.70, 1.20)
		var def_rt := Vector2(w - 26.0 * dp - 93.0 * dp * s_rt_def, qy + qh * s_rt_def * 0.5 + 12.0 * dp + 25.0 * dp * s_rt_def)
		var crt := _get_item_cfg("retry", def_rt)
		var s_rt: float = clampf(crt.scale, 0.50, 2.20) if _layout_dict().has("retry") else s_rt_def
		var rt_w: float = 186.0 * dp * s_rt
		var rt_h: float = 50.0 * dp * s_rt
		buttons.append(_btn("retry", Rect2(crt.pos.x - rt_w * 0.5, crt.pos.y - rt_h * 0.5, rt_w, rt_h), "↺ ПОВТОР", "tap_retry", Color("ffcd5e"), false, false, "retry", def_rt, s_rt, crt.opacity))

	# Build Standoff 2-style floating inspector panel when editing
	if editing:
		var sel_rect := _selected_bounds()
		if sel_rect.size.x > 1.0:
			# Place resize handle on the corner facing inward toward screen center so it's never trapped at a screen edge
			var hx_left: bool = sel_rect.get_center().x > w * 0.5
			var hy_top: bool = sel_rect.get_center().y > h * 0.5
			_resize_sign = Vector2(-1.0 if hx_left else 1.0, -1.0 if hy_top else 1.0)
			var corner := Vector2(sel_rect.position.x if hx_left else sel_rect.end.x, sel_rect.position.y if hy_top else sel_rect.end.y)
			var hs: float = 48.0 * dp
			var rx: float = clampf(corner.x - hs * 0.5, 6.0 * dp, w - hs - 6.0 * dp)
			var ry: float = clampf(corner.y - hs * 0.5, 6.0 * dp, h - hs - 6.0 * dp)
			_resize_handle = Rect2(rx, ry, hs, hs)
		var pw: float = minf(w - 28.0 * dp, 800.0 * dp)
		var ph: float = 206.0 * dp
		var px: float = (w - pw) * 0.5
		# Smart flip: put panel at bottom if selected button is in top half, else top
		var py: float = (h - ph - 18.0 * dp) if sel_rect.get_center().y < h * 0.48 else 18.0 * dp
		_panel_rect = Rect2(px, py, pw, ph)
		var row_y1: float = py + 44.0 * dp
		var row_y2: float = py + 98.0 * dp
		var row_y3: float = py + 150.0 * dp
		var row_h: float = 46.0 * dp
		var lbl_w: float = 112.0 * dp
		var pm_w: float = 56.0 * dp
		var sl_x: float = px + lbl_w + pm_w + 14.0 * dp
		var sl_w: float = pw - lbl_w - pm_w * 2.0 - 46.0 * dp
		_panel_controls = [
			{"id": "sz_dec", "rect": Rect2(px + lbl_w + 6.0 * dp, row_y1, pm_w, row_h), "label": "−"},
			{"id": "sl_size", "rect": Rect2(sl_x, row_y1, sl_w, row_h), "label": ""},
			{"id": "sz_inc", "rect": Rect2(sl_x + sl_w + 8.0 * dp, row_y1, pm_w, row_h), "label": "+"},
			{"id": "op_dec", "rect": Rect2(px + lbl_w + 6.0 * dp, row_y2, pm_w, row_h), "label": "−"},
			{"id": "sl_alpha", "rect": Rect2(sl_x, row_y2, sl_w, row_h), "label": ""},
			{"id": "op_inc", "rect": Rect2(sl_x + sl_w + 8.0 * dp, row_y2, pm_w, row_h), "label": "+"},
		]
		var bw_e: float = (pw - 52.0 * dp) / 4.0
		_panel_controls.append({"id": "ed_save", "rect": Rect2(px + 14.0 * dp, row_y3, bw_e, 44.0 * dp), "label": "СОХРАНИТЬ", "accent": LIME, "solid": true})
		_panel_controls.append({"id": "ed_reset_one", "rect": Rect2(px + 22.0 * dp + bw_e, row_y3, bw_e, 44.0 * dp), "label": "СБРОС КНОПКИ", "accent": AQUA, "solid": false})
		_panel_controls.append({"id": "ed_reset_all", "rect": Rect2(px + 30.0 * dp + bw_e * 2.0, row_y3, bw_e, 44.0 * dp), "label": "СБРОС ВСЁ", "accent": PEEL, "solid": false})
		_panel_controls.append({"id": "ed_cancel", "rect": Rect2(px + 38.0 * dp + bw_e * 3.0, row_y3, bw_e, 44.0 * dp), "label": "ОТМЕНА", "accent": FG, "solid": false})

	queue_redraw()

func _selected_bounds() -> Rect2:
	var combined := Rect2()
	var found := false
	for b: Dictionary in buttons:
		if str(b.group) == selected_group:
			combined = b.rect if not found else combined.merge(b.rect)
			found = true
	return combined

func _btn(id: String, rect: Rect2, label: String, action: String, accent: Color, solid: bool, hold: bool, group: String, def_pos: Vector2, sc: float, op: float) -> Dictionary:
	return {"id": id, "rect": rect, "label": label, "action": action, "accent": accent, "solid": solid, "hold": hold, "group": group, "def_pos": def_pos, "scale": sc, "opacity": op}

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

	if cur_mode == "drive" and not editing and is_instance_valid(host.driver):
		var n: float = host.driver.nitro
		if absf(n - _last_nitro_draw) > 0.03:
			_last_nitro_draw = n
			queue_redraw()

func _apply_analog_steer(axis: float) -> void:
	if axis < -0.02:
		Input.action_press("left_car", -axis)
		if Input.is_action_pressed("right_car"): Input.action_release("right_car")
	elif axis > 0.02:
		Input.action_press("right_car", axis)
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

func _apply_slider_at(kind: String, pos: Vector2) -> void:
	for c: Dictionary in _panel_controls:
		if str(c.id) == kind:
			var r: Rect2 = c.rect
			var t: float = clampf((pos.x - r.position.x) / maxf(1.0, r.size.x), 0.0, 1.0)
			var cfg := _ensure_selected_cfg()
			if kind == "sl_size":
				_set_item_cfg(selected_group, cfg.pos, lerpf(0.50, 2.20, t), cfg.opacity)
			else:
				_set_item_cfg(selected_group, cfg.pos, cfg.scale, lerpf(0.20, 1.0, t))
			_rebuild_layout()
			return

func _handle_editor_press(pos: Vector2, pid: int) -> bool:
	# 1. Floating inspector panel buttons / sliders
	for c: Dictionary in _panel_controls:
		var r: Rect2 = c.rect
		if r.grow(10.0 * dp).has_point(pos):
			var cid: String = str(c.id)
			var cfg := _ensure_selected_cfg()
			match cid:
				"ed_save": stop_editor(true)
				"ed_cancel": stop_editor(false)
				"ed_reset_one":
					_layout_dict().erase(selected_group)
					_rebuild_layout()
				"ed_reset_all":
					var p := _prefs()
					p["custom_layout"] = {}
					p["custom_pos"] = {}
					p["layout_preset"] = 0
					_rebuild_layout()
				"sz_dec":
					_set_item_cfg(selected_group, cfg.pos, snappedf(cfg.scale - 0.10, 0.05), cfg.opacity)
					_rebuild_layout()
				"sz_inc":
					_set_item_cfg(selected_group, cfg.pos, snappedf(cfg.scale + 0.10, 0.05), cfg.opacity)
					_rebuild_layout()
				"op_dec":
					_set_item_cfg(selected_group, cfg.pos, cfg.scale, snappedf(cfg.opacity - 0.10, 0.05))
					_rebuild_layout()
				"op_inc":
					_set_item_cfg(selected_group, cfg.pos, cfg.scale, snappedf(cfg.opacity + 0.10, 0.05))
					_rebuild_layout()
				"sl_size":
					editor_drag_mode = "slider_size"
					editor_pointer_id = pid
					_apply_slider_at("sl_size", pos)
				"sl_alpha":
					editor_drag_mode = "slider_alpha"
					editor_pointer_id = pid
					_apply_slider_at("sl_alpha", pos)
			return true

	# Swallow taps elsewhere on panel background
	if _panel_rect.has_point(pos):
		return true

	# 2. Corner resize handle on selected button
	if _resize_handle.size.x > 1.0 and _resize_handle.grow(14.0 * dp).has_point(pos):
		var cfg := _ensure_selected_cfg()
		editor_drag_mode = "resize"
		editor_pointer_id = pid
		resize_start_pos = pos
		resize_start_scale = cfg.scale
		return true

	# 3. Tap / drag any control button
	var idx: int = _hit_button(pos)
	if idx >= 0:
		var b: Dictionary = buttons[idx]
		var g: String = str(b.group)
		if not g.is_empty():
			selected_group = g
			var cfg := _get_item_cfg(g, b.def_pos as Vector2)
			drag_offset = (cfg.pos as Vector2) - pos
			editor_drag_mode = "move"
			editor_pointer_id = pid
			_rebuild_layout()
			return true
	return true

func _handle_editor_drag(pos: Vector2, pid: int) -> bool:
	if editor_drag_mode.is_empty() or pid != editor_pointer_id:
		return false
	var cfg := _ensure_selected_cfg()
	if editor_drag_mode == "move":
		_set_item_cfg(selected_group, pos + drag_offset, cfg.scale, cfg.opacity)
		_rebuild_layout()
	elif editor_drag_mode == "resize":
		var d := (pos - resize_start_pos) * _resize_sign
		var delta: float = (d.x + d.y) / (180.0 * dp)
		_set_item_cfg(selected_group, cfg.pos, clampf(resize_start_scale + delta, 0.50, 2.20), cfg.opacity)
		_rebuild_layout()
	elif editor_drag_mode == "slider_size":
		_apply_slider_at("sl_size", pos)
	elif editor_drag_mode == "slider_alpha":
		_apply_slider_at("sl_alpha", pos)
	return true

func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(host) or not host.loaded or not is_instance_valid(hud):
		return
	var mode: String = hud.mode
	if not editing and mode != "drive" and mode != "photo" and mode != "console":
		return

	if editing:
		if event is InputEventScreenTouch:
			if event.pressed:
				_editor_touches[event.index] = event.position
				if _editor_touches.size() == 2 and editor_drag_mode not in ["slider_size", "slider_alpha"] and not _panel_rect.has_point(event.position):
					var pts := _editor_touches.values()
					_pinch_start_dist = maxf(24.0 * dp, (pts[0] as Vector2).distance_to(pts[1] as Vector2))
					resize_start_scale = _ensure_selected_cfg().scale
					editor_drag_mode = "pinch"
					editor_pointer_id = -999
				else:
					_handle_editor_press(event.position, event.index)
			else:
				_editor_touches.erase(event.index)
				if editor_drag_mode == "pinch" and _editor_touches.size() < 2:
					editor_drag_mode = ""
					editor_pointer_id = -999
				elif event.index == editor_pointer_id:
					editor_drag_mode = ""
					editor_pointer_id = -999
			get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			_editor_touches[event.index] = event.position
			if editor_drag_mode == "pinch" and _editor_touches.size() >= 2:
				var pts := _editor_touches.values()
				var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				var cfg := _ensure_selected_cfg()
				_set_item_cfg(selected_group, cfg.pos, clampf(resize_start_scale * (dist / maxf(1.0, _pinch_start_dist)), 0.50, 2.20), cfg.opacity)
				_rebuild_layout()
			else:
				_handle_editor_drag(event.position, event.index)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			# Ignore touch-emulated mouse events so they don't double-tap +/- or clobber editor_pointer_id!
			if event.device != InputEvent.DEVICE_ID_EMULATION:
				if event.pressed:
					_handle_editor_press(event.position, -1)
				elif editor_pointer_id == -1:
					editor_drag_mode = ""
					editor_pointer_id = -999
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			if event.device != InputEvent.DEVICE_ID_EMULATION:
				_handle_editor_drag(event.position, -1)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var fid: int = event.index
		var pos: Vector2 = event.position
		if event.pressed:
			var idx: int = _hit_button(pos)
			if idx >= 0:
				var b: Dictionary = buttons[idx]
				if bool(b.hold):
					if mode == "drive" and str(b.id) in ["left", "right", "slider"]:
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
	var held_set: Dictionary = {}
	for v: String in active_touches.values():
		held_set[v] = true

	if editing:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.42))
		# Subtle center crosshair guides for clean symmetry alignment
		draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), Color(LIME.r, LIME.g, LIME.b, 0.22), 1.5)
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(LIME.r, LIME.g, LIME.b, 0.16), 1.0)

	for b: Dictionary in buttons:
		var r: Rect2 = b.rect
		var accent: Color = b.accent
		var is_down: bool = bool(b.hold) and held_set.has(str(b.action))
		var is_sel: bool = editing and str(b.group) == selected_group
		var alpha: float = maxf(0.45, float(b.opacity)) if editing else float(b.opacity)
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
			var use_acc: bool = str(b.id) in ["gas", "brake", "handbrake", "nitro", "retry", "pause", "gyro_cal"]
			fg = Color(accent.r, accent.g, accent.b, alpha) if use_acc else Color(FG.r, FG.g, FG.b, alpha)
		var border_col := LIME if is_sel else Color(accent.r, accent.g, accent.b, (0.9 if (is_down or editing) else 0.48) * alpha)
		draw_style_box(_style(bg, border_col, maxi(1, roundi((3.5 if (is_down or is_sel) else 1.5) * dp)), roundi(12.0 * dp)), r)

		if str(b.id) == "nitro" and is_instance_valid(host.driver):
			var n: float = clampf(host.driver.nitro, 0.0, 1.0)
			var fill_r := Rect2(r.position.x + 6.0 * dp, r.end.y - 10.0 * dp, (r.size.x - 12.0 * dp) * n, 5.0 * dp)
			draw_rect(fill_r, LIME if host.driver.boosting else Color(accent.r, accent.g, accent.b, 0.9 * alpha))

		if str(b.id) == "slider":
			var cx: float = r.get_center().x + steer_value * r.size.x * 0.42
			var th := Rect2(cx - 18.0 * dp, r.position.y + 8.0 * dp, 36.0 * dp, r.size.y - 16.0 * dp)
			draw_style_box(_style(Color(LIME.r, LIME.g, LIME.b, 0.85 * alpha), Color(INK, alpha), 1, roundi(8.0 * dp)), th)

		var btn_sc: float = clampf(float(b.scale), 0.5, 2.2)
		var pt: int = maxi(11, roundi((34.0 if str(b.id) in ["left", "right"] and not editing else (24.0 if str(b.id) in ["gas", "brake"] else 15.0)) * dp * minf(btn_sc, 1.6)))
		var font: Font = SLANT_FONT if str(b.id) in ["gas", "brake", "handbrake", "nitro", "photo_snap"] else BLACK_FONT
		var measured: float = font.get_string_size(str(b.label), HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x
		if measured > r.size.x - 10.0 * dp:
			pt = maxi(9, floori(pt * (r.size.x - 10.0 * dp) / maxf(1.0, measured)))
		var base := Vector2(roundf(r.position.x), roundf(r.get_center().y + (font.get_ascent(pt) - font.get_descent(pt)) * 0.5))
		draw_string(font, base, str(b.label), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, pt, fg)

	if editing:
		var sb := _selected_bounds()
		if sb.size.x > 1.0:
			draw_rect(sb.grow(4.0 * dp), LIME, false, 2.5 * dp)
			# Corner resize grip handle (geometric diagonal double-arrow matching inward corner)
			draw_style_box(_style(LIME, INK, 2, roundi(12.0 * dp)), _resize_handle)
			var hc := _resize_handle.get_center()
			var off := 10.5 * dp
			var arm := 7.5 * dp
			var lw := 3.0 * dp
			var sx := _resize_sign.x
			var sy := _resize_sign.y
			var p0 := hc + Vector2(-off * sx, -off * sy)
			var p1 := hc + Vector2(off * sx, off * sy)
			draw_line(p0, p1, INK, lw, true)
			draw_line(p0, p0 + Vector2(arm * sx, 0.0), INK, lw, true)
			draw_line(p0, p0 + Vector2(0.0, arm * sy), INK, lw, true)
			draw_line(p1, p1 + Vector2(-arm * sx, 0.0), INK, lw, true)
			draw_line(p1, p1 + Vector2(0.0, -arm * sy), INK, lw, true)

		# Floating Standoff 2-style inspector panel
		draw_style_box(_style(PANEL_BG, Color(LIME.r, LIME.g, LIME.b, 0.7), 2, roundi(14.0 * dp)), _panel_rect)
		var cfg := _ensure_selected_cfg()
		var gtitle: String = str(GROUP_TITLES.get(selected_group, selected_group.to_upper()))
		var hdr := "%s   ·   РАЗМЕР %d%%   ·   ПРОЗР. %d%%" % [gtitle, roundi(cfg.scale * 100.0), roundi(cfg.opacity * 100.0)]
		draw_string(BLACK_FONT, Vector2(_panel_rect.position.x + 18.0 * dp, _panel_rect.position.y + 28.0 * dp), hdr, HORIZONTAL_ALIGNMENT_LEFT, _panel_rect.size.x - 36.0 * dp, roundi(17.0 * dp), LIME)
		draw_string(BLACK_FONT, Vector2(_panel_rect.position.x + 18.0 * dp, _panel_rect.position.y + 73.0 * dp), "РАЗМЕР", HORIZONTAL_ALIGNMENT_LEFT, 108.0 * dp, roundi(15.0 * dp), FG)
		draw_string(BLACK_FONT, Vector2(_panel_rect.position.x + 18.0 * dp, _panel_rect.position.y + 127.0 * dp), "ПРОЗР.", HORIZONTAL_ALIGNMENT_LEFT, 108.0 * dp, roundi(15.0 * dp), FG)

		for c: Dictionary in _panel_controls:
			var r: Rect2 = c.rect
			var cid: String = str(c.id)
			if cid == "sl_size" or cid == "sl_alpha":
				var t: float = clampf((cfg.scale - 0.50) / 1.70, 0.0, 1.0) if cid == "sl_size" else clampf((cfg.opacity - 0.20) / 0.80, 0.0, 1.0)
				var track := Rect2(r.position.x, r.get_center().y - 6.0 * dp, r.size.x, 12.0 * dp)
				draw_style_box(_style(Color("203647"), Color("3e5f76"), 1, roundi(6.0 * dp)), track)
				var fill_t := Rect2(track.position.x, track.position.y, track.size.x * t, track.size.y)
				draw_style_box(_style(LIME if cid == "sl_size" else AQUA, Color(0, 0, 0, 0), 0, roundi(6.0 * dp)), fill_t)
				var kx: float = track.position.x + track.size.x * t
				var knob := Rect2(kx - 16.0 * dp, r.get_center().y - 16.0 * dp, 32.0 * dp, 32.0 * dp)
				draw_style_box(_style(FG, INK, 2, roundi(16.0 * dp)), knob)
			elif cid in ["sz_dec", "sz_inc", "op_dec", "op_inc"]:
				draw_style_box(_style(Color("1c3548"), Color(ICE.r, ICE.g, ICE.b, 0.55), 1, roundi(8.0 * dp)), r)
				draw_string(BLACK_FONT, Vector2(r.position.x, r.get_center().y + 7.0 * dp), str(c.label), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, roundi(22.0 * dp), FG)
			else:
				var acc: Color = c.accent
				var solid: bool = bool(c.solid)
				draw_style_box(_style(acc if solid else Color("172f40"), acc, 2, roundi(9.0 * dp)), r)
				var pt_e: int = roundi(14.0 * dp)
				var lw: float = BLACK_FONT.get_string_size(str(c.label), HORIZONTAL_ALIGNMENT_LEFT, -1, pt_e).x
				if lw > r.size.x - 10.0 * dp:
					pt_e = maxi(10, floori(pt_e * (r.size.x - 10.0 * dp) / maxf(1.0, lw)))
				draw_string(BLACK_FONT, Vector2(r.position.x, r.get_center().y + 5.0 * dp), str(c.label), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, pt_e, INK if solid else acc)

func _exit_tree() -> void:
	_release_all()
