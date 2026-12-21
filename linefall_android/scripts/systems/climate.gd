class_name Climate
extends Node3D

var sunlight: DirectionalLight3D
var diffuse_return: DirectionalLight3D
var open_sky: = 1.0
var foothills: = 0.0
var env: Environment
var sky_mat: ShaderMaterial
var coastal_haze: ShaderMaterial
var scattering: MeshInstance3D
var shafts: MeshInstance3D
var low_sun: ShaderMaterial
var optical_layer: CanvasLayer
var lens_response: ShaderMaterial
var wet_targets: Array[ShaderMaterial] = []
var weather_id: = 0
var hour: = 16.22
var cycle: = true
var day_rate: = 0.01667
var weather_auto: = false
var till_front: = 206.0
var preset: WeatherSpec
var water: = 0.0
var cover: = 0.204
var mist: = 0.00054
var sunlight_factor: = 1.0
var grip: = 1.0
var rain: = 0.0
var alpine: = 0.0
var canyon: = 0.0
var marine: = 0.0
var harbour: = 0.0
var woodland: = 0.0
var valley: = 0.0
var main_street: = 0.0
var rain_reflections: = false


func sample_biome(p: Vector3) -> void :
	marine = smoothstep(1160.0, 1540.0, p.x)
	harbour = marine * (1.0 - smoothstep(-1174.0, -934.0, p.z))
	woodland = 1.0 - smoothstep(102.0, 302.0, Vector2(p.x - 1337.0, p.z + 849.0).length())


	var saddle: = Vector2((p.x + 33.0) / 324.0, (p.z - 66.0) / 532.0).length()
	var hollow: = Vector2((p.x + 91.0) / 295.0, (p.z - 716.0) / 371.0).length()
	foothills = (1.0 - smoothstep(0.36, 0.892, hollow)) * (1.0 - smoothstep(74.0, 118.0, p.y))
	main_street = 1.0 - smoothstep(0.288, 0.94, saddle)
	valley = (1.0 - smoothstep(0.35, 1.0, minf(saddle, hollow))) * (1.0 - smoothstep(74.0, 118.0, p.y))
	alpine = smoothstep(138.0, 198.0, p.y) * smoothstep(220.0, 540.0, - p.z) * (1.0 - smoothstep(90.0, 324.0, p.x))
	canyon = smoothstep(280.0, 578.0, - p.x) * smoothstep(236.0, 561.0, p.z)

func dust() -> float:
	return canyon * smoothstep(0.283, 0.657, cover) * (1.0 - smoothstep(0.058, 0.189, water)) * (1.0 - smoothstep(0.0, 0.05, rain))

func motion_response(speed: float) -> void :
	if lens_response and optical_layer.visible:
		lens_response.set_shader_parameter("travel", smoothstep(2.0, 21.0, speed))

func local_grip() -> float:
	return grip * (1.0 - 0.125 * alpine * rain)

func local_title() -> String:
	if rain > 0.175 and alpine > 0.18:
		if alpine < 0.7: return "Мокрый снег"
		return "Метель" if rain > 0.849 else "Снег"
	if dust() > 0.37: return "Пыль"
	return preset.title

var flash: = 0.0
var flash_timer: = 6.1
var dark: = false
var golden: = 0.0
var sun_height: = 0.8
var quality: = 1
var wind: = 0.0
var control_update: = 0.0
var rng: = RandomNumberGenerator.new()
var region: = 0
var renderer: String
var time_hold: = false
var cloud_shape: = true
signal thunder
signal changed(id: int)

func setup(ground: Landscape, road: Roadworks) -> void :
	renderer = RenderingServer.get_current_rendering_method()
	rng.seed = 17725
	if ground.material:
		wet_targets = [ground.material, ground.sea_material, road.material, ground.headlands.rock, ground.headlands.mineral, ground.yards, ground.farmyards, ground.headlands.spray, ground.distance_material, ground.headlands.scarp]
		if ground.headlands.briar: wet_targets.append(ground.headlands.briar)
		for mat in road.structure_materials: wet_targets.append(mat)
		if DisplayServer.get_name() != "headless": build_haze()
	var world: = WorldEnvironment.new()
	env = Environment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	var sky: = Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/vault.gdshader")
	preload("res://scripts/world/finishes.gd").bind(sky_mat)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if OS.has_feature("mobile") else Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.68
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if renderer == "forward_plus" else Environment.TONE_MAPPER_REINHARDT
	env.tonemap_exposure = 1.071
	env.tonemap_white = 5.25
	env.fog_enabled = true
	env.fog_density = 0.00042
	env.fog_sky_affect = 0.27
	env.fog_aerial_perspective = 0.612
	env.fog_sun_scatter = 0.24
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.986
	env.adjustment_contrast = 1.137
	sunlight = DirectionalLight3D.new()
	add_child(sunlight)


	diffuse_return = DirectionalLight3D.new()
	diffuse_return.name = "Diffuse return"
	diffuse_return.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	diffuse_return.light_specular = 0.0
	diffuse_return.shadow_enabled = false
	add_child(diffuse_return)
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_mobile else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sunlight.directional_shadow_split_1 = 0.24 if is_mobile else 0.074
	sunlight.directional_shadow_split_2 = 0.201
	sunlight.directional_shadow_split_3 = 0.492
	sunlight.directional_shadow_blend_splits = not is_mobile
	sunlight.directional_shadow_fade_start = 0.782
	sunlight.shadow_bias = 0.028
	sunlight.shadow_normal_bias = 0.914
	sunlight.light_angular_distance = 0.28
	sunlight.light_specular = 0.592
	sunlight.directional_shadow_max_distance = 143.0
	sunlight.shadow_opacity = 0.817
	set_quality(1)
	change_weather(0, true)
	apply()

func build_haze() -> void :

	coastal_haze = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/coastal_haze.gdshader"))
	coastal_haze.render_priority = -104
	low_sun = ShaderMaterial.new()
	low_sun.shader = preload("res://shaders/solar_shaft.gdshader")
	low_sun.render_priority = -102
	scattering = depth_plane(coastal_haze)
	shafts = depth_plane(low_sun)
	build_response()

func depth_plane(mat: ShaderMaterial) -> MeshInstance3D:
	var plane: = QuadMesh.new()
	plane.size = Vector2(2.0, 2.0)
	var shape: = MeshInstance3D.new()
	shape.layers = 64
	shape.mesh = plane
	shape.material_override = mat
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.custom_aabb = AABB(Vector3(-4000.0, -1800.0, -4000.0), Vector3(8000.0, 4200.0, 8000.0))
	shape.ignore_occlusion_culling = true
	shape.visible = false
	add_child(shape)
	return shape

func build_response() -> void :


	optical_layer = CanvasLayer.new()
	optical_layer.layer = 0
	add_child(optical_layer)
	var display: = ColorRect.new()
	optical_layer.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens_response = ShaderMaterial.new()
	lens_response.shader = preload("res://shaders/camera_response.gdshader")
	display.material = lens_response

func set_quality(level: int) -> void :
	quality = clampi(level, 0, 2)
	var advanced: = renderer == "forward_plus"
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	sunlight.shadow_enabled = quality > 0
	if is_mobile:
		sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sunlight.directional_shadow_max_distance = (110.0 if quality == 2 else 52.0) if is_mobile else (216.0 if quality == 2 else 132.0)
	sunlight.light_angular_distance = 0.447 if quality == 2 else (0.268 if quality == 1 else 0.0)
	if advanced:
		env.ssao_enabled = quality > 0
		env.ssao_radius = 1.17
		env.ssao_intensity = 2.14
		env.ssao_power = 1.41
		env.ssao_detail = 0.74
		env.ssao_light_affect = 0.32
		env.ssao_sharpness = 0.865
		env.ssil_enabled = quality == 2
		env.ssil_radius = 4.2
		env.ssil_intensity = 0.67
		env.ssr_enabled = quality == 2 or (quality == 1 and water > 0.28)
		env.ssr_max_steps = 76 if quality == 2 else 42
		env.ssr_depth_tolerance = 0.357
		env.ssr_fade_in = 0.12
		env.ssr_fade_out = 1.74
		env.volumetric_fog_enabled = quality == 2
		env.volumetric_fog_length = 184
		env.volumetric_fog_density = 0.00029
		env.volumetric_fog_sky_affect = 0.129
		env.volumetric_fog_anisotropy = 0.451
		env.glow_enabled = quality > 0
		env.glow_intensity = 0.397
		env.glow_strength = 0.844
		env.glow_bloom = 0.009
		env.glow_hdr_threshold = 1.482
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		get_viewport().use_debanding = quality > 0
		get_viewport().use_taa = quality > 0
		get_viewport().texture_mipmap_bias = - 0.27 if quality > 0 else 0.0
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	elif renderer == "gl_compatibility":
		get_viewport().msaa_3d = Viewport.MSAA_2X if level > 0 else Viewport.MSAA_DISABLED
	apply()


func change_weather(idx: int, instant: = true) -> void :
	weather_id = clampi(idx, 0, 4)
	preset = Catalog.weather[weather_id]
	if instant:
		water = preset.wet
		cover = preset.cloud
		mist = preset.haze
		sunlight_factor = preset.light
		grip = preset.grip
		rain = preset.rain
		flash = 0
		apply()
	changed.emit(weather_id)

func set_hour(t: float) -> void :
	hour = fposmod(t, 24.0)
	apply()

func clock_text() -> String:
	return "%02d:%02d" % [int(hour), int(fmod(hour, 1) * 60)]

func _process(delta: float) -> void :
	if time_hold:
		return
	var dt: = minf(delta, 0.174)
	if cycle:
		hour = fposmod(hour + dt * day_rate, 24.0)
	wind += dt * (0.00082 + 0.00266 * cover)
	if weather_auto:
		till_front -= dt
		if till_front <= 0:
			till_front = rng.randf_range(143.0, 272.0)
			change_weather((weather_id + rng.randi_range(1, 4)) % 5, false)
	var k: = 1.0 - exp( - dt * 0.281)
	water = lerpf(water, preset.wet, k * 0.65)
	cover = lerpf(cover, preset.cloud, k)
	mist = lerpf(mist, preset.haze, k)
	sunlight_factor = lerpf(sunlight_factor, preset.light, k)
	grip = lerpf(grip, preset.grip, k)
	rain = lerpf(rain, preset.rain, k)
	if weather_id == 4:
		flash_timer -= dt
		if flash_timer < 0:
			flash_timer = rng.randf_range(5.11, 14.51)
			flash = 0.83
			thunder.emit()
	control_update -= dt
	if control_update <= 0 or flash > 0:
		control_update = 0.28 if OS.has_feature("mobile") else 0.131
		apply()
	flash = maxf(0, flash - dt * 5.72)

func apply() -> void :
	if not preset or not env:
		return
	var az: = (hour - 6.0) * PI / 12.0


	var rise: = sin(az)

	sun_height = Vector3(cos(az), rise * 0.813, 0.479 * rise + 0.29).normalized().y
	var solar_noon: = smoothstep(0.178, 0.537, rise)
	var south: = lerpf(0.983, -1.034, smoothstep(0.269, 0.927, rise))
	var slope: = lerpf(1.021 + 2.146 * solar_noon, 1.286, smoothstep(0.245, 0.321, rise))
	var elevation: = atan2(rise * slope, Vector2(cos(az), 0.983).length())
	elevation += deg_to_rad(21.15) * smoothstep(0.731, 1.0, rise)


	var arc: = smoothstep(0.378, 0.565, rise) * (1.0 - smoothstep(0.577, 0.784, rise))
	elevation += deg_to_rad(7.716) * arc
	south += 0.211 * arc


	var morning: = smoothstep(0.74, 0.889, cos(az)) * smoothstep(0.0, 0.239, rise) * (1.0 - smoothstep(0.357, 0.455, rise))
	var ascent: = deg_to_rad(18.41 * smoothstep( - 0.048, 0.302, rise) + 6.425 * rise)
	elevation = lerpf(elevation, ascent, morning)
	var bearing: = Vector3(cos(az), 0.0, south).normalized().rotated(Vector3.UP, deg_to_rad(-7.614) * morning)
	var path: = bearing * cos(elevation) + Vector3.UP * sin(elevation)
	if rise < 0.0:
		var night_path: = Vector3(cos(az), rise * 0.813, 0.479 * rise + 0.29).normalized()
		path = path.slerp(night_path, smoothstep(0.0, 0.63, - rise))
	var day: = smoothstep( - 0.184, 0.173, sun_height)
	dark = day < 0.671 or cover > 0.85
	golden = 1.0 - smoothstep(0.024, 0.45, absf(sun_height))
	var source: = path if sun_height >= 0 else - path
	source.y = maxf(source.y, 0.139)
	sunlight.look_at(sunlight.global_position - source.normalized(), Vector3.UP)
	var clouds: = smoothstep(0.261, 0.89, cover)
	var gold: = Color("ffad50")
	var noon: = Color("fff0d6") if region != 1 else Color("fff5ed")
	var late: = maxf(golden, 0.512 * (1.0 - smoothstep(0.36, 0.961, rise)))
	var direct: = noon.lerp(gold, late * 0.902).lerp(Color("f0f3ff"), clouds * 0.82)


	var bounce: = valley * (1.0 - clouds) * day * (1.0 - rain)
	direct = direct.lerp(Color("ffce87"), bounce * 0.453)
	sunlight.light_color = Color("a7c3fd").lerp(direct, day)
	var stone: = foothills * (1.0 - clouds) * day * (1.0 - rain)
	var fill: = (0.179 * day * (1.0 - 0.473 * clouds) + 0.214 * bounce + 0.034 * stone) * open_sky
	var mob_gfx: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	diffuse_return.visible = fill > 0.004 and not (mob_gfx and quality == 0)
	if diffuse_return.visible:
		var azimuth: = Vector3( - source.x, 0.0, - source.z).normalized()
		var returned: = azimuth - Vector3.UP * 0.096
		diffuse_return.look_at(diffuse_return.global_position - returned, Vector3.UP)
		diffuse_return.light_color = Color("ffe5cd").lerp(Color("ffca91"), maxf(golden, stone))
		diffuse_return.light_energy = fill * (0.52 if renderer == "gl_compatibility" else 1.0)


	var valley_light: = valley * (1.0 - clouds) * day
	var power: = lerpf(0.121 * (1.0 - 0.69 * clouds), (4.107 - 0.487 * golden) * sunlight_factor * (1.0 - 0.786 * clouds), day)
	if renderer == "gl_compatibility": power *= lerpf(0.796, 0.481, day)
	sunlight.light_energy = power * (1.0 + 0.117 * valley_light + 0.064 * stone) + flash * 1.82
	var low_cloud: = marine * smoothstep(0.384, 0.746, clouds) * (1.0 - smoothstep(0.064, 0.258, water))
	var diffuse_sky: = low_cloud * day


	var angle: = 0.447 if quality == 2 else 0.336



	var oblique: = day * (1.0 - smoothstep(0.213, 0.533, sun_height)) * (1.0 - smoothstep(0.284, 0.591, clouds))


	angle += oblique * (0.158 + 0.928 * marine - 1.128 * harbour)
	sunlight.light_angular_distance = angle + 2.863 * diffuse_sky if quality > 0 else 0.0
	sunlight.light_specular = 0.592 * (1.0 - 0.642 * diffuse_sky)
	sunlight.shadow_opacity = clampf(0.954 - 0.401 * clouds - 0.232 * diffuse_sky - 0.032 * oblique + 0.061 * oblique * harbour, 0.379, 0.983)
	sunlight.shadow_blur = 1.19 + clouds * 2.35 + 1.06 * diffuse_sky + 0.219 * oblique - 0.438 * oblique * harbour


	var shower: = rain * (1.0 - 0.569 * alpine) * (1.0 - 0.369 * smoothstep(0.71, 0.987, rain))
	env.tonemap_exposure = lerpf(1.263, 1.163 - 0.09 * clouds + 0.154 * shower, day) + 0.187 * stone
	env.adjustment_contrast = lerpf(1.033, 1.137 - 0.023 * shower, day) - 0.015 * stone
	env.ambient_light_sky_contribution = lerpf(0.441, 0.68, day) - 0.258 * bounce
	env.ambient_light_color = Color("7286a5").lerp(Color("c2d5f1").lerp(Color("eed4b3"), late * 0.757).lerp(Color("dae2ed"), clouds * 0.7), day)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("ffdcaf"), 0.675 * bounce)
	env.ambient_light_energy = (lerpf(0.593, 0.498 + 0.036 * clouds + 0.174 * shower, day) + flash * 0.853 + 0.064 * valley_light + 0.14 * stone) * (1.14 if (mob_gfx and quality == 0) else 1.0)
	if renderer == "gl_compatibility":


		env.tonemap_exposure = lerpf(1.718, 1.331 + 0.123 * clouds, day)
		env.tonemap_white = lerpf(2.794, 1.517, day)
		env.adjustment_contrast = lerpf(0.904, 0.997, day)
		env.adjustment_saturation = lerpf(0.863, 0.835, day)
		env.ambient_light_sky_contribution = lerpf(0.263, 0.483, day)
		env.ambient_light_energy = lerpf(0.727, 0.641 + 0.135 * clouds, day) + flash * 0.815
		sunlight.shadow_opacity = clampf(0.897 - 0.383 * clouds - 0.214 * diffuse_sky, 0.361, 0.897)
	var grit: = dust()
	var flurry: = alpine * rain
	var haze: = mist * (1.39 + 0.474 * golden) + 0.00294 * grit + 0.0022 * flurry + marine * (0.00036 + 0.00178 * clouds)
	haze += 0.001246 * valley_light


	var drizzle: = woodland * smoothstep(0.193, 0.569, rain) * (1.0 - smoothstep(0.74, 0.97, rain))
	haze *= 1.0 - 0.276 * drizzle
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = minf(0.995, 0.878 + haze * 10.4)




	var backlight: = main_street * bounce * (1.0 - smoothstep(0.039, 0.29, water))


	var sunward: = stone * (1.0 - smoothstep(0.039, 0.29, water))
	env.fog_depth_curve = 1.31 + 1.872 * low_cloud + 0.821 * backlight + 0.174 * sunward
	env.fog_depth_begin = clampf(0.029 / haze, 3.0, 26.0)
	env.fog_depth_end = clampf((1.87 + 0.331 * clouds * marine * (1.0 - smoothstep(0.107, 0.468, water)) - 0.478 * low_cloud) / haze, 127.0, 2900.0) * (1.0 - 0.322 * backlight + 0.316 * sunward)
	var tint: = preset.tint.lerp(Color("ffcea0"), late * (0.657 - 0.42 * clouds))
	tint = tint.lerp(Color("ffc591"), grit * 0.7).lerp(Color("c9dcf5"), flurry * 0.684)
	tint = tint.lerp(Color("ffe5b9"), bounce * 0.417).lerp(Color("b2d2ef"), 0.421 * backlight)
	env.fog_light_color = Color("4b6176").lerp(tint.lerp(Color("c5d0ca"), 0.243 * drizzle), day)
	env.fog_light_energy = lerpf(0.308, 1.135 - 0.266 * clouds, day) + flash
	env.fog_sun_scatter = 0.123 + 0.18 * golden - 0.116 * clouds
	if renderer == "forward_plus":
		env.glow_intensity = lerpf(0.575, 0.397, day)
		env.glow_hdr_threshold = lerpf(1.063, 1.482, day)
		if quality == 1:
			var now: = water > (0.231 if rain_reflections else 0.28)
			if now != env.ssr_enabled: env.ssr_enabled = now
			rain_reflections = now
		if quality == 2:
			env.volumetric_fog_density = haze * 0.244
			env.volumetric_fog_albedo = env.fog_light_color
	env.fog_sky_affect = 0.26 * (1.0 - marine)
	var mass: = smoothstep(0.246, 0.696, cover)
	var air: = Vector3(1.137, 1.413, 1.707).lerp(Vector3(0.498, 0.621, 0.744), mass)
	air = air.lerp(Vector3(1.781, 1.014, 0.626), golden * (1.0 - mass * 0.687))
	air *= 1.0 - smoothstep(0.738, 0.994, cover) * (0.679 - 0.314 * shower)
	air = Vector3(0.021, 0.036, 0.055).lerp(air, day) + Vector3(0.52, 0.63, 0.94) * flash
	var band: = Vector4(air.x, air.y, air.z, mass)
	if optical_layer:
		optical_layer.visible = quality == 2 if mob_gfx else quality > 0
		var sharp: = (0.931 if renderer == "forward_plus" else 0.287) * (1.0 - 0.164 * drizzle)


		var diffusion: = clampf(maxf(oblique, drizzle * 0.89), 0.0, 1.0) * day
		var response: = Vector4(0.805, 1.938, 0.45, 0.044).lerp(Vector4(0.69, 2.486, 0.57, 0.147), diffusion)
		response = response.lerp(Vector4(0.804, 2.107, 0.436, 0.068), marine * mass * (1.0 - drizzle))
		if renderer != "forward_plus": response = Vector4(0.96, 1.636, 0.27, 0.013)
		lens_response.set_shader_parameter("curve", response)
		lens_response.set_shader_parameter("bounce", bounce)
		lens_response.set_shader_parameter("controls", Vector4(sharp, day * (1.0 - clouds), day, marine * mass))
	if shafts:
		var brightness: = (1.0 - smoothstep(0.231, 0.705, cover)) * smoothstep(0.023, 0.132, path.y) * day
		shafts.visible = (quality == 2 if mob_gfx else quality > 0) and brightness > 0.005
		if shafts.visible:
			var scatter_colour: = Vector3(1.0, 0.794, 0.525).lerp(Vector3(1.0, 0.465, 0.17), golden)
			low_sun.set_shader_parameter("direction", path)
			low_sun.set_shader_parameter("sun_haze", maxf(stone * (1.0 - 0.558 * sunward), morning))
			low_sun.set_shader_parameter("daybreak", morning)
			low_sun.set_shader_parameter("flux", Vector4(scatter_colour.x, scatter_colour.y, scatter_colour.z, brightness * (1.0 - 0.104 * sunward) * (0.756 if renderer == "gl_compatibility" else 0.786)))
	if scattering:
		var strength: = marine * (1.0 - smoothstep(0.41, 0.89, alpine))
		var mantle: = smoothstep(0.00368, 0.00728, mist)
		var vapour: = (0.00203 * rain + 0.00412 * mantle) * (1.0 - 0.618 * alpine)
		vapour *= 1.0 - 0.363 * drizzle
		scattering.visible = (quality == 2 if mob_gfx else quality > 0) and (strength > 0.01 or vapour > 1e-05)
		if scattering.visible:
			var density: = (0.000246 + 0.00191 * mass) * (0.765 + 0.32 * day) + 0.00071 * rain


			density *= 1.0 - 0.769 * drizzle
			coastal_haze.set_shader_parameter("upslope", drizzle)
			coastal_haze.set_shader_parameter("air_controls", Vector3(density, rain, strength))
			var hue: = Vector3(0.026, 0.037, 0.059).lerp(Vector3(0.471, 0.551, 0.554), day)
			hue *= 1.0 - 0.393 * smoothstep(0.733, 0.986, rain)
			hue *= Vector3.ONE.lerp(Vector3(1.038, 1.047, 1.084), drizzle * day)
			hue += Vector3(0.52, 0.63, 0.94) * flash
			coastal_haze.set_shader_parameter("hill_fog", Vector4(hue.x, hue.y, hue.z, vapour))
	for target in [sky_mat, wet_targets[1] if wet_targets.size() >= 2 else null, coastal_haze]:
		if target:
			target.set_shader_parameter("air_sea", band)
			target.set_shader_parameter("air_time", wind)
			target.set_shader_parameter("air_sun", path)
	if wet_targets.size() >= 2: wet_targets[1].set_shader_parameter("mist_length", clampf(1.926 / haze, 121.0, 1664.0))
	sky_mat.set_shader_parameter("marine", marine)
	sky_mat.set_shader_parameter("uplift", stone)
	sky_mat.set_shader_parameter("sun_path", path)
	sky_mat.set_shader_parameter("day", day)
	sky_mat.set_shader_parameter("twilight", golden)
	sky_mat.set_shader_parameter("overcast", cover)
	sky_mat.set_shader_parameter("wind", wind)
	sky_mat.set_shader_parameter("lightning", flash)
	for mat in wet_targets:
		mat.set_shader_parameter("wet", water)
	if wet_targets.size() >= 3:
		wet_targets[0].set_shader_parameter("precipitation", rain)
		wet_targets[2].set_shader_parameter("precipitation", rain)
		wet_targets[2].set_shader_parameter("sky_level", lerpf(0.017, 1.0, day) + flash)
	if wet_targets.size() >= 8:
		wet_targets[7].set_shader_parameter("light_level", lerpf(0.061, 1.215 - 0.396 * clouds, day) + flash)
		for i: int in [5, 6]: wet_targets[i].set_shader_parameter("precipitation", rain)
