class_name RoadProfile
extends RefCounted

var path: String = "user://linefall_v1.json"
var index: = 3
var location: = Vector3.ZERO
var heading: = Vector3.FORWARD
var configs: Array[Dictionary] = []
var assists: Dictionary = Catalog.ASSISTS.duplicate()
var prefs: Dictionary = {"imperial": false, "show_fps": OS.has_feature("mobile"), "telemetry": false, "speed": true, "density": 0.30 if OS.has_feature("mobile") else 0.626, "volume": 0.79, "muted": false, "motor_vol": 1.0, "sfx_vol": 1.0, "music_vol": 0.8, "quality": 0 if OS.has_feature("mobile") else 1, "weather": 0, "hour": 16.22, "cycle": true, "dynamic": true, "camera": 0, "lights": 0, "music": false, "shake": true, "slow_crash": true, "fullscreen": false, "scale": 0.60 if OS.has_feature("mobile") else 1.0, "fps_cap": 60 if OS.has_feature("mobile") else 0, "auto_cool": OS.has_feature("mobile"), "steer_mode": 0, "btn_scale": 1.0, "btn_opacity": 0.85, "steer_sens": 1.0, "swap_sides": false, "haptics": OS.has_feature("mobile"), "auto_gas": false, "layout_preset": 0, "custom_pos": {}, "custom_layout": {}}
var best: Dictionary = {}
var collected: Dictionary = {}
var purchased: Dictionary = {}
var damage_map: Dictionary = {}
var photos: Dictionary = {}
var credits: = 0
var odometer: = 0.0
var destination: Variant = null
var loaded_position: = false
var restored: = false
var is_enabled: = true
var error: = OK

func initialize(use_file: = true) -> void :
	Catalog.boot()
	is_enabled = use_file
	configs.clear()
	for k in Catalog.FLEET.size():
		configs.append(Catalog.standard(k))
	if not use_file:
		return
	var data: = read_data(path)
	if data.is_empty(): data = read_data(path + ".bak")
	if data.is_empty(): return
	for key: String in ["car", "credits", "meters"]:
		if data.has(key) and not (data[key] is int or data[key] is float): data.erase(key)
	index = clampi(int(data.get("car", 3)), 0, Catalog.FLEET.size() - 1)
	credits = maxi(0, int(data.get("credits", 0)))
	odometer = maxf(0, float(data.get("meters", 0.0)))
	merge_known(assists, data.get("assist", {}))
	merge_known(prefs, data.get("settings", {}))
	if data.get("settings") is Dictionary and data.settings.get("custom_pos") is Dictionary:
		prefs.custom_pos = data.settings.custom_pos.duplicate()
	if data.get("settings") is Dictionary and data.settings.get("custom_layout") is Dictionary:
		prefs.custom_layout = data.settings.custom_layout.duplicate(true)
	prefs.quality = clampi(int(prefs.quality), 0, 2)
	prefs.scale = clampf(prefs.scale, 0.40, 1.0)
	prefs.fps_cap = int(prefs.fps_cap)
	if prefs.fps_cap not in [0, 30, 45, 60, 90, 120]: prefs.fps_cap = 60 if OS.has_feature("mobile") else 0
	prefs.steer_mode = clampi(int(prefs.steer_mode), 0, 2)
	prefs.btn_scale = clampf(float(prefs.btn_scale), 0.70, 1.40)
	prefs.btn_opacity = clampf(float(prefs.btn_opacity), 0.30, 1.0)
	prefs.steer_sens = clampf(float(prefs.steer_sens), 0.50, 2.0)
	prefs.layout_preset = clampi(int(prefs.layout_preset), 0, 3)
	prefs.hour = fposmod(prefs.hour, 24.0)
	prefs.weather = clampi(int(prefs.weather), 0, 4)
	prefs.density = clampf(prefs.density, 0, 1)
	prefs.volume = clampf(prefs.volume, 0, 1)
	prefs.motor_vol = clampf(float(prefs.motor_vol), 0.0, 1.0)
	prefs.sfx_vol = clampf(float(prefs.sfx_vol), 0.0, 1.0)
	prefs.music_vol = clampf(float(prefs.music_vol), 0.0, 1.0)
	prefs.camera = clampi(int(prefs.camera), 0, 3)
	prefs.lights = clampi(int(prefs.lights), 0, 2)
	for pair: Array in [[best, "best"], [collected, "collect"], [photos, "photos"], [purchased, "purchased"]]:
		if data.get(pair[1]) is Dictionary:
			for k: String in data[pair[1]]:
				var v: Variant = data[pair[1]][k]
				if v is bool or v is float or v is int:
					pair[0][k] = v
	if data.get("damage") is Dictionary:
		for model: String in Catalog.FLEET:
			if data.damage.get(model) is Dictionary: damage_map[model] = data.damage[model]
	if data.get("garage") is Array:
		for j in mini(Catalog.FLEET.size(), data.garage.size()):
			var record: Variant = data.garage[j]
			if record is Dictionary:
				merge_known(configs[j], record)
				sanitize(configs[j], j)
	if data.get("location") is Array and numbers(data.location, 6):
		var a: Array = data.location
		location = Vector3(float(a[0]), float(a[1]), float(a[2]))
		heading = Vector3(float(a[3]), float(a[4]), float(a[5])).normalized()
		loaded_position = location.is_finite() and heading.is_finite() and maxf(absf(location.x), absf(location.z)) < 1996.0 and location.y >= - 0.5 and location.y < 550
	if data.get("gps") is Array and numbers(data.gps, 3):
		var a: Array = data.gps
		destination = Vector3(a[0], a[1], a[2])
	restored = true

static func numbers(a: Array, count: int) -> bool:
	if a.size() != count: return false
	for x: Variant in a:
		if not (x is float or x is int) or not is_finite(x): return false
	return true

func merge_known(base: Dictionary, saved: Variant) -> void :
	if not saved is Dictionary: return
	for key in base:
		if not saved.has(key): continue
		var v: Variant = saved[key]
		if base[key] is Dictionary:
			merge_known(base[key], v)
		elif typeof(v) == typeof(base[key]):
			base[key] = v
		elif v is float or v is int:
			if base[key] is int: base[key] = int(v)
			elif base[key] is float: base[key] = float(v)

func sanitize(c: Dictionary, i: int) -> void :
	if not Color.html_is_valid(c.paint): c.paint = Catalog.cars[i].paint.to_html(false)
	c.style = clampi(c.style, 0, 1)
	c.rim = clampi(c.rim, 0, Catalog.ALLOYS.size() - 1)
	c.finish = clampi(c.finish, 0, 2)
	for k in Catalog.UPGRADES: c.stages[k] = clampi(c.stages[k], 0, 3)
	for t in Catalog.tunes: c.tune[t.key] = clampf(float(c.tune[t.key]), t.minimum, t.maximum)

func read_data(filename: String) -> Dictionary:
	if not FileAccess.file_exists(filename): return {}
	var reader: = JSON.new()
	if reader.parse(FileAccess.get_file_as_string(filename)) != OK or not reader.data is Dictionary: return {}
	if reader.data.get("version", -1) != 1: return {}
	return reader.data

func spawn(atlas: RoadAtlas) -> Transform3D:
	if not loaded_position: return atlas.poi_pose("valley")
	var id: = atlas.near(location, true)
	var r: = atlas.drives[id.x]
	var road: = r.at(r.distances[id.y])
	var right: = road.basis.x
	var v: = location - road.origin
	var h: = atlas.height(location.x, location.z)
	if absf(v.dot(right)) < r.widths[id.y] and v.length() < 12:
		var longitudinal: float = - v.dot(road.basis.z)
		road = r.at(r.distances[id.y] + longitudinal)
		h = road.origin.y + right.y * v.dot(right)
	if h < 0.5 or absf(h - location.y) > 4.8 or absf(heading.y) > 0.75 or heading.length_squared() < 0.85:
		return atlas.closest_pose(location, heading)
	return Transform3D(Basis.looking_at(heading, Vector3.UP), Vector3(location.x, h + 0.192, location.z))

func save() -> bool:
	if not is_enabled: return false
	var gps: Array = []
	if destination is Vector3:
		gps = [destination.x, destination.y, destination.z]
	var obj: = {"version": 1, "car": index, "location": [location.x, location.y, location.z, heading.x, heading.y, heading.z], "garage": configs, "assist": assists, "settings": prefs, "best": best, "collect": collected, "photos": photos, "damage": damage_map, "purchased": purchased, "credits": credits, "meters": odometer, "gps": gps}
	var output: = FileAccess.open(path + ".new", FileAccess.WRITE)
	if not output:
		error = FileAccess.get_open_error()
		return false
	output.store_string(JSON.stringify(obj, "  ", true, true))
	output.flush()
	error = output.get_error()
	output.close()
	if error != OK or read_data(path + ".new").is_empty(): return false
	var original: = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) and not read_data(path).is_empty():
		error = DirAccess.copy_absolute(original, original + ".bak")
		if error != OK: return false
	error = DirAccess.rename_absolute(original + ".new", original)
	return error == OK
