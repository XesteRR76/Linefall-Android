class_name Sheet
extends Control

const INK: = Color("0b1b29")
const DEEP: = Color("07121f")
const GLASS: = Color("0b1b29dc")
const PANEL: = Color("132737")
const FG: = Color("f6f9fc")
const ASH: = Color("a6bfd0")
const LIME: = Color("e1ff50")
const PEEL: = Color("ff7546")
const AQUA: = Color("52e7e8")
const ICE: = Color("a6eff5")
const HAZE: = Color("c4dce724")
const PALE: = Color("c3d7e1")
const DIM: = Color("07162999")
const WHITE: = Color.WHITE
const BODY: Font = preload("res://art/fonts/OpenSans-Regular.ttf")
const BOLD: Font = preload("res://art/fonts/OpenSans-Bold.ttf")
const BLACK: Font = preload("res://art/fonts/OpenSans-ExtraBold.ttf")
const SLANT: Font = preload("res://art/fonts/OpenSans-ExtraBoldItalic.ttf")
const MARK: Texture2D = preload("res://art/linefall.svg")
const RIGHT: = HORIZONTAL_ALIGNMENT_RIGHT
const CENTER: = HORIZONTAL_ALIGNMENT_CENTER
const LEFT: = HORIZONTAL_ALIGNMENT_LEFT
const PAGE: = Vector2(1600, 900)
const AXIS: = Vector2(800, 450)
const ASSIST_NAMES: Dictionary = {"tcs": "Антипробуксовка", "esc": "Стабилизация", "abs": "АБС", "steer": "Помощь рулём", "auto": "Коробка передач", "line": "Линия торможения"}
const SURF_COLORS: = ["eaf3fb", "dde7f2", "ffa563", "ffc684", "badf7d", "f5ddae", "7ae1fc"]
var host: Linefall
var user: RoadProfile
var nav: Navigator
var weather: Climate
var events: RoadEvents
var cam: FollowCam
var atlas: RoadAtlas
var margin: = Vector2.ZERO
var unit: = 1.0
var mode: = "drive"
var cursor: = 0
var page: = 0
var subindex: = 0
var elapsed: = 0.0
var show_ui: = true
var paused_from: = "drive"
var mouse: = Vector2(-1.0, -1.0)
var hit_zones: Array[Dictionary] = []
var menu_lock: = 0.0
var message_text: = ""
var message_sub: = ""
var message_tint: = LIME
var message_t: = 0.0
var note_span: = 0.0
var feedback: = ""
var feedback_t: = 0.0
var hint_time: = 18.0
var dynamic_name: = ""
var tabs: = PackedStringArray()
var user_tips: = true
var fps_text: = ""
var ms_text: = ""
var sample_t: = 0.0
var frames: = PackedFloat32Array()
var has_pad: = false

func mount(game: Linefall) -> void :
	host = game
	user = host.profile
	nav = host.nav
	weather = host.weather
	events = host.events
	cam = host.camera
	atlas = host.atlas
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.message.connect(toast)
	has_pad = not Input.get_connected_joypads().is_empty()

func toast(title: String, detail: String = "", ink: = LIME) -> void :
	message_text = title
	message_sub = detail
	message_tint = ink
	note_span = 3.8 if detail.length() > 22 else 2.26
	message_t = note_span

func hint(detail: String) -> void :
	feedback = detail
	feedback_t = 2.67

func logical(p: Vector2) -> Vector2:
	return (p - margin) / unit

func begin_layer() -> void :
	unit = minf(size.x / PAGE.x, size.y / PAGE.y)
	margin = (size - PAGE * unit) * 0.5
	draw_set_transform(margin, 0, Vector2.ONE * unit)
	hit_zones.clear()

func backdrop(col: Color) -> void :
	draw_rect(Rect2( - margin / unit, size / unit), col)

func txt(x: float, y: float, value: String, pt: int = 20, ink: Color = FG, font: Font = BOLD, width: float = -1, align: HorizontalAlignment = LEFT, glow: = false) -> void :
	if value.is_empty(): return
	if width > 0:
		var measured: = font.get_string_size(value, LEFT, -1, pt).x
		if measured > width: pt = maxi(10, floori(pt * width / measured))
	var base: = Vector2(roundf(x), roundf(y + (font.get_ascent(pt) - font.get_descent(pt)) * 0.5))
	if glow: draw_string_outline(font, base, value, align, width, pt, 6, Color(0.017, 0.048, 0.067, 0.47))
	draw_string(font, base, value, align, width, pt, ink)

func line(a: Vector2, b: Vector2, ink: = FG, thick: = 1.0) -> void :
	draw_line(a, b, ink, thick, true)

func fill(x: float, y: float, w: float, h: float, ink: Color = INK) -> void :
	draw_rect(Rect2(x, y, w, h), ink)

var _style_cache: Dictionary = {}

func rounded(x: float, y: float, w: float, h: float, ink: Color = GLASS, r: = 9.0) -> void :
	var ri: = roundi(r)
	var key: = "%08x_%d" % [ink.to_rgba32(), ri]
	var box: StyleBoxFlat = _style_cache.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.bg_color = ink
		box.set_corner_radius_all(ri)
		box.corner_detail = 5
		if _style_cache.size() > 160: _style_cache.clear()
		_style_cache[key] = box
	draw_style_box(box, Rect2(x, y, w, h))

func slant(x: float, y: float, w: float, h: float, ink: Color = INK, lean: = 10.0) -> void :
	draw_colored_polygon(PackedVector2Array([Vector2(x + lean, y), Vector2(x + w, y), Vector2(x + w - lean, y + h), Vector2(x, y + h)]), ink)

func cut(x: float, y: float, w: float, h: float, ink: Color = INK, bite: = 10.0) -> void :
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h - bite), Vector2(x + w - bite, y + h), Vector2(x, y + h)]), ink)

func diamond(p: Vector2, r: float, c: Color) -> void :
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r, p + Vector2.DOWN * r, p + Vector2.LEFT * r]), c)

func circle(p: Vector2, r: float, c: Color) -> void :
	draw_circle(p, r, c, true, -1, true)

func ring(p: Vector2, r: float, c: Color, w: = 2.0) -> void :
	draw_arc(p, r, 0, TAU, 72, c, w, true)

func arrow(p: Vector2, angle: float, rad: float, c: = LIME) -> void :
	var dir: = Vector2.UP.rotated(angle)
	var side: = dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([p + dir * rad * 1.32, p - dir * rad + side * rad * 0.81, p - dir * rad * 0.52, p - dir * rad - side * rad * 0.81]), c)

func tag(x: float, y: float, key: String, label: String, w: = 39.0, pt: = 16, ink: = FG) -> void :
	rounded(x, y - 13, w, 26, Color(ink, 0.153), 5.0)
	if key in ["↑ ↓", "← →"]:
		for side: int in [-1, 1]:
			var center: = Vector2(x + w * 0.5 + side * 8.4, y)
			var dir: Vector2 = (Vector2.DOWN if key == "↑ ↓" else Vector2.RIGHT) * side
			var wing: = dir.orthogonal()
			var tip: = center + dir * 6.0
			line(center - dir * 6.0, tip, ink, 2.32)
			line(tip, center + wing * 4.4, ink, 2.32)
			line(tip, center - wing * 4.4, ink, 2.32)
	else:
		txt(x + 1, y - 0.5, key, pt - 2, ink, BLACK, w - 2, CENTER)
	txt(x + w + 10, y - 0.5, label, pt, ink, BOLD)

func button(x: float, y: float, w: float, h: float, title: String, action: String, value: int = -1, selected: bool = false) -> void :
	var hovered: = hot(Rect2(x, y, w, h), action, value)
	cut(x, y, w, h, LIME if selected else (Color("38566a") if hovered else PANEL), 9.0)
	txt(x + 9, y + h * 0.5 - 1, title, 19, DEEP if selected else FG, BLACK, w - 18, CENTER)

func hot(bounds: Rect2, action: String, val: int = -1, extra: int = -1) -> bool:
	hit_zones.append({"bounds": bounds, "action": action, "value": val, "extra": extra})
	return bounds.has_point(mouse)

func smallbar(x: float, y: float, w: float, ratio: float, ink: Color, thick: = 6.0) -> void :
	fill(x, y, w, thick, HAZE)
	fill(x, y, w * clampf(ratio, 0.0, 1.0), thick, ink)

func header(title: String, section: String) -> void :
	draw_texture_rect(MARK, Rect2(51, 34, 53, 53), false)
	txt(121, 48, "LINEFALL", 23, LIME, SLANT)
	txt(121, 75, section, 16, PALE, BLACK)
	txt(50, 133, title, 53, FG, SLANT, 744)
	cut(1317, 38, 230, 49, GLASS)
	txt(1332, 61, "%d  CR" % user.credits, 21, LIME, SLANT, 194, RIGHT)

func tab_strip(labels: PackedStringArray, x: float, y: float, width: float, current_tab: int) -> void :
	tabs = labels
	var w: float = width / labels.size()
	for i in labels.size():
		var pos: = x + w * i
		var hovered: = hot(Rect2(pos, y, w - 4, 44), "tab", i)
		var active: = i == current_tab
		slant(pos, y, w - 1, 44, LIME if active else (Color("476074") if hovered else Color("1d3748")), 9.0)
		txt(pos + 14, y + 21, labels[i], 17, DEEP if active else FG, BLACK, w - 28, CENTER)

func option(x: float, y: float, w: float, index: int, title: String, detail: String = "", h: float = 51.0) -> void :
	var selected: = cursor == index
	var over: = hot(Rect2(x, y, w, h - 4), "option", index)
	var bg: = LIME if selected else (Color("2d4857") if over else Color("172f40ed"))
	cut(x, y, w, h - 4, bg, 8.0)
	var sy: = y + h * 0.5 - 3.0
	var is_touch: bool = is_instance_valid(host) and host.touch_ui
	txt(x + 22, sy, title, 20, DEEP if selected else FG, BOLD, w * (0.89 if detail.is_empty() else (0.48 if is_touch else 0.57)))
	if not detail.is_empty():
		if is_touch:
			var bx_r: = x + w - 58.0
			var bx_l: = x + w * 0.50
			var val_w: = bx_r - (bx_l + 54.0) - 6.0
			var pill_bg: = Color(INK, 0.22) if selected else Color("28485c")
			var pill_fg: = INK if selected else FG
			rounded(bx_l, y + 3, 52, h - 10, pill_bg, 7.0)
			txt(bx_l, sy, "−", 26, pill_fg, BLACK, 52, CENTER)
			hot(Rect2(bx_l - 4, y, 60, h - 4), "adjust", index, -1)
			txt(bx_l + 56, sy, detail, 18, DEEP if selected else ICE, BLACK, maxf(40.0, val_w), CENTER)
			rounded(bx_r, y + 3, 52, h - 10, pill_bg, 7.0)
			txt(bx_r, sy, "+", 24, pill_fg, BLACK, 52, CENTER)
			hot(Rect2(bx_r - 4, y, 60, h - 4), "adjust", index, 1)
		else:
			txt(x + w * 0.596, sy, detail, 19, DEEP if selected else ICE, BLACK, w * 0.404 - 36, RIGHT)
			if selected:
				for j in 2:
					var center: = Vector2(x + w * (0.621 if j == 0 else 1.0) - (20.0 if j == 1 else 18.0), sy)
					var tip: = center + Vector2(4.0 if j == 1 else -4.0, 0)
					line(center + Vector2(0, -5), tip, INK, 2.0)
					line(tip, center + Vector2(0, 5), INK, 2.0)
					hot(Rect2(center.x - 18, y, 36, h - 4), "adjust", index, j * 2 - 1)

func footer(actions: Array) -> void :
	fill( - margin.x / unit, 828, size.x / unit, 72 + margin.y / unit, Color("081726ed"))
	var x: = 50.0
	for a: Array in actions:
		var w: = maxf(38.0, BLACK.get_string_size(a[0], LEFT, -1, 15).x + 18.0)
		if a[0] in ["↑ ↓", "← →"]: w = 46.0
		tag(x, 862, a[0], a[1], w, 17)
		var total: = w + 36.0 + BOLD.get_string_size(a[1], LEFT, -1, 17).x
		if a.size() > 2: hot(Rect2(x, 837, total - 5, 52), a[2])
		x += total

func bool_text(b: bool) -> String:
	return "Вкл" if b else "Выкл"

func distance_text(meters: float) -> String:
	if user.prefs.imperial:
		return "%.2f mi" % (meters / 1609.344) if meters > 300 else "%d ft" % roundi(meters * 3.2808)
	return "%.2f км" % (meters * 0.001) if meters > 990.0 else "%d м" % roundi(meters)

func speed_text(v: float) -> String:
	return "%d mph" % roundi(v * 0.621371) if user.prefs.imperial else "%d км/ч" % roundi(v)

func telemetry_summary() -> void :
	var fps: = Engine.get_frames_per_second()
	var ms: = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics: = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	fps_text = "%d FPS" % fps
	ms_text = "%.1f мс   ·   Физика  %.2f мс" % [ms, physics]
