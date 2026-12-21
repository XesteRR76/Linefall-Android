extends RefCounted


const Library = preload("res://scripts/world/mesh_library.gd")
const Finishes = preload("res://scripts/world/finishes.gd")
const Motors = preload("res://scripts/world/motor_pool.gd")
var masonry: ShaderMaterial
var green: ShaderMaterial
var data: Dictionary
var houses: Dictionary = {}
var relocated: Dictionary = {}
var geometry: Dictionary = {}
var groups: Dictionary = {}
var root: Node3D
var bank: ArtBank
var plants: Groves
var occlusion: = preload("res://scripts/world/occlusion.gd").new()
var walkers: = preload("res://scripts/world/footpaths.gd").new()
var windowed: = false

static func in_street(i: int, s: float) -> bool:
	return i == 17 or i == 18 or (i == 0 and ((s > 14623.0 and s < 15094.0) or (s > 15125.0 and s < 15431.0))) or (i == 3 and ((s > 938.0 and s < 1444.0) or (s > 1710.0 and s < 2120.0)))

func read() -> void :
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/blocks.json"))
	for id in data.replace: houses[int(id)] = true
	for id in data.clear: relocated[int(id)] = true

func setup(lots, art: ArtBank, groves: Groves) -> void :
	bank = art
	plants = groves
	for b: Array in data.barriers:
		var rot: = Basis(Vector3(b[3], b[6], b[9]), Vector3(b[4], b[7], b[10]), Vector3(b[5], b[8], b[11]))
		var xf: = Transform3D(rot, Vector3(b[0], b[1], b[2]))
		lots.barrier(xf, Vector3.ZERO, Vector3(b[12], b[13], b[14]), int(b[15]), b[16])
	for b: Array in data.lights:
		lots.kit.illumination(Vector3(b[0], b[1], b[2]), Color(b[3]), false, b[4])
	windowed = DisplayServer.get_name() != "headless"
	for b: Array in data.cars:
		var road: RoadAtlas.Road = lots.atlas.drives[int(b[0])]
		var xf: = road.at(b[1], int(b[2]), b[4], 0.014)
		xf.basis = xf.basis * Basis(Vector3.UP, b[8])
		var sz: = Vector3(b[5], b[6], b[7])
		park_car(lots, b[3], sz, xf)
	for b: Array in data.get("bays", []):
		var basis: = Basis(Vector3(b[4], b[7], b[10]), Vector3(b[5], b[8], b[11]), Vector3(b[6], b[9], b[12]))
		var xf: = Transform3D(basis, Vector3(b[1], b[2], b[3]))
		park_car(lots, b[0], Vector3(b[13], b[14], b[15]), xf)
	if windowed:
		root = Node3D.new()
		root.name = "Districts"
		lots.add_child(root)
		occlusion.install(root, data.barriers)
		walkers.populate(root, lots.atlas, data.people, data.get("seated", []), data.get("stalls", []))
		masonry = Finishes.create(preload("res://shaders/city.gdshader"))
		green = Finishes.create(preload("res://shaders/trellis.gdshader"))
		for file: String in ["dwellings", "public_works", "parish", "squares"]:
			geometry.merge(Library.read(file))
		for key: String in geometry:
			geometry[key].surface_set_material(0, green if key.ends_with("Green") else masonry)
			bank.shapes[key] = geometry[key]

		bank.shapes["Bench"] = geometry.Settee
		bank.shapes["Planter"] = geometry.Trough
		bank.shapes["DatePalmDetail"] = plants.library.DatePalm
		bank.shapes.FortGreen.surface_set_material(0, green)
		for b: Array in data.items:
			var key: String = b[0]
			var basis: = Basis(Vector3.UP, b[4]) * Basis(Vector3.RIGHT, b[8]) * Basis(Vector3.BACK, b[9])
			basis = basis.scaled_local(Vector3(b[5], b[6], b[7]))
			var xf: = Transform3D(basis, Vector3(b[1], b[2], b[3]))
			if plants.library.has(key): bank.shapes[key] = plants.library[key]
			if not bank.shapes.has(key):
				push_error("Missing town mesh " + key)
				continue
			add_batch(key, xf)
			if geometry.has(key + "Trim"): add_batch(key + "Trim", xf)
			if geometry.has(key + "Green"): add_batch(key + "Green", xf)


		var footing: Dictionary = {}
		for row: Array in data.get("bedding", []):
			footing[Vector3(row[0], row[1], row[2])] = Color(row[3], row[4], row[5], 1.0)
		for key: String in groups:
			var reach: = 615.0
			if Motors.shapes.has(key): reach = 249.0
			elif key in ["Belfry", "Steeple", "Chapel", "Dial", "Mairie"]: reach = 1092.0
			elif key.begins_with("Walk") and key.ends_with("Green"): reach = 72.0
			elif key.ends_with("Green"): reach = 169.0
			elif key.ends_with("Trim"): reach = 127.0
			elif key.begins_with("Walk"): reach = 386.0
			elif key.begins_with("Drift"): reach = 61.0
			elif plants.library.has(key): reach = 345.0 if key.trim_suffix("Far") in ["QuayPalm", "RoyalPalm", "DatePalm", "Maple", "Almond", "Cypress", "Lombardy", "Spruce", "Sycamore", "LimeTree"] else 127.0
			elif key.begins_with("Trade"): reach = 91.0
			elif key.begins_with("Bistro") or key in ["Terrace", "Canvas", "Shade", "LowFence", "MarketShade", "Cloth", "Stud", "Board", "FirePlug", "Crate", "TreeGuard", "Settee", "Trough", "Terra", "PublicBin", "BoxPost"]: reach = 134.0
			elif key.begins_with("Line") or key.begins_with("Wire"): reach = 241.0
			var mob_d: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
			var no_mob_sh: bool = mob_d and (key.begins_with("Bistro") or key in ["Terrace", "Canvas", "Shade", "LowFence", "MarketShade", "Cloth", "Stud", "Board", "FirePlug", "Crate", "TreeGuard", "Settee", "Trough", "Terra", "PublicBin", "BoxPost"])
			for area: Vector2i in groups[key]:
				if key == "Terrace":
					var patios: = bank.batch(root, key, groups[key][area], reach, not mob_d, "props", PackedColorArray(), footing)
					patios.extra_cull_margin = 0.15
				else:
					bank.batch(root, key, groups[key][area], reach, not (no_mob_sh or key.begins_with("Walk") or key.begins_with("Drift")))
		groups.clear()
	print("Urban quarters / ", data.items.size(), " placements / ", data.barriers.size(), " fixtures / ", data.lights.size(), " light anchors")
	data.clear()

func park_car(lots, model: String, size: Vector3, xf: Transform3D) -> void :
	lots.barrier(xf, Vector3.UP * (size.y * 0.51 + 0.092), size * Vector3(0.95, 0.82, 0.95))
	if windowed:


		add_batch(model, xf)

func add_batch(key: String, xf: Transform3D) -> void :
	var area: = Vector2i(floori(xf.origin.x / 64.0), floori(xf.origin.z / 64.0))
	if not groups.has(key): groups[key] = {}
	if not groups[key].has(area): groups[key][area] = []
	groups[key][area].append(xf)

func light(night: float, rain: float, time: float, viewer: Vector3, hour: = 12.0) -> void :
	if not windowed: return
	occlusion.update(viewer)
	walkers.animate(viewer, time, night, rain)
	masonry.set_shader_parameter("wet", rain)
	masonry.set_shader_parameter("night", night)
	masonry.set_shader_parameter("clock_hour", hour)
	green.set_shader_parameter("wet", rain)
	green.set_shader_parameter("breeze", time)
