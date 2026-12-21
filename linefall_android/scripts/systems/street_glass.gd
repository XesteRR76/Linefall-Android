extends Node






const Motors = preload("res://scripts/world/motor_pool.gd")
const Districts = preload("res://scripts/world/districts.gd")
const WIDTH = 64.0
const HEIGHT = 18.0
const LIFT = 7.65
var receivers: Array[ShaderMaterial] = []
var strips: Array[SubViewport] = []
var sensors: Array[Camera3D] = []
var light: Environment
var enabled: = false
var compatibility: = false
var active: = -1
var next: = -1
var timer: = 0.0
var origin: = Vector3.INF
var pose: = Transform3D.IDENTITY
var last_hour: = -1.0
var last_cover: = -1.0
var period: = 0.0
var previous: = Vector3.INF




class Elevation:
	extends RefCounted
	signal unavailable(plate)
	var maps: Array[Texture2DRD] = [Texture2DRD.new(), Texture2DRD.new()]
	var layers: Array[RID] = []
	var extent: Vector2i
	var available: = false
	var copies: = 0
	var rejected: = false

	func reserve() -> void :
		var rd: = RenderingServer.get_rendering_device()
		if not rd:
			ready.call_deferred(false)
			return
		var fmt: = RDTextureFormat.new()
		fmt.width = extent.x
		fmt.height = extent.y
		fmt.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		if not rd.texture_is_format_supported_for_usage(fmt.format, fmt.usage_bits):
			ready.call_deferred(false)
			return
		fmt.add_shareable_format(fmt.format)
		fmt.add_shareable_format(RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB)
		for i in 2:
			var rid: = rd.texture_create(fmt, RDTextureView.new())
			if not rid.is_valid():
				discard()
				ready.call_deferred(false)
				return
			layers.append(rid)
			maps[i].texture_rd_rid = rid
		ready.call_deferred(true)

	func ready(ok: bool) -> void :
		available = ok
		rejected = not ok
		if rejected: unavailable.emit(self)

	func update(west: RID, east: RID) -> void :
		var rd: = RenderingServer.get_rendering_device()
		if not rd or layers.size() != 2:
			ready.call_deferred(false)
			return
		var pair: = [RenderingServer.texture_get_rd_texture(west), RenderingServer.texture_get_rd_texture(east)]
		for src: RID in pair:
			if not rd.texture_is_valid(src):
				ready.call_deferred(false)
				return
			var fmt: = rd.texture_get_format(src)
			if fmt.format != RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM or fmt.width != extent.x or fmt.height != extent.y or not (fmt.usage_bits & RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT):
				ready.call_deferred(false)
				return
		for i in 2:
			if rd.texture_copy(pair[i], layers[i], Vector3.ZERO, Vector3.ZERO, Vector3(extent.x, extent.y, 1), 0, 0, 0, 0) != OK:
				ready.call_deferred(false)
				return
		copies += 1

	func discard() -> void :
		var rd: = RenderingServer.get_rendering_device()
		for tex in maps: tex.texture_rd_rid = RID()
		for rid in layers:
			if rd and rd.texture_is_valid(rid): rd.free_rid(rid)
		layers.clear()

var cache: Dictionary = {}
var bound: Elevation
var fixed_bindings: = not OS.get_cmdline_user_args().has("--direct-glass")

func allocate(size: Vector2i) -> void :
	if not fixed_bindings or cache.has(size): return
	var plate: = Elevation.new()
	plate.extent = size
	plate.unavailable.connect(use_capture)
	cache[size] = plate
	RenderingServer.call_on_render_thread(plate.reserve)



func use_capture(plate: Elevation) -> void :
	if bound != plate or active < 0: return
	bound = null
	var west: = strips[active].get_texture()
	var east: = strips[active + 1].get_texture()
	for material in receivers:
		material.set_shader_parameter("street_west", west)
		material.set_shader_parameter("street_east", east)

func setup(lots: Districts, traffic) -> void :
	if DisplayServer.get_name() == "headless": return
	var method: = RenderingServer.get_current_rendering_method()
	if method not in [&"forward_plus", &"gl_compatibility"]: return
	compatibility = method == &"gl_compatibility"
	if compatibility:
		fixed_bindings = false
		if OS.get_cmdline_user_args().has("--plain-shops"): return
	if not lots.masonry or not Motors.parked: return
	enabled = true
	name = "StreetGlass"
	receivers = [lots.masonry, Motors.parked, Motors.windows]
	for car: Civilian in traffic.pool:
		if car.draw and car.draw.paint: receivers.append(car.draw.paint)
	light = Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color(0, 0, 0, 0)
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	light.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	light.tonemap_exposure = 0.457
	for i in 4:
		var texture: = SubViewport.new()
		texture.render_target_update_mode = SubViewport.UPDATE_DISABLED
		texture.transparent_bg = not compatibility
		texture.size = Vector2i(128, 36)
		texture.positional_shadow_atlas_size = 0
		texture.mesh_lod_threshold = 3.0
		add_child(texture)
		strips.append(texture)
		var sensor: = Camera3D.new()
		sensor.projection = Camera3D.PROJECTION_ORTHOGONAL
		sensor.size = HEIGHT
		sensor.near = 1.48
		sensor.far = 31.0
		sensor.environment = light
		sensor.cull_mask = 8
		texture.add_child(sensor)
		sensor.current = true
		sensors.append(sensor)

func clear() -> void :
	if active < 0 and next < 0: return
	for material in receivers:
		material.set_shader_parameter("street_visible", false)
		material.set_shader_parameter("street_west", null)
		material.set_shader_parameter("street_east", null)
	active = -1
	next = -1
	bound = null
	origin = Vector3.INF

func _exit_tree() -> void :
	clear()
	receivers.clear()
	for plate: Elevation in cache.values(): RenderingServer.call_on_render_thread(plate.discard)
	cache.clear()

func relight(player: Vector3, sky: Climate, atlas: RoadAtlas) -> void :
	if not enabled: return
	last_hour = -100.0
	step(0.0, player, sky, atlas)


	if next >= 0 and not RenderingServer.frame_post_draw.is_connected(bind_map):
		RenderingServer.frame_post_draw.connect(bind_map, CONNECT_ONE_SHOT)

func bind_map() -> void :
	if next < 0: return
	var chart: = pose.affine_inverse()
	var west: Texture2D = strips[next].get_texture()
	var east: Texture2D = strips[next + 1].get_texture()
	var plate: Elevation = cache.get(strips[next].size)
	if plate and plate.available:
		RenderingServer.call_on_render_thread(plate.update.bind(west.get_rid(), east.get_rid()))
		west = plate.maps[0]
		east = plate.maps[1]
	else: plate = null
	var replace: = not plate or plate != bound
	for material in receivers:
		if replace:
			material.set_shader_parameter("street_west", west)
			material.set_shader_parameter("street_east", east)
			material.set_shader_parameter("street_visible", true)
		material.set_shader_parameter("street_chart", chart)
	bound = plate
	active = next
	next = -1

func step(dt: float, player: Vector3, sky: Climate, atlas: RoadAtlas) -> void :
	if not enabled: return
	if sky.quality < 1:
		clear()
		period = 0.0
		return
	if next >= 0: bind_map()
	period -= dt
	timer += dt
	var changed: = absf(last_hour - sky.hour) > 0.223 or absf(last_cover - sky.cover) > 0.069
	if period > 0.0 and not changed and previous.distance_squared_to(player) < 36.0: return
	previous = player
	last_hour = sky.hour
	last_cover = sky.cover
	period = 0.262
	var loc: = atlas.near(player, true)
	var road: RoadAtlas.Road = atlas.drives[loc.x]
	var d: = road.distances[loc.y]
	if not Districts.in_street(loc.x, d) or road.points[loc.y].distance_squared_to(player) > 362.0:
		clear()
		return
	period = 0.059
	var span: = origin.distance_squared_to(player)
	if active >= 0 and not changed and span < 9.0 and timer < (0.223 if sky.quality > 1 else 0.371): return
	if span > 256.0: clear()

	var segment: = road.at(d)
	d += - segment.basis.z.dot(player - segment.origin)
	pose = road.at(d)
	origin = player
	timer = 0.0
	light.ambient_light_color = sky.env.ambient_light_color
	light.ambient_light_energy = sky.env.ambient_light_energy * 1.061
	next = 2 if active == 0 else 0
	var res: = Vector2i(1280, 360) if sky.quality > 1 else Vector2i(896, 252)
	if compatibility: res = Vector2i(896, 252) if sky.quality > 1 else Vector2i(640, 180)
	allocate(res)
	for i in 2:
		var sensor: = sensors[next + i]
		if compatibility and sensor.environment != sky.env: sensor.environment = sky.env
		var side: = 1.0 if i == 1 else -1.0
		sensor.global_transform = Transform3D(Basis(pose.basis.z * side, pose.basis.y, - pose.basis.x * side), pose.origin + pose.basis.y * LIFT)
		var strip: = strips[next + i]
		if strip.size != res: strip.size = res
		strip.render_target_update_mode = SubViewport.UPDATE_ONCE
