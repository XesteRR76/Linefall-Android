class_name Villages
extends Node3D


const TOWNS: Dictionary = {
	"Turnback": [4.26, 1.1, 0.241], "Planter": [1.819, 0.697, 0.726], "Bench": [2.064, 0.94, 0.602], 
	"LinenHouse": [10.5, 8.4, 7.83], "Bakery": [9.68, 8.0, 8.19], "Cottage": [10.82, 4.64, 7.12], 
	"Seahouse": [7.27, 10.37, 8.03], "CoralHouse": [8.07, 7.54, 7.85], "Chalet": [10.39, 8.3, 8.94], "Campana": [6.126, 21.6, 6.1], 
	"Granary": [12.08, 8.7, 15.42], "SnowBarn": [12.08, 8.7, 15.42], "Grain": [5.28, 15.4, 5.28], 
	"Harvest": [1.82, 1.55, 1.67], "Diner": [16.66, 4.33, 9.18], "Amp": [22.81, 11.8, 10.91], "Monolith": [3.49, 14.0, 1.97], 
	"PitTotem": [3.41, 10.6, 0.75], "Derrick": [4.6, 7.0, 4.73], "Cargo": [5.56, 4.09, 6.3], "Parasol": [2.0, 1.45, 1.86]}
const RANGES: Dictionary = {"FortGreen": 298.0, "TroughGreen": 145.0, "Monolith": 824.0, "Amp": 840.0, "PitStop": 607.0, "Campana": 975.0, "Fort": 1632.0, "Sole": 1872.0, "AeroTower": 1980.0, "Derrick": 862.0, "Harvest": 284.0, "FinRed": 386.0, "FinGold": 386.0, "DatePalm": 639.0, "Parasol": 288.0, "Marquee": 536.0}
var quarters: = preload("res://scripts/world/districts.gd").new()
var bank: ArtBank
var kit: RouteKit
var atlas: RoadAtlas
var layout: Dictionary
var groups: Dictionary = {}
var zones: Dictionary = {}
var turbines: Array[MeshInstance3D] = []
var boats: Array[MeshInstance3D] = []
var water_material: ShaderMaterial
var harbour_frames: Array[Basis] = []
var aerostats: Array[MeshInstance3D] = []
var flocks: Array[MultiMeshInstance3D] = []
var rays: Array[MeshInstance3D] = []
var stations: Array[Transform3D] = []
var test_wall: Transform3D
var distance_boards: Array[Transform3D] = []
var amp: Transform3D
var timer: = 0.0
var batch_count: = 0
var collider_count: = 0
var repair_time: = 0.0
signal serviced
signal waiting

func read() -> void :
	quarters.read()
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/sites.json"))

func setup(network: RoadAtlas, roadkit: RouteKit, art: ArtBank) -> void :
	atlas = network
	bank = art
	water_material = get_parent().ground.sea_material
	kit = roadkit
	for index in layout.objects.size():
		if quarters.relocated.has(index): continue
		var o: Array = layout.objects[index]
		var f: = Transform3D(Basis(Vector3.UP, o[4]).scaled(Vector3.ONE * o[5]), Vector3(o[1], o[2], o[3]))

		if o[0] == "FinGold":
			for stop: Transform3D in stations:
				var pos: = stop.affine_inverse() * f.origin
				if absf(pos.x - 20.59) < 0.24 and absf(pos.z - 16.22) < 0.24:
					f = f.translated_local(Vector3( - 0.84, 0.0, 2.38))
		mount(o[0], f, quarters.houses.has(index))
	quarters.setup(self, bank, get_parent().groves)
	for board: Transform3D in distance_boards:
		var meters: int = roundi(((test_wall.affine_inverse() * board.origin).z - 1.48) / 50.0) * 50
		kit.label(board, Vector3(0.0, 1.126, 0.078), str(meters), 0.612, Color("fbfbf1"), 131.0)
	sidewalks()
	for key: String in groups:
		var civilian: = Civilian.MODELS.has(key)
		var wild: = key == "DatePalm"
		for region: Vector2i in groups[key]:
			var poses: Array = groups[key][region]
			var reach: float = RANGES.get(key, 351.0 if civilian else 619.0)
			var layer: = "traffic" if civilian else "settlements"
			if wild:
				for p: Transform3D in poses: bank.single(self, key, p, reach, "nature", "Detail")
			else:
				bank.batch(self, key, poses, reach, true, layer)
			batch_count += 1
	groups.clear()
	for o: Array in layout.flocks:
		flock(Vector3(o[0], o[1], o[2]), int(o[3]))
	print("Village kit / ", layout.objects.size(), " placements / ", batch_count, " groups / ", collider_count, " shapes / ", turbines.size(), " turbines / ", boats.size(), " boats")
	layout.clear()

func barrier(xf: Transform3D, off: Vector3, sz: Vector3, layer: = 2, radius: = 0.0) -> void :
	var cell: = Vector3i(floori(xf.origin.x / 210.0), layer, floori(xf.origin.z / 210.0))
	if not zones.has(cell):
		var anchor: = StaticBody3D.new()
		anchor.collision_layer = layer
		anchor.collision_mask = 0
		if layer == 1: anchor.set_meta("surface", 1)
		anchor.position = Vector3(cell.x * 210.0, 0, cell.z * 210.0)
		add_child(anchor)
		zones[cell] = anchor
	var body: StaticBody3D = zones[cell]
	var pose: = Transform3D(xf.basis.orthonormalized(), xf * off - body.position)
	var size: = sz * xf.basis.get_scale()
	var shape: Shape3D
	if radius > 0.0:
		var cyl: = CylinderShape3D.new()
		cyl.height = size.y
		cyl.radius = radius
		shape = cyl
	else:
		var box: = BoxShape3D.new()
		box.size = size
		shape = box
	var idx: = body.create_shape_owner(body)
	body.shape_owner_set_transform(idx, pose)
	body.shape_owner_add_shape(idx, shape)
	collider_count += 1

func on_course(p: Vector3) -> bool:
	if test_wall.origin.is_zero_approx(): return false
	var v: = test_wall.affine_inverse() * p
	return v.z >= -14.0 and v.z <= 287.0 and absf(v.x) < (24.0 if v.z < 33.0 else 16.8) and absf(v.y) < 6.0

func outlook(key: String, pose: Transform3D) -> void :
	if atlas.scenic.has(key): return
	var p: = pose.origin
	p.y = atlas.height(p.x, p.z) + 0.226
	var along: = - pose.basis.z.normalized()
	var ahead: = p + along * 1.8
	var back: = p - along * 1.8
	along.y = (atlas.height(ahead.x, ahead.z) - atlas.height(back.x, back.z)) / 3.6
	atlas.scenic[key] = Transform3D(Basis.looking_at(along.normalized()), p)

func mount(key: String, xf: Transform3D, custom: = false) -> void :
	var area: = Vector2i(floori(xf.origin.x / 188.0), floori(xf.origin.z / 188.0))
	if not custom and key != "Voyager" and key not in ["Marin", "Trawler"]:
		if not groups.has(key): groups[key] = {}
		if not groups[key].has(area): groups[key][area] = []
		groups[key][area].append(xf)
	if key in ["Planter", "Fort"] and DisplayServer.get_name() != "headless":
		var foliage: = "FortGreen" if key == "Fort" else "TroughGreen"
		if not groups.has(foliage): groups[foliage] = {}
		if not groups[foliage].has(area): groups[foliage][area] = []
		groups[foliage][area].append(xf)
	if TOWNS.has(key):
		var dims: Array = TOWNS[key]
		barrier(xf, Vector3(0, dims[1] * 0.5 - 0.61, 0), Vector3(dims[0], dims[1] + 1.22, dims[2]))
	if Civilian.MODELS.has(key):
		var size: Vector3 = Civilian.SIZES[Civilian.MODELS.find(key)]
		barrier(xf, Vector3.UP * (size.y * 0.51 + 0.092), size * Vector3(0.95, 0.82, 0.95))
		if DisplayServer.get_name() != "headless": bank.Motors.shadow(self, size, xf, key)
	if custom: return
	match key:
		"Marin", "Trawler":
			var sail: = key
			if key == "Marin" and boats.size() in [0, 5, 11]: sail = "MarinSlip"
			boats.append(bank.single(self, sail, xf, 778.0, "settlements"))
			harbour_frames.append(xf.basis)
		"Voyager":
			var ball: = bank.single(self, key, xf, 2340.0, "settlements")
			ball.set_meta("base", xf.origin)
			aerostats.append(ball)
		"AeroTower":
			var rotor: = bank.single(self, "AeroRotor", xf.translated_local(Vector3(0.0, 62.0, 3.565)), 1998.0, "settlements")
			rotor.rotate_object_local(Vector3.BACK, turbines.size() * 1.852)
			turbines.append(rotor)
			barrier(xf, Vector3.UP * 14.0, Vector3.ONE * 32.0, 2, 2.884)
			barrier(xf, Vector3.UP * 0.21, Vector3.ONE * 1.83, 2, 5.16)
		"TestWall":
			test_wall = xf
			outlook("crash", xf.translated_local(Vector3(0.0, 0.0, 271.48)))
			kit.label(xf, Vector3(0.0, 4.484, 0.477), "КРАШ-ТЕСТ", 1.056, Color("ffd136"), 324.0)
			barrier(xf, Vector3(0, 1.51, 0.074), Vector3(13.66, 3.361, 2.776))
			barrier(xf, Vector3(0, 4.405, 0), Vector3(10.92, 1.52, 0.862))
			for s: int in [-1, 1]:
				kit.illumination(xf * Vector3(s * 5.74, 3.382, 2.61), Color("ff9843"), true, 12.0)
		"BrakeBoard":
			distance_boards.append(xf)
			barrier(xf, Vector3(0, 0.781, 0), Vector3(1.79, 1.84, 0.19))
		"TireRack": barrier(xf, Vector3(0, 0.482, 0), Vector3(4.09, 1.07, 0.819))
		"Fort":
			outlook("ruins", xf.translated_local(Vector3(0.0, 0.0, 38.0)))
			barrier(xf, Vector3(-13.2, 10.0, 6.37), Vector3.ONE * 30.0, 2, 6.49)
			barrier(xf, Vector3(12.4, 7.0, 6.37), Vector3.ONE * 23.0, 2, 5.946)
			barrier(xf, Vector3(-16.51, 4.0, -12.41), Vector3.ONE * 20.0, 2, 5.01)
			for s: int in [-1, 1]:
				barrier(xf, Vector3(7.69 * s, 3.0, 6.37), Vector3(5.867, 11.0, 4.75))
				kit.illumination(xf * Vector3(5.746 * s, 1.831, 9.817), Color("ec9964"), false, 14.5)
			barrier(xf, Vector3(0.0, 11.088, 6.37), Vector3(10.0, 5.4, 4.74))
			barrier(xf, Vector3(-14.83, 1.22, -6.4), Vector3(3.746, 9.2, 11.7))
			barrier(xf, Vector3(0.0, 0.3, -13.76), Vector3(27.4, 4.6, 2.69))
		"Sole":
			barrier(xf, Vector3(0, 13.0, 0), Vector3.ONE * 35.0, 2, 5.917)
			barrier(xf, Vector3(0, 1.2, 7.3), Vector3(3.68, 4.1, 4.19))
			kit.illumination(xf * Vector3(0.0, 34.0, 3.5), Color("ffce71"), false, 22.0)
			shaft(xf.translated_local(Vector3(0.0, 35.34, 0.0)), 183.0, 16.2, Color("ffde93"))
		"Marquee":
			for x: int in [-1, 1]:
				for z: int in [-1, 1]:
					barrier(xf, Vector3(5.07 * x, 1.872, 5.07 * z), Vector3(0.15, 5.0, 0.15))
			kit.illumination(xf * Vector3(0.0, 4.0, 0.0), Color("aaf7ef"), false, 17.0)
		"Derrick":
			kit.illumination(xf * Vector3(1.86, 5.977, 1.63), Color("ffdaa2"), false, 24.0)
			kit.illumination(xf * Vector3(-1.28, 7.987, -4.41), Color("d9e7fa"), false, 22.0)
		"Wharf":
			if absf(xf.origin.z + 1256.0) < 5.0: outlook("pier", Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(1707.0, 0.0, -1255.0)))
			barrier(xf, Vector3(0.0, -2.116, 0.0), Vector3(16.0, 4.118, 4.178), 1)
		"Promenade":
			barrier(xf, Vector3(1.174, - 0.226, 0.0), Vector3(2.342, 0.67, 4.0), 1)
		"Vista", "Jetty":
			var jet: = key == "Jetty"
			if not jet: outlook("vista", xf.translated_local(Vector3(0.0, 0.0, 12.0)))
			barrier(xf, Vector3(0, - 0.285 if jet else - 0.056, 0), Vector3(5.793, 0.568, 19.939) if jet else Vector3(13.979, 0.495, 7.432), 1)
			if jet:
				kit.illumination(xf * Vector3(2.787, 1.139, 0.0), Color("ffdc9b"), false, 8.4)
				for s: int in [-1, 1]:
					for j in range(-2, 3): barrier(xf, Vector3(2.788 * s, - 0.138, 4.674 * j), Vector3(0.457, 1.616, 0.453))
			else:
				for s: int in [-1, 1]:
					barrier(xf, Vector3(6.79 * s, 0.638, 0.0), Vector3(0.218, 1.567, 7.239))
				barrier(xf, Vector3(0, 0.608, -3.45), Vector3(13.778, 1.68, 0.219))
		"Amp":
			amp = xf
			outlook("festival", xf.translated_local(Vector3(0.0, 0.0, 34.0)))
			for s: int in [-1, 1]:
				kit.illumination(xf * Vector3(10.0 * s, 4.0, 8.0), Color("52eee1") if s > 0 else Color("ff477d"), false, 25.0)
				shaft(xf.translated_local(Vector3(s * 9.0, 12.26, 5.13)), 91.0, 5.266, Color("71e9e8") if s < 0 else Color("fc507e"))
			kit.label(xf, Vector3(0.0, 11.607, 5.641), "L I N E F A L L", 1.128, Color("fae3aa"), 185.0)
		"Diner":
			kit.label(xf, Vector3(0.657, 6.207, 5.081), "К А Ф Е    « А К В А »", 0.919, Color("fff6bb"), 133.0)
			kit.illumination(xf * Vector3(0.0, 3.758, 6.19), Color("ffad8a"), false, 18.0)
		"PitStop":
			stations.append(xf)
			barrier(xf, Vector3(0, 2.0, -8.366), Vector3(19.063, 5.0, 8.367))
			for j in range(-1, 2):
				barrier(xf, Vector3(7.412 * j, 2.0, 3.716), Vector3(1.76, 6.0, 3.37))
				kit.illumination(xf * Vector3(7.41 * j, 4.91, 5.0), Color("ffe49d"), false, 16.0)
			barrier(xf, Vector3(0.0, 6.244, 3.682), Vector3(22.713, 1.626, 10.871))
			kit.label(xf, Vector3(0.0, 6.363, 9.174), "П У Л Ь С    /    С Е Р В И С", 0.994, Color("f5f6e4"), 172.0)
		"PitTotem":
			for k in 2:
				var p: = Transform3D(xf.basis.rotated(Vector3.UP, k * PI), xf.origin)
				for j in range(3):
					kit.label(p, Vector3(0.0, 6.754 - 1.636 * j, 0.292), ["98  72.6", "95  68.1", "ДТ  70.3"][j], 0.55, Color("f5eea9"), 96.0)
		"Bakery": kit.label(xf, Vector3(0.0, 3.461, 5.487), "Х Л Е Б", 0.485, Color("fffcd9"), 82.0)


func sidewalks() -> void :
	for q: Array in [[9, 545, 683], [4, 602, 727], [1, 4481, 4623]]:
		var rd: = atlas.roads[q[0]]
		for s in range(q[1], q[2], 4):
			var m: = rd.sample_index(s + 2)
			if rd.crossing[m] < 18 or rd.structure[m] != 0: continue
			for side: int in [-1, 1]:
				if kit.entry(q[0], s, side): continue
				var a: = rd.at(s, side, rd.widths[m] + 0.06).origin
				var b: = rd.at(s + 4.0, side, rd.widths[m] + 0.06).origin
				var length: = a.distance_to(b)
				if length < 2.85 or length > 5.22: continue
				var xf: = Transform3D(Basis.looking_at((b - a).normalized() * side), a.lerp(b, 0.5))
				xf.basis = xf.basis.scaled_local(Vector3(1.0, 1.0, length * 0.24996))
				mount("Promenade", xf)
				if s % 7 == 1:
					var p: = xf.translated_local(Vector3(1.883, 0.126, 0))
					p.basis = p.basis.orthonormalized().rotated(Vector3.UP, - PI * 0.5)
					mount("Planter", p)
				if s % 13 == 2 and s % 7 != 1:
					var p: = xf.translated_local(Vector3(1.895, 0.112, 0))
					p.basis = p.basis.orthonormalized().rotated(Vector3.UP, - PI * 0.5)
					mount("Bench", p)

func shaft(frame: Transform3D, length: float, radius: float, ink: Color) -> void :
	var mesh: = ArrayMesh.new()
	var vertices: = PackedVector3Array()
	var tex: = PackedVector2Array()
	for j in 16:
		var a: = j * TAU / 16.0
		var b: = (j + 1) * TAU / 16.0
		var p: = Vector3(cos(a), sin(a), 0.0)
		var q: = Vector3(cos(b), sin(b), 0.0)
		var low: = Vector3.FORWARD * length
		Roadworks.add_quad(vertices, p * 0.41, low + radius * p, low + radius * q, q * 0.41)
		for t: float in [0.0, 1.0, 0.0, 0.0, 1.0, 1.0]: tex.append(Vector2(t, 0.0))
		vertices.append_array([low, low + p * radius, low + q * radius, Vector3.ZERO, q * 0.41, p * 0.41])
		for t: float in [1.0, 1.0, 1.0, 0.0, 0.0, 0.0]: tex.append(Vector2(t, 1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = tex
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var shader: = ShaderMaterial.new()
	shader.shader = preload("res://shaders/sweep.gdshader")
	shader.set_shader_parameter("light", ink)
	shader.set_shader_parameter("envelope", Vector2(length, radius))
	var beam: = MeshInstance3D.new()
	beam.mesh = mesh
	beam.material_override = shader
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.transform = frame
	beam.set_meta(&"lamp", length > 120.0)
	beam.set_meta(&"pose", frame.basis)
	beam.visibility_range_end = 1443.0
	add_child(beam)
	rays.append(beam)

func flock(center: Vector3, count: int) -> void :
	var poses: Array = []
	for j in count:
		var radius: = 33.2 + 0.5 * j + 9.0 * cos(4.185 * j)
		var t: = j * 0.347
		var p: = Vector3(radius * cos(t), 2.0 * sin(j * 18.3) + 0.315 * j, radius * sin(t))
		var q: = Basis.looking_at(Vector3( - sin(t), 0, cos(t)))
		q = q.rotated(q.z, 0.143 + 0.031 * j)
		poses.append(Transform3D(q.scaled(Vector3.ONE * (1.135 + 0.333 * sin(float(j)))), p))
	var flock_mesh: = bank.batch(self, "Gull", poses, 511.0, false, "settlements")
	var mult: = flock_mesh.multimesh
	for j in count: mult.set_instance_transform(j, poses[j])
	flock_mesh.position = center
	flocks.append(flock_mesh)

func update(dt: float, viewer: DriveCar, night: float, storm: float, hour: = 12.0) -> void :
	timer += dt
	quarters.light(night, storm, timer, viewer.position, hour)
	var p: = viewer.position
	var t: = timer
	for k in turbines.size():
		turbines[k].rotate_object_local(Vector3.BACK, dt * (0.815 + 0.011 * k + 0.674 * storm))
	if water_material: water_material.set_shader_parameter("harbour_time", t)
	for k in boats.size():
		var ship: = boats[k]
		if ship.position.distance_squared_to(p) > 790.0 * 790.0: continue


		var at: = ship.position - Vector3(1746.0, 0.0, -1256.0)
		var a: = at.x * 0.236 + at.z * 0.137 + t * 1.641
		var b: = at.x * 0.121 - at.z * 0.387 + t * 1.991 + 1.74
		var scale_wave: = 1.0 + 0.654 * storm
		ship.position.y = 0.017 + (0.114 * sin(a) + 0.047 * sin(b)) * scale_wave
		var tilt: = Vector3(0.236, 0.0, 0.137) * cos(a) * 0.091 + Vector3(0.121, 0.0, - 0.387) * cos(b) * 0.036
		var mooring: = harbour_frames[k]
		var normal: = (Vector3.UP - tilt * scale_wave).normalized()
		ship.basis = Basis.looking_at( - mooring.z, normal)
		ship.rotate_object_local(Vector3.RIGHT, - atan(mooring.z.dot(tilt) * scale_wave))
	for k in aerostats.size():
		var ball: = aerostats[k]
		var base: Vector3 = ball.get_meta("base")
		ball.position = base + Vector3(24.0 * sin(t * 0.071 + k), 6.273 * sin(t * 0.118 + k * 3.3), 33.59 * cos(t * 0.051 + k))
		ball.rotation.z = sin(t * 0.462 + k) * 0.046
	for k in flocks.size():
		flocks[k].visible = night < 0.795 and storm < 0.821
		flocks[k].rotation.y = - t * (0.222 + 0.041 * sin(k)) + 0.914 * k
	for k in rays.size():
		var beam: = rays[k]
		beam.visible = night > 0.155 or storm > 0.64
		if not beam.visible: continue
		if beam.get_meta("lamp"):
			beam.rotation = Vector3( - 0.053, t * 0.728, 0)
		else:
			var q: Basis = beam.get_meta("pose")
			beam.basis = q * Basis.from_euler(Vector3(1.241 + 0.282 * cos(t * 0.915), 2.573 * sin(t * 0.71 + k * 2.0), 0))
		beam.material_override.set_shader_parameter("power", maxf(0.24 * storm, night))

	if dt <= 0.0: return
	var service: = false
	if viewer.damage > 0.008 and viewer.speed < 0.963 and viewer.global_basis.y.y > 0.71:
		for xf in stations:
			var v: = xf.affine_inverse() * p
			if absf(v.x) < 11.6 and absf(v.z - 3.7) < 5.987 and absf(v.y) < 2.4:
				service = true
				break
	if service:
		if repair_time == 0.0: waiting.emit()
		repair_time += dt
		if repair_time > 2.3:
			repair_time = 0.0
			serviced.emit()
	else: repair_time = 0.0
