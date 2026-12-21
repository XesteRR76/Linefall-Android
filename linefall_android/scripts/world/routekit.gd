class_name RouteKit
extends Node3D
const Districts = preload("res://scripts/world/districts.gd")
const HEAVY: Font = preload("res://art/fonts/OpenSans-ExtraBold.ttf")
const REGULAR: Font = preload("res://art/fonts/OpenSans-Bold.ttf")
const LIMITS: = ["120", "150", "90", "90", "120", "70", "70", "70", "100", "90", "70", "60", "70", "90", "70"]
const GANTRIES: Array = [
	[218.0, ["МЕРИДИАН", "ДОЛИНА"], ["КАНЬОН", "КОЛЬЦО"]], 
	[1042.0, ["ПОРТ ЛИРА", "СЕЛО ЛЁН"], ["КАНЬОН", "ПЕРЕВАЛ"]], 
	[1913.0, ["БЕРЕГ", "ПАРК"], ["ДОЛИНА", "КАНЬОН"]], 
	[2547.0, ["МЕРИДИАН", "МАЯК"], ["ПАРК", "ДОЛИНА"]], 
	[3185.0, ["БЕРЕГ", "ПРОЛИВ"], ["ДОЛИНА", "КАНЬОН"]], 
	[3901.0, ["ПОРТ ЛИРА", "МАЯК"], ["ДОЛИНА", "ПАРК"]], 
	[4627.0, ["МАЯК", "ПОРТ ЛИРА"], ["МЕРИДИАН", "ДОЛИНА"]]]
const PLACES: Array = [
	[0, 145.0, 1, "Каньон", "Янтарь"], [0, 1034.0, 1, "Меридиан", "Каньон"], [0, 3280.0, 1, "Шафран", "Горы"], 
	[0, 4514.0, 1, "Перевал", "Вершины"], [0, 8507.0, 1, "Тоннель", "Форт"], [0, 11009.0, 1, "Форт", "Лира"], 
	[0, 12342.0, 1, "Карьер", "Берег"], [0, 14380.0, 1, "Порт Лира", "Виадук"], [0, 15534.0, 1, "Виадук", "Пляж"], 
	[0, 16931.0, 1, "Белый берег", "Медовые луга"], [0, 18000.0, 1, "Село Лён", "Долина"], [0, 20510.0, 1, "Медовые луга", "Кольцо"], 
	[0, 17501.0, -1, "Виадук", "Порт Лира"], [0, 4927.0, -1, "Каньон", "Кольцо"], 
	[2, 2227.0, 1, "Перевал", "Плато"], [3, 888.0, 1, "Лён", "Карьер"], [3, 1710.0, -1, "Кольцо", "Лён"], 
	[4, 199.0, 1, "Шафран", "Меридиан"], [4, 1981.0, 1, "Лён", "Долина"], [4, 2841.0, -1, "Долина", "Лён"], [9, 1448.0, 1, "Пролив", "Пляж"]]
const WIRES: = [[3, 292, 1423, 1], [3, 1695, 2521, -1], [1, 1032, 1577, -1], [4, 685, 1469, 1], [0, 2240, 3401, -1], [0, 17974, 19028, 1], [0, 14020, 15080, -1], [2, 2038, 2643, -1], [13, 180, 780, 1]]
const FENCES: Array = [[0, 19412, 20061, 1], [0, 19814, 20160, -1], [3, 145, 752, -1], [3, 401, 1028, 1], [3, 1422, 1545, -1], [3, 1450, 2122, 1], [4, 1353, 2185, 1], [1, 1642, 1966, -1], [1, 2328, 2620, 1], [14, 838, 1266, -1], [12, 142, 492, 1]]
const CITY_LIGHTS: Array = [[1, 1727, 2318], [1, 4354, 5045], [0, 14279, 15060], [0, 15840, 16684], [3, 926, 1489], [4, 450, 850], [0, 1283, 1734], [9, 479, 941], [2, 145, 614]]
const RANGE: Dictionary = {"Reflectors": 91.0, "Gantry": 775.0, "Needle": 1700.0, "Cable": 1638.0, "RanchRail": 356.0, "Barrier": 497.0, "Chevron": 266.0, "Yield": 288.0, "Post": 223.0, "Drain": 192.0, "PowerLine": 328.0, "UtilityPole": 534.0, "Fingerpost": 396.0, "ArcLamp": 635.0, "SpeedDisc": 247.0, "TunnelRib": 318.0, "TunnelLight": 253.0, "Portal": 652.0}
var bank: ArtBank
var atlas: RoadAtlas
var roads: Roadworks
var groups: Dictionary = {}
var lights: Array[OmniLight3D] = []
var stations: = PackedVector3Array()
var tones: = PackedColorArray()
var permanent: = PackedByteArray()
var lamp_radius: = PackedFloat32Array()
var cooldown: = 0.0
var tick: = 0.0
var active_lights: = 0
var count: = 0
var clusters: = 0
var label_count: = 0
var poles: = StaticBody3D.new()
var legend: Array[Label3D] = []
var driveways: Array = []

func entry(i: int, d: float, side: int) -> bool:
	for g: Array in driveways:
		if int(g[0]) == i and int(g[2]) == side and absf(g[1] - d) < g[3]: return true
	return false

func setup(network: RoadAtlas, source: Roadworks, art: ArtBank) -> void :
	atlas = network
	bank = art
	roads = source
	poles.collision_layer = 2
	poles.collision_mask = 0
	add_child(poles)
	for f in roads.guard_transforms: add("Barrier", f)

	var rim: = atlas.roads[0]
	for s in range(15485, 17904, 11):
		if not Roadworks.salt_road(0, s): continue
		if not ready_for(rim, s, 46.0): continue
		add("Reflectors", rim.at(s, 1, 0.0, 0.005))
	var access: = atlas.drives[15]
	for s in range(25, int(access.length - 23.0), 12):
		add("Reflectors", access.at(s, 1, 0.0, 0.005))
	for dir in [-1, 1]:
		var give_way: = 12.354 if dir < 0 else access.length - 12.354
		add("Yield", dry_anchor(access, give_way, dir, access.width + 1.336))
		var entry_gate: = rim.distances[atlas.branches[15][0 if dir < 0 else 1]]
		var signpost: = dry_anchor(rim, entry_gate - 22.0 * dir, dir, rim.width + 3.173)
		if not on_pavement(signpost.origin, 0, 1.3):
			add("Fingerpost", signpost)
			label(signpost, Vector3(0.0, 3.1, 0.147), "КОЛЬЦО   ↑", 0.448, Color("fcffef"), 154.0)
			label(signpost, Vector3(0.0, 2.205, 0.147), "МЫС   →" if dir < 0 else "←   МЫС", 0.438, Color("f6efd1"), 154.0)
	var forest: = atlas.drives[16]
	for dir: int in [-1, 1]:
		var pull_up: = 12.413 if dir < 0 else forest.length - 12.413
		add("Yield", dry_anchor(forest, pull_up, dir, forest.width + 1.231))
		var gate: = atlas.roads[3].distances[atlas.branches[16][0 if dir < 0 else 1]]
		var anchor: = dry_anchor(atlas.roads[3], gate + 19.361, -1, atlas.roads[3].width + 2.037)
		if not on_pavement(anchor.origin, 3, 1.3) and anchor.origin.distance_to(rim.at(15437.3).origin) > 16.0:
			add("Fingerpost", anchor)
			label(anchor, Vector3(0.0, 3.1, 0.147), "ДОЛИНА   ↑", 0.448, Color("fcffef"), 139.0)
			label(anchor, Vector3(0.0, 2.205, 0.147), "←   ЛЕС", 0.421, Color("f6efd1"), 139.0)
	for i in roads.portals.size():
		var f: = roads.portals[i]
		f.basis = f.basis.scaled_local(Vector3(roads.portal_widths[i] / 5.0, 1, 1))
		add("Portal", f)
	for f in roads.lining: add("TunnelRib", f)
	for f in roads.conduits: add("ServiceRun", f)
	for f in roads.ventilation: add("Ventilation", f)
	for p in roads.active_lamps:
		var frame: = Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.262)
		add("TunnelLight", frame)
		illumination(p, Color("ffdcb4"), true, 19.0)
	bridge()
	furniture()
	highway()
	power()
	dress()
	for i in 12:
		var lantern: = OmniLight3D.new()
		lantern.light_energy = 3.125
		lantern.light_specular = 0.673
		lantern.omni_attenuation = 0.957
		lantern.light_volumetric_fog_energy = 0.28
		lantern.visible = false
		lantern.shadow_enabled = false
		add_child(lantern)
		lights.append(lantern)
	print("Road kit / ", count, " props, ", clusters, " groups, ", label_count, " labels, ", stations.size(), " light anchors")

func add(key: String, xf: Transform3D) -> void :
	if not groups.has(key): groups[key] = {}
	var a: = Vector2i(floori(xf.origin.x / 241.0), floori(xf.origin.z / 241.0))
	if not groups[key].has(a): groups[key][a] = []
	groups[key][a].append(xf)
	count += 1

func dress() -> void :
	var ends: = roads.guard_cuts()
	for key: String in groups:
		for cell: Vector2i in groups[key]:
			var xs: Array = groups[key][cell]
			if key == "Barrier":
				bank.batch(self, key, xs, RANGE[key], true, "props", PackedColorArray(), ends)
			else:
				bank.batch(self, key, xs, RANGE.get(key, 390.0), key not in ["Cable", "PowerLine", "TunnelLight", "Post", "RanchRail"])
			clusters += 1
	groups.clear()

func cable(key: String, a: Vector3, b: Vector3) -> void :
	var d: = b - a
	if d.length() < 0.005: return
	var xf: = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.FORWARD), a.lerp(b, 0.5))
	xf.basis = xf.basis.scaled_local(Vector3(1, 1, d.length()))
	add(key, xf)

func solid(xf: Transform3D, size: Vector3) -> void :
	var id: = poles.create_shape_owner(poles)
	var shape: = BoxShape3D.new()
	shape.size = size
	poles.shape_owner_set_transform(id, xf)
	poles.shape_owner_add_shape(id, shape)

func illumination(p: Vector3, ink: Color, always: = false, r: = 22.0) -> void :
	stations.push_back(p)
	tones.push_back(ink)
	permanent.push_back(int(always))
	lamp_radius.push_back(r)

func label(frame: Transform3D, pos: Vector3, s: String, scale_m: float, col: = Color("f7f9ec"), far: = 160.0, bold: = true) -> void :
	var tag: = Label3D.new()
	tag.font = HEAVY if bold else REGULAR
	tag.text = s
	tag.font_size = 76
	tag.outline_size = 0
	tag.pixel_size = scale_m * 0.0131579
	tag.modulate = col
	tag.transform = frame.translated_local(pos)
	tag.visibility_range_end = far
	tag.visibility_range_end_margin = 6.0
	tag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tag.double_sided = false
	tag.shaded = false
	legend.append(tag)
	add_child(tag)
	label_count += 1

func bridge() -> void :
	var rd: = atlas.roads[0]
	for s: float in [15920.0, 16074.0, 16232.0, 16394.0, 16554.0]:
		var f: = rd.at(s)
		f.basis = Basis.looking_at(Vector3( - f.basis.z.x, 0, - f.basis.z.z).normalized())
		add("Needle", f)
		for side: int in [-1, 1]:
			for j in 8:
				var height: = 19.9 + j * 4.125
				var x: = 8.36 - (height - 12.0) * 0.148
				if j == 0: solid(f.translated_local(Vector3(7.364 * side, 4.35, 0)), Vector3(1.868, 10.0, 2.817))
				for signum: int in [-1, 1]:
					var a: = f * Vector3(side * x, height, signum * 1.34)
					var anchor: = rd.at(s - signum * (15.0 + j * 8.49), 1, side * 5.775, 0.595)
					cable("Cable", a, anchor.origin)
			illumination(f * Vector3(5.1 * side, 7.492, 0), Color("ff9767"), false, 16.0)

func dry_anchor(r: RoadAtlas.Road, d: float, side: int, x: float) -> Transform3D:
	var xf: = r.at(d, side, x)
	xf.basis = Basis.looking_at(Vector3( - xf.basis.z.x, 0, - xf.basis.z.z).normalized())
	xf.origin.y = atlas.height(xf.origin.x, xf.origin.z)
	return xf

func ready_for(r: RoadAtlas.Road, d: float, padding: = 20.0) -> bool:
	var i: = r.sample_index(d)
	return (r.closed or (d > padding and d < r.length - padding)) and r.structure[i] == 0 and r.crossing[i] > padding




func on_pavement(p: Vector3, own: int, margin: float) -> bool:
	var cell: = Vector2i(floori(p.x / RoadAtlas.HEX), floori(p.z / RoadAtlas.HEX))
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			var key: = Vector2i(x, z)
			if not atlas.buckets.has(key): continue
			for address: Vector2i in atlas.buckets[key]:
				if address.x == own: continue
				var r: = atlas.drives[address.x]
				var k: = address.y
				if k >= r.num - 1: continue
				var d: = p - r.points[k]
				if d.length_squared() > 360.0: continue
				var line: = r.points[k + 1] - r.points[k]
				var t: = clampf(d.dot(line) / maxf(0.001, line.length_squared()), 0.0, 1.0)
				var foot: = d - line * t
				if absf(foot.y) > 2.23: continue
				var radius: = lerpf(r.widths[k], r.widths[k + 1], t) + margin
				if foot.x * foot.x + foot.z * foot.z < radius * radius: return true
	return false

func furniture() -> void :
	for id in atlas.roads.size():
		var rd: = atlas.roads[id]
		if rd.kind == 0:
			for k in range(4, rd.num - 2, 7):
				if rd.structure[k] != 0 or rd.crossing[k] < 19: continue
				for side: int in [-1, 1]:
					var t: = rd.distances[k]
					if entry(id, t, side): continue
					var town: bool = (id == 0 and t > 14616.0 and t < 15446.0) or (id == 3 and ((t > 938.0 and t < 1446.0) or (t > 1718.0 and t < 2114.0)))
					if not town and not Roadworks.salt_road(id, t):
						var post: = dry_anchor(rd, t, side, rd.widths[k] + 0.432)
						if not on_pavement(post.origin, id, 0.268): add("Post", post)
					if absf(rd.curve[k]) > 0.0069 and signf(rd.curve[k]) * side < 0:
						var xf: = dry_anchor(rd, t, side, rd.widths[k] + 1.266)
						if on_pavement(xf.origin, id, 0.693): continue
						if rd.curve[k] * side < 0: xf.basis = xf.basis.scaled_local(Vector3(-1.0, 1.0, 1.0))
						add("Chevron", xf)
			for k in range(21, rd.num - 1, 197):
				if not ready_for(rd, rd.distances[k], 39.0): continue
				for side: int in [-1, 1]:
					var xf: = dry_anchor(rd, rd.distances[k], side, rd.widths[k] + 1.52)
					if on_pavement(xf.origin, id, 0.659): continue
					add("SpeedDisc", xf)
					label(xf, Vector3(0.0, 2.278, 0.119), LIMITS[id], 0.419, Color("132137"), 98.0)
			for k in range(39, rd.num - 1, 61):
				if not ready_for(rd, rd.distances[k], 28.0) or Districts.in_street(id, rd.distances[k]): continue
				var side: = -1 if k % 2 else 1
				var xf: = dry_anchor(rd, rd.distances[k], side, rd.widths[k] + 1.97)
				if on_pavement(xf.origin, id, 0.941): continue
				xf.basis = xf.basis.rotated(Vector3.UP, - PI * 0.5)
				add("Drain", xf)
		for k in rd.junction_indices:
			var high: = 0
			for other: Vector2i in atlas.junctions[rd.node[k]]:
				high = maxi(high, atlas.roads[other.x].speed)
			if high <= rd.speed: continue
			if rd.closed and k == rd.num - 1: continue
			for side: int in [-1, 1]:
				var s: = rd.distances[k] - 14.0 * side
				if not ready_for(rd, s, 4.0): continue
				var f: = dry_anchor(rd, s, side, rd.width + 1.174)
				for shift in 40:
					if not on_pavement(f.origin, id, 0.847):
						add("Yield", f)
						break
					s -= side * 1.72
					if not ready_for(rd, s, 4.0): break
					f = dry_anchor(rd, s, side, rd.width + 1.174)
	for block: Array in FENCES:
		var rd: = atlas.roads[block[0]]
		for k in range(block[1], block[2], 4):
			if Districts.in_street(block[0], k): continue
			if not ready_for(rd, k) or entry(block[0], k, block[3]): continue
			var a: = dry_anchor(rd, k, block[3], rd.width + 5.238).origin
			var b: = dry_anchor(rd, k + 4.0, block[3], rd.width + 5.238).origin
			if absf(b.y - a.y) > 1.141: continue
			if on_pavement(a.lerp(b, 0.5), block[0], 2.42): continue
			var f: = Transform3D(Basis.looking_at((b - a).normalized()), a.lerp(b, 0.5))
			f.basis = f.basis.scaled_local(Vector3(1, 1, b.distance_to(a) * 0.25))
			add("RanchRail", f)

func highway() -> void :
	var rd: = atlas.roads[1]
	for signpost: Array in GANTRIES:
		var d: float = signpost[0]
		var f: = rd.at(d)
		add("Gantry", f)
		for s: int in [-1, 1]:
			var face: = rd.at(d, s)
			var words: Array = signpost[1] if s == 1 else signpost[2]
			solid(face.translated_local(Vector3(10.6, 3.0, 0.0)), Vector3(0.92, 7.0, 0.732))
			for j in 2:
				var x: = 5.46 if j == 0 else -5.46
				label(face, Vector3(x, 7.77, 0.282), words[j], 0.923, Color("f9fbf2"), 262.0)
				label(face, Vector3(x, 6.609, 0.282), "↑     ↑" if j == 0 else "↑   M 1   ↑", 0.702, Color("e6ffd4"), 201.0)
		illumination(f * Vector3(2.0, 6.0, 0), Color("a4e6ff"), false, 19.0)
	for rec: Array in PLACES:
		var r: = atlas.roads[rec[0]]
		if not ready_for(r, rec[1], 17.0): continue
		var f: = dry_anchor(r, rec[1], rec[2], r.width + 3.46)
		if on_pavement(f.origin, rec[0], 1.941): continue
		add("Fingerpost", f)
		label(f, Vector3(0.0, 3.1, 0.147), rec[3].to_upper() + "    ↑", 0.451, Color("fcffef"), 168.0)
		label(f, Vector3(0.0, 2.205, 0.147), rec[4].to_upper() + "    →", 0.444, Color("f6efd1"), 168.0)
	for area: Array in CITY_LIGHTS:
		var r: = atlas.roads[area[0]]
		for k in range(area[1], area[2], 32):
			if Districts.in_street(area[0], k): continue
			var i: = r.sample_index(k)
			if r.crossing[i] < 18 or r.structure[i] == 2: continue
			var dir: = 1 if (int(k / 32) % 2) == 0 else -1
			if entry(area[0], k, dir): continue
			var f: = dry_anchor(r, k, dir, r.widths[i] + 1.192)
			if r.structure[i] == 1: f = r.at(k, dir, r.widths[i] - 0.234)
			if r.structure[i] == 0 and on_pavement(f.origin, area[0], 0.738): continue
			add("ArcLamp", f)
			illumination(f * Vector3(-2.842, 7.756, 0), Color("ffe9bf"), false, 21.0)
			if r.structure[i] == 0:
				solid(f.translated_local(Vector3(0, 2, 0)), Vector3(0.239, 5.0, 0.239))

func power() -> void :
	for seq: Array in WIRES:
		var rd: = atlas.roads[seq[0]]
		var last_anchor: = Transform3D.IDENTITY
		for k in range(seq[1], seq[2], 48):
			if Districts.in_street(seq[0], k):
				last_anchor = Transform3D.IDENTITY
				continue
			if not ready_for(rd, k, 18.0) or entry(seq[0], k, seq[3]): continue
			var xf: = dry_anchor(rd, k, seq[3], rd.width + 6.29)
			if absf(xf.origin.y - rd.at(k).origin.y) > 3.0: continue
			if on_pavement(xf.origin, seq[0], 0.864):
				last_anchor = Transform3D.IDENTITY
				continue
			add("UtilityPole", xf)
			solid(xf.translated_local(Vector3(0, 2.7, 0)), Vector3(0.31, 6.0, 0.31))
			if last_anchor != Transform3D.IDENTITY and last_anchor.origin.distance_to(xf.origin) < 101.0:
				for offset: float in [-1.59, - 0.63, 1.59]:
					var x: = last_anchor * Vector3(offset, 9.0, 0)
					var end: = xf * Vector3(offset, 9.0, 0)
					var previous: = x
					for j in range(1, 7):
						var f: = j / 6.0
						var sag: = 4.0 * f * (1.0 - f) * (1.177 + 0.137 * absf(offset))
						var next: = x.lerp(end, f) - Vector3.UP * sag
						cable("PowerLine", previous, next)
						previous = next
			last_anchor = xf

func step(dt: float, near: Vector3, night: bool, quality: int, force: = false) -> void :
	tick -= dt
	if tick > 0 and not force: return
	tick = 0.177
	var candidates: Array[Vector2] = []
	for j in stations.size():
		if not night and not permanent[j]: continue
		var distance: = near.distance_squared_to(stations[j])
		if distance < 197.0 * 197.0: candidates.append(Vector2(distance, j))
	candidates.sort()
	var limit: = mini(candidates.size(), [3, 7, 12][quality])
	for i in lights.size():
		var light: = lights[i]
		light.visible = i < limit
		if light.visible:
			var j: = int(candidates[i].y)
			light.position = stations[j]
			light.light_color = tones[j]
			light.omni_range = lamp_radius[j]
			light.light_energy = (3.415 if permanent[j] else 6.078) * (1.0 - smoothstep(92.0, 197.0, sqrt(candidates[i].x)))
	active_lights = limit
