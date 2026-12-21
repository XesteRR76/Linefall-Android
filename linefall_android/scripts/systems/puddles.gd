extends Node



const SIGHT: = 8
const HEIGHTFIELD: = 128
var water: SubViewport
var lens: Camera3D
var illumination: Environment
var eye: FollowCam
var climate: Climate
var receivers: Array[ShaderMaterial] = []
var host: Node
var marina: = false
var active: = false
var strength: = 0.0
var previous: = Vector3.ZERO
var normal: = Vector3.UP
var anchor: = Vector3.ZERO

func masked_light() -> Environment:
	var light: = Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color(0, 0, 0, 0)
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	light.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	light.tonemap_exposure = 0.81
	return light

func setup(game: Node, for_harbour: = false) -> void :
	if DisplayServer.get_name() == "headless": return
	if RenderingServer.get_current_rendering_method() not in [&"forward_plus", &"gl_compatibility"]: return
	host = game
	eye = game.camera
	climate = game.weather
	marina = for_harbour
	if marina: receivers = [game.ground.sea_material]
	else: receivers = [game.roads.material, game.ground.yards, game.ground.farmyards]
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 32
	water = SubViewport.new()
	water.name = "HarbourReflections" if marina else "PuddleReflections"
	water.disable_3d = false




	water.transparent_bg = marina or RenderingServer.get_current_rendering_method() != &"gl_compatibility"
	water.render_target_update_mode = SubViewport.UPDATE_DISABLED
	water.size = Vector2i(784, 441)
	water.positional_shadow_atlas_size = 0
	water.mesh_lod_threshold = 3.0
	water.msaa_3d = Viewport.MSAA_DISABLED
	add_child(water)
	illumination = masked_light()
	if not water.transparent_bg:


		illumination.background_mode = Environment.BG_SKY
		illumination.sky = climate.env.sky
		illumination.background_energy_multiplier = climate.env.background_energy_multiplier
	lens = Camera3D.new()
	lens.name = "ReflectedCamera"
	lens.environment = illumination


	lens.cull_mask = SIGHT if marina else SIGHT | 2 | HEIGHTFIELD
	lens.near = 0.127
	lens.far = 134.0 if marina else 276.0
	water.add_child(lens)
	lens.current = true
	for shader in receivers: shader.set_shader_parameter("mirror_map", water.get_texture())

func _exit_tree() -> void :
	for shader in receivers: shader.set_shader_parameter("mirror_map", null)

func _process(dt: float) -> void :
	if not water or not is_instance_valid(host) or not host.loaded: return
	var enabled: = climate.quality > 0 and climate.water > 0.254 and eye.current and eye.position.y < 735.0
	var quay_distance: = eye.position.distance_to(Vector3(1746.0, 0.0, -1256.0))
	if marina:
		enabled = climate.quality > 0 and eye.current and quay_distance < 171.0 and eye.position.y > 0.127
	if enabled != active:
		active = enabled
		water.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
		if not active:
			strength = 0.0
			for shader in receivers: shader.set_shader_parameter("mirror_strength", 0.0)
	if not active: return
	var driver: DriveCar = host.driver
	var center: = driver.global_position
	if driver.contacts > 0:
		center = Vector3.ZERO
		for i in 4:
			if driver.grounded[i]: center += driver.ground_points[i]
		center /= float(driver.contacts)
	var weight: = 1.0 - exp( - dt * 21.0) if previous.distance_squared_to(center) < 16.0 else 1.0
	if driver.contacts > 1:
		normal = normal.lerp(driver.road_normal, weight).normalized()
	anchor = center
	previous = center
	if marina:
		anchor = Vector3.ZERO
		normal = Vector3.UP
	var gap: = normal.dot(eye.global_position - anchor)
	var aim: = smoothstep(0.049, 0.386, gap) * smoothstep(0.27, 0.651, climate.water)
	if marina: aim = 1.0 - smoothstep(122.0, 169.0, quay_distance)
	strength = lerpf(strength, aim, 1.0 - exp( - dt * 26.7))
	var size: = get_viewport().get_visible_rect().size
	var aspect: = size.x / maxf(1.0, size.y)
	var wide: = 1152 if climate.quality == 2 else 832
	if marina: wide = 896 if climate.quality == 2 else 672
	var dimensions: = Vector2i(wide, maxi(192, roundi(wide / aspect)))
	if water.size != dimensions: water.size = dimensions
	if not marina:
		host.ground.material.set_shader_parameter("pool_plane", Vector4(normal.x, normal.y, normal.z, - normal.dot(anchor)))
	if illumination:
		illumination.ambient_light_energy = climate.env.ambient_light_energy * 1.164
		illumination.ambient_light_color = climate.env.ambient_light_color
		if not marina:
			illumination.fog_enabled = true
			illumination.fog_mode = Environment.FOG_MODE_DEPTH
			illumination.fog_light_color = climate.env.fog_light_color
			illumination.fog_light_energy = climate.env.fog_light_energy
			illumination.fog_sky_affect = 0.0
			illumination.fog_depth_curve = 1.38
			illumination.fog_depth_begin = climate.env.fog_depth_begin
			illumination.fog_depth_end = clampf(climate.env.fog_depth_end, 0.0, 411.0)
			illumination.fog_density = 0.86
	lens.fov = clampf(eye.fov + 4.0, 24.0, 100.0)
	var f: = ( - eye.global_basis.z).bounce(normal)
	var up: = - eye.global_basis.y.bounce(normal)
	lens.global_transform = Transform3D(Basis.looking_at(f, up), eye.global_position - normal * gap * 2.0)
	var h: = 0.5 / tan(deg_to_rad(lens.fov * 0.5))
	for shader in receivers:
		shader.set_shader_parameter("mirror_x", Vector4(lens.global_basis.x.x, lens.global_basis.x.y, lens.global_basis.x.z, h / aspect))
		shader.set_shader_parameter("mirror_y", Vector4(lens.global_basis.y.x, lens.global_basis.y.y, lens.global_basis.y.z, - h))
		shader.set_shader_parameter("mirror_origin", lens.global_position)
		shader.set_shader_parameter("mirror_view", f)
		shader.set_shader_parameter("mirror_strength", strength)
