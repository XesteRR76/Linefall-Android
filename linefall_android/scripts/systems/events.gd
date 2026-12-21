class_name RoadEvents
extends Node3D
const Art = preload("res://scripts/world/art_bank.gd")
const Pace = preload("res://scripts/systems/pace.gd")

const TYPES: Dictionary = {"trap": "Радар", "speed": "Средняя скорость", "drift": "Дрифт", "jump": "Прыжок", "race": "Гонка", "lap": "На время", "relic": "Жетон", "photo": "Панорама", "barn": "Тайник"}
const COLORS: Dictionary = {"trap": "ff9552", "speed": "ffee68", "drift": "fb77c5", "jump": "8eecfe", "race": "68e9c3", "lap": "ddff42", "relic": "fadb77", "photo": "cbb9ff", "barn": "f78869"}
const MULTI: = ["speed", "drift", "race", "lap"]
const DUAL: = ["speed", "drift"]

signal notice(header: String, detail: String, tint: Color)
signal result(kind: String, amount: float, record: bool)
signal picked(key: String)
signal check(index: int, total: int)
signal started(key: String)

class Gate:
	var spec: EventSpec
	var frame: Transform3D
	var half_width: float
	var start_line: float
	var signum: int
	var fx: Node3D
	var cooldown: = 0.0
	var proximity: = 0.0
	func crosses(a: Vector3, b: Vector3, dual: = false, extra: = 0.0) -> bool:
		var z0: = (a - frame.origin).dot(frame.basis.z)
		var z1: = (b - frame.origin).dot(frame.basis.z)
		if not ((z0 > 0 and z1 <= 0) or (dual and z0 < 0 and z1 >= 0)): return false
		var touch: = a.lerp(b, z0 / (z0 - z1)) - frame.origin
		var x: = absf(touch.dot(frame.basis.x))
		var y: = touch.dot(frame.basis.y)
		return x <= half_width + extra and y > -2.21 and y < 8.01

var specs: Array[EventSpec] = []
var by_id: Dictionary = {}
var gates: Array[Gate] = []
var entrances: Dictionary = {}
var markers: Array[MeshInstance3D] = []
var collectibles: Array[Gate] = []
var active: EventSpec
var previous: = Vector3.ZERO
var time: = 0.0
var last_score: = 0.0
var drift: = 0.0
var chain: = 0.0
var combo: = 1.0
var drift_angle: = 0.0
var started_at: = 0.0
var signum: = 1
var sector: = 0.0
var length_m: = 0.0
var current: = 0
var checkpoints: Array[Gate] = []
var race: RoadAtlas.Road
var track: = PackedVector3Array()
var profile: RoadProfile
var atlas: RoadAtlas
var bank: Art
var rivals: = Pace.new()
var outside: = 0.0
var retry_gate: Gate
var retry_time: = 0.0
var jump: Gate
var jump_time: = 0.0
var cleared_deck: = false
var jump_m: = 0.0
var clock: = 0.0
var rebuild: = 0.0
var near_event: Gate
var near_m: = 0.0
var panorama: Gate
var user_abort: = 0.0
var skip_step: = true
var demo: = false
var starts: = 0
var finishes: = 0
var gate_meshes: Array[MeshInstance3D] = []
var golds: = 0

func setup(network: RoadAtlas, save: RoadProfile, assets: Art) -> void :
	atlas = network
	profile = save
	bank = assets
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/events/manifest.json"))
	for key: String in manifest:
		var spec: = load("res://data/events/" + key + ".tres") as EventSpec
		assert (spec)
		specs.append(spec)
		by_id[key] = spec
		var r: = atlas.roads[spec.road]
		if spec.kind == "lap": spec.length = r.length
		var g: = make_gate(spec, spec.distance, spec.dir)
		entrances[key] = g
		gates.append(g)
		match spec.kind:
			"photo":
				pass
			"relic", "barn":
				place_find(g)
			"jump":
				place_ramp(g)
			_:
				flags(g)
				if spec.kind in DUAL:
					var end: = make_gate(spec, spec.distance + spec.length * spec.dir, - spec.dir)
					gates.append(end)
					flags(end)
	atlas.scenic["jump"] = approach("karst", 181.0)
	for i in 6:
		var node: = bank.single(self, "Flag", Transform3D.IDENTITY, 515.0)
		node.visible = false
		gate_meshes.append(node)
	add_child(rivals)
	rivals.prepare(bank)
	count_golds()
	print("Road activities / ", specs.size(), " sites / ", gates.size(), " detection volumes")

func count_golds() -> void :
	golds = 0
	for e in specs:
		if profile.best.has(e.key) and tier(e, float(profile.best[e.key])) == 3: golds += 1

func make_gate(e: EventSpec, arc: float, dir: int) -> Gate:
	var g: = Gate.new()
	var r: = atlas.roads[e.road]
	g.start_line = arc
	g.spec = e
	g.signum = dir
	g.frame = r.at(arc, dir, e.side)
	g.half_width = r.widths[r.sample_index(arc)] + 0.66
	if e.kind == "jump": g.half_width = 2.268
	return g

func flag_pose(g: Gate, side: int) -> Transform3D:
	var xf: = g.frame
	xf.origin += xf.basis.x * side * g.half_width
	if side < 0: xf.basis = xf.basis.rotated(xf.basis.y, PI)
	return xf

func flags(g: Gate) -> void :
	for side: int in [-1, 1]:
		var obj: = bank.single(self, "Flag", flag_pose(g, side), 466.0)
		markers.append(obj)

func place_find(g: Gate) -> void :
	var p: = g.frame.origin
	p.y = atlas.height(p.x, p.z) + 0.06
	g.frame.origin = p
	g.frame.basis = Basis.looking_at(Vector3( - g.frame.basis.z.x, 0, - g.frame.basis.z.z))
	if profile.collected.has(g.spec.key): return
	collectibles.append(g)
	if g.spec.kind == "relic":
		g.fx = bank.single(self, "Relic", g.frame, 209.0)
	else:
		g.fx = bank.single(self, "Lido", g.frame, 277.0, "cars")

func place_ramp(g: Gate) -> void :
	var xf: = g.frame
	var r: = atlas.roads[g.spec.road]
	r.ramp_s = g.start_line
	var bottom: = r.at(g.start_line - 16 * g.signum, g.signum, g.spec.side, - 0.056).origin
	xf = xf.looking_at(xf.origin + (xf.origin - bottom), xf.basis.y)
	xf.origin = bottom - xf.basis.z * 16.0
	g.frame = xf
	g.fx = bank.single(self, "JumpDeck", xf, 599.0)
	flags(g)
	var body: = StaticBody3D.new()
	body.name = "Ramp" + g.spec.key
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"surface", 1)
	body.transform = xf
	add_child(body)
	var faces: = PackedVector3Array()
	for j in 16:
		var prev: = 0.215 * pow(float(j), 1.44) / pow(16.0, 0.44)
		var next: = 0.215 * pow(float(j + 1), 1.44) / pow(16.0, 0.44)
		var a: = Vector3(-2.115, prev, 16.0 - j)
		var b: = Vector3(2.115, prev, 16.0 - j)
		var c: = Vector3(2.115, next, 15.0 - j)
		var d: = Vector3(-2.115, next, 15.0 - j)
		faces.append_array(PackedVector3Array([a, c, b, a, d, c]))
		for side: float in [-2.115, 2.115]:
			var p: = Vector3(side, prev, 16 - j)
			var q: = Vector3(side, next, 15 - j)
			var foot: = Vector3(side, - 0.44, 16 - j)
			faces.append_array(PackedVector3Array([p, q, foot, foot, q, foot + Vector3.FORWARD]))
	faces.append_array(PackedVector3Array([Vector3(-2.115, - 0.4, 0), Vector3(2.115, - 0.4, 0), Vector3(2.115, 3.44, 0), Vector3(2.115, 3.44, 0), Vector3(-2.115, 3.44, 0), Vector3(-2.115, - 0.4, 0)]))
	var concave: = ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	var col: = CollisionShape3D.new()
	col.shape = concave
	body.add_child(col)

func tint(e: EventSpec) -> Color:
	return Color(COLORS[e.kind])

func approach(key: String, meters: = 114.0) -> Transform3D:
	return approach_from(entrances[key], meters)

func approach_from(g: Gate, meters: = 181.0) -> Transform3D:
	var r: = atlas.roads[g.spec.road]
	if g.spec.kind == "jump" and g.spec.runup.x > 0 and meters > 48.0:


		var prep: = g.spec.runup
		var xf: = r.at(g.start_line - prep.x * g.signum, g.signum, prep.y, 0.079)
		var target: Vector3 = g.frame * Vector3(prep.z, 0, 9.3)
		return xf.looking_at(xf.origin + (target - xf.origin).slide(xf.basis.y), xf.basis.y)
	var d: = g.start_line - meters * g.signum
	if not r.closed: d = clampf(d, 5.0, r.length - 5.0)
	return r.at(d, g.signum, g.spec.side if g.spec.kind == "jump" else r.lane(d), 0.123)

func remember(g: Gate) -> void :
	retry_gate = g
	retry_time = 12.0

func can_retry() -> bool:
	return retry_gate != null and retry_time > 0.0 and active == null and jump == null

func reset() -> void :
	if active: cancel(false)
	retry_gate = null
	retry_time = 0.0
	near_event = null
	panorama = null
	jump = null
	skip_step = true
	user_abort = 0.0

func cancel(show: = true) -> void :
	if not active and jump == null: return
	stop()
	jump = null
	if show:
		user_abort = 2.2
		notice.emit("ФИНИШ НЕ ЗАСЧИТАН", "Заезд отменён", Color("ff8056"))

func stop() -> void :
	active = null
	checkpoints.clear()
	track.clear()
	rivals.visible = false
	for f in gate_meshes: f.visible = false

func start(g: Gate, speed: float) -> void :
	remember(g)
	active = g.spec
	race = atlas.roads[active.road]
	clock = 0
	time = 0
	drift = 0
	combo = 1
	chain = 0
	outside = 0
	started_at = g.start_line
	signum = g.signum
	length_m = active.length
	sector = 0
	current = 0
	starts += 1
	checkpoints.clear()
	var count: = ceili(length_m / active.checkpoint)
	for i in range(1, count + 1):
		checkpoints.append(make_gate(active, started_at + signum * minf(active.checkpoint * i, length_m), signum))
	update_markers()
	if active.kind == "race": rivals.start(race, started_at, signum, length_m, speed)
	started.emit(active.key)
	notice.emit(TYPES[active.kind].to_upper() + "   /   СТАРТ", active.title + "    ·    " + format_score(active, active.gold), tint(active))
	rebuild = 0.0

func update_markers() -> void :
	for j in 3:
		for k in 2:
			var flag: = gate_meshes[j * 2 + k]
			var n: = current + j
			flag.visible = n < checkpoints.size() and (n < checkpoints.size() - 1 or active.kind == "race")
			if flag.visible:
				var g: = checkpoints[n]
				flag.transform = flag_pose(g, 2 * k - 1)
				if active.kind in DUAL: flag.scale *= 0.722

func progress_at(pos: Vector3) -> float:
	var max_d: = minf(length_m, active.checkpoint * (current + 1))
	var min_d: = active.checkpoint * current
	var a: = clampf(sector, min_d, max_d)
	var f: = race.at(started_at + a * signum, signum)
	return clampf(a + (pos - f.origin).dot( - f.basis.z), min_d, max_d)

func route_step(dt: float, car: DriveCar) -> void :
	time += dt
	sector = progress_at(car.position)
	var forecast: = race.at(started_at + sector * signum, signum)
	var delta: = car.position.distance_to(forecast.origin)
	var limit: = race.width + 11.0 if active.kind != "race" else 35.0
	outside = maxf(0, outside + dt * (1.0 if delta > limit else -2.0))
	if outside > 5.15 or time > 2400 or car.disabled:
		stop()
		notice.emit("ЗАЕЗД ПРЕРВАН", "Вернитесь к стартовым воротам", Color("ff8056"))
		return
	if active.kind == "drift":
		drift_angle = rad_to_deg(atan2(absf(car.lateral_speed), absf(car.forward_speed) + 0.01))
		var drifting: = drift_angle > 9.0 and drift_angle < 78.0 and car.speed > 8.85 and car.contacts >= 2 and delta < race.width + 3.0 and car.linear_velocity.dot( - forecast.basis.z) > 0.42
		if drifting:
			chain += dt
			combo = minf(3.0, 1.0 + chain * 0.29)
			drift += dt * minf(drift_angle, 46.0) * minf(42.0, car.speed) * 0.415 * combo
		else:
			chain = maxf(0, chain - dt * 2.67)
			combo = maxf(1.0, combo - dt * 0.85)
	if active.kind == "race": rivals.step(dt, sector)
	if checkpoints[current].crosses(previous, car.position, false, 1.22):
		current += 1
		check.emit(current, checkpoints.size())
		if current >= checkpoints.size():
			var amount: = time
			if active.kind == "speed": amount = length_m / maxf(time, 0.001) * 3.6
			elif active.kind == "drift": amount = floorf(drift)
			var done: = active
			var place: = "  ·  %d/4" % rivals.place if active.kind == "race" else ""
			stop()
			finishes += 1
			user_abort = 1.45
			score(done, amount, place)
			return
		update_markers()
	rebuild -= dt
	if rebuild <= 0:
		track.clear()
		for i in 72:
			var t: = sector + 4.0 * i
			track.append(race.at(started_at + minf(length_m, t) * signum, signum).origin)
			if t >= length_m: break
		rebuild = 0.108

func take_photo() -> void :
	if not panorama or profile.photos.has(panorama.spec.key): return
	profile.photos[panorama.spec.key] = true
	profile.credits += 950
	picked.emit(panorama.spec.key)
	notice.emit("ПАНОРАМА   %s / 4" % profile.photos.size(), panorama.spec.title + "    +950 CR", tint(panorama.spec))

func find(g: Gate) -> void :
	if profile.collected.has(g.spec.key): return
	profile.collected[g.spec.key] = true
	if is_instance_valid(g.fx): g.fx.visible = false
	if g.spec.kind == "barn":
		profile.credits += 5000
		notice.emit("НАЙДЕН LIDO   +5000 CR", "В гараже открыт особый цвет «Кортеза»", tint(g.spec))
	else:
		profile.credits += 675
		notice.emit("ЖЕТОН   %d / 8" % tokens(), g.spec.title + "    +675 CR", tint(g.spec))
	picked.emit(g.spec.key)

func tokens() -> int:
	return profile.collected.size() - int(profile.collected.has("lido"))

func tier(e: EventSpec, value: float) -> int:
	if value <= 0: return 0
	var ratio: = e.gold / value if e.kind in ["lap", "race"] else value / e.gold
	return 3 if ratio >= 1 else (2 if ratio > 0.804 else (1 if ratio > 0.58 else 0))

static func stopwatch(v: float) -> String:
	var total: = roundi(v * 100)
	return "%02d:%02d.%02d" % [int(total / 6000), int(total / 100) % 60, total % 100]

func format_score(e: EventSpec, value: float) -> String:
	match e.kind:
		"race", "lap": return stopwatch(value)
		"trap", "speed": return "%.1f mph" % (value * 0.621371) if profile.prefs.imperial else "%.1f км/ч" % value
		"jump": return "%.1f м" % value
		"drift": return "%d очк." % roundi(value)
		_: return ""

func score(e: EventSpec, value: float, extra: String = "") -> void :
	last_score = value
	var old: = float(profile.best.get(e.key, -1))
	var pb: = value > 0 and (old < 0 or (value < old if e.kind in ["race", "lap"] else value > old))
	var medal: = tier(e, value)
	var payout: int = [0, 100, 240, 520][medal]
	if pb:
		profile.best[e.key] = value
		count_golds()
		payout += 175
	if e.kind in ["race", "lap"]: payout *= 4
	profile.credits += payout
	var title: = "РЕКОРД  /  " if pb else ""
	title += e.title.to_upper()
	var medals: String = ["", "   БРОНЗА", "   СЕРЕБРО", "   ЗОЛОТО"][medal]
	var label: = format_score(e, value) + extra + medals
	if payout > 0: label += "    +%d CR" % payout
	notice.emit(title, label, tint(e))
	result.emit(e.kind, value, pb)

func jump_step(dt: float, car: DriveCar) -> void :
	jump_time += dt
	var offset: = car.position - jump.frame.origin
	jump_m = Vector2(offset.x, offset.z).length()
	if car.contacts == 0: cleared_deck = true
	if jump_time > 6 or car.disabled:
		jump = null
		notice.emit("ПРЫЖОК", "Неудачное приземление", Color("ff8056"))
	elif cleared_deck and car.contacts >= 2 and jump_time > 0.17:
		var e: = jump.spec
		jump = null
		if car.basis.y.y > 0.49 and jump_m > 3.0: score(e, jump_m)
		else: notice.emit("ПРЫЖОК", "Приземлитесь на колёса", Color("ff8056"))

func step(dt: float, car: DriveCar) -> void :
	clock += dt
	if can_retry():
		retry_time -= dt
		if retry_time <= 0.0: retry_gate = null
	user_abort = maxf(0, user_abort - dt)
	var pos: = car.position
	if skip_step or previous.distance_squared_to(pos) > 36.0:
		previous = pos
		skip_step = false
	if active: route_step(dt, car)
	if jump: jump_step(dt, car)
	near_event = null
	near_m = INF
	panorama = null
	for g in gates:
		var e: = g.spec
		g.cooldown = maxf(0, g.cooldown - dt)
		var dp: = g.frame.origin - pos
		var d: = dp.length_squared()
		if d > 250.0 * 250.0: continue
		if e.kind in ["relic", "barn"]:
			if profile.collected.has(e.key): continue
			if d < (25.0 if e.kind == "barn" else 7.29): find(g)
			if d > 58.0 * 58.0 and e.kind == "barn": continue
		elif e.kind == "photo":
			if profile.photos.has(e.key): continue
			if d < 36.0 * 36.0: panorama = g
		elif e.kind != "trap" and g.frame.basis.z.dot(car.linear_velocity) > 2.0 and not active: continue
		if d < near_m * near_m and g.cooldown <= 0 and not active and not jump:
			near_event = g
			near_m = sqrt(d)
		if g.cooldown > 0 or d > 10.0 * 10.0 + g.half_width * g.half_width or car.disabled or car.speed < 1.0 or user_abort > 0: continue
		if not g.crosses(previous, pos, e.kind == "trap"): continue
		if e.kind == "trap":
			if not active and not jump:
				remember(g if g.frame.basis.z.dot(car.linear_velocity) < 0.0 else make_gate(e, g.start_line, - g.signum))
			score(e, car.speed * 3.6)
			g.cooldown = 4.0
		elif e.kind in MULTI and not active and not jump:
			start(g, car.speed)
			g.cooldown = 3.0
		elif e.kind == "jump" and (pos - g.frame.origin).dot(g.frame.basis.y) > 1.86:
			remember(g)
			jump = g
			jump_time = 0.0
			jump_m = 0.0
			g.cooldown = 4.0
			cleared_deck = car.contacts == 0
	previous = pos

func animate(dt: float, pos: Vector3) -> void :
	for g in collectibles:
		if g.spec.kind == "relic" and g.fx.visible and pos.distance_squared_to(g.frame.origin) < 215.0 * 215.0:
			g.fx.rotate_y(dt * 1.68)
			g.fx.position.y = g.frame.origin.y + 0.321 + sin(clock * 2.75) * 0.247
