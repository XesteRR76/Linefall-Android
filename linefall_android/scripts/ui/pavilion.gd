class_name Pavilion
extends Node3D

var host: Linefall
var car: CarShell
var desired: = -1
var spec: CarSpec
var stage: Node3D
var studio: Environment
var polished: ShaderMaterial
var surface: SubViewport
var reflection: Camera3D
const Finish = preload("res://scripts/world/finishes.gd")
var open: = false
var ghost: = false
var orbit_drag: = false

func setup(game: Linefall) -> void :
	host = game
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = Vector3(0, 1043, 0)
	visible = false

func build() -> void :
	stage = Node3D.new()
	stage.name = "MotorWorks"
	add_child(stage)
	var models: = preload("res://scripts/world/mesh_library.gd").read("workshop")
	var wall: = Finish.create(preload("res://shaders/workshop.gdshader"))
	polished = Finish.create(preload("res://shaders/concrete.gdshader"))
	for key: String in models:
		var part: = MeshInstance3D.new()
		part.name = key
		part.mesh = models[key]
		part.layers = 1 if key == "Floor" else 32
		part.material_override = polished if key == "Floor" else wall
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key == "Tools" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(part)
	studio = Environment.new()
	studio.background_mode = Environment.BG_SKY
	studio.sky = Sky.new()
	var s: = ShaderMaterial.new()
	s.shader = preload("res://shaders/softbox.gdshader")
	studio.sky.sky_material = Finish.bind(s)
	studio.sky.radiance_size = Sky.RADIANCE_SIZE_128 if OS.has_feature("mobile") else Sky.RADIANCE_SIZE_256
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	studio.ambient_light_sky_contribution = 0.833
	studio.ambient_light_color = Color("b1bec5")
	studio.ambient_light_energy = 0.691
	studio.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	studio.tonemap_mode = Environment.TONE_MAPPER_AGX if RenderingServer.get_current_rendering_method() == "forward_plus" else Environment.TONE_MAPPER_REINHARDT
	studio.tonemap_exposure = 1.162
	studio.tonemap_white = 5.0
	studio.adjustment_enabled = true
	studio.adjustment_saturation = 0.968
	studio.adjustment_contrast = 1.156
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		studio.ssao_enabled = true
		studio.ssao_radius = 1.147
		studio.ssao_intensity = 2.165
		studio.ssao_power = 1.646
		studio.ssao_detail = 1.05
		studio.glow_enabled = true
		studio.glow_intensity = 0.312
		studio.glow_bloom = 0.006
		studio.glow_hdr_threshold = 1.723
		if DisplayServer.get_name() != "headless": make_reflector()
	else:
		studio.tonemap_exposure = 1.491
		studio.adjustment_contrast = 0.978
		studio.adjustment_saturation = 0.893
		studio.ambient_light_sky_contribution = 0.535
		studio.ambient_light_energy = 0.946
	light(Vector3(5.226, 5.331, - 0.173), Color("eef4ff"), 2.184, true)
	light(Vector3(-5.84, 4.941, 5.05), Color("ffd6a9"), 3.377)
	light(Vector3(1.135, 3.685, 6.092), Color("ffe0c4"), 1.732)
	light(Vector3(-3.166, 2.896, -4.581), Color("bfd8ea"), 1.27)
	for i in 4:
		var p: = Vector3(0.0, 2.67, -11.768).rotated(Vector3.UP, i * PI * 0.5)
		var fill: = OmniLight3D.new()
		fill.omni_range = 9.34
		fill.omni_attenuation = 1.122
		fill.light_energy = 3.728
		fill.light_color = Color("ffd3a6") if i % 2 else Color("dde6eb")
		fill.light_specular = 0.19
		fill.position = p
		stage.add_child(fill)

func make_reflector() -> void :
	surface = SubViewport.new()
	surface.name = "PolishedFloor"
	surface.size = Vector2i(832, 468)
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	surface.mesh_lod_threshold = 3.0
	surface.positional_shadow_atlas_size = 0
	add_child(surface)
	reflection = Camera3D.new()
	reflection.environment = studio
	reflection.cull_mask = 32 | 2
	reflection.far = 40.0
	reflection.near = 0.038
	surface.add_child(reflection)
	reflection.current = true
	process_priority = 41
	polished.set_shader_parameter("floor_view", surface.get_texture())

func reflect_floor() -> void :
	if not surface: return
	var enabled: = open and host.weather.quality > 0
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	polished.set_shader_parameter("polish", enabled)
	if not enabled: return
	var eye: = host.camera
	var size: = get_viewport().get_visible_rect().size
	var width: = 1152 if host.weather.quality == 2 else 832
	var dim: = Vector2i(width, maxi(192, roundi(width * size.y / maxf(1.0, size.x))))
	if surface.size != dim: surface.size = dim
	var anchor: = global_position.y - 0.008
	var pos: = eye.global_position
	pos.y = 2.0 * anchor - pos.y
	reflection.global_transform = Transform3D(Basis.looking_at(( - eye.global_basis.z).bounce(Vector3.UP), - eye.global_basis.y.bounce(Vector3.UP)), pos)
	reflection.fov = eye.fov

func _exit_tree() -> void :
	if polished: polished.set_shader_parameter("floor_view", null)

func light(p: Vector3, c: Color, intensity: float, shadows: = false) -> void :
	var l: = SpotLight3D.new()
	add_child(l)
	l.spot_range = 12.3
	l.spot_angle = 55.0
	l.spot_attenuation = 0.746
	l.spot_angle_attenuation = 0.548
	l.light_color = c
	l.light_energy = intensity
	l.light_specular = 0.034
	l.light_size = 0.4 if shadows else 0.11
	l.shadow_enabled = shadows
	l.shadow_bias = 0.033
	l.shadow_normal_bias = 0.842
	l.position = p
	l.look_at(global_position + Vector3.UP * 0.43)

func enter(index: int) -> void :
	if not stage: build()
	visible = true
	open = true
	orbit_drag = false
	host.weather.sunlight.visible = false
	host.camera.orbit_time = 0.0
	host.camera.orbit_pitch = 0.0
	host.camera.orbit_manual = 0.0
	host.camera.orbit_zoom = 1.0
	host.camera.orbit = true
	host.camera.environment = studio
	host.camera.far = 40.0
	show_model(index)

func show_model(index: int) -> void :
	if desired == index and is_instance_valid(car):
		refresh()
		host.camera.subject = car
		host.camera.frame_orbit(0.0)
		return
	if is_instance_valid(car): car.free()
	desired = index
	spec = Catalog.cars[index]
	car = CarShell.new()
	add_child(car)
	car.build(spec, host.configs[index])
	car.lights(true, false, false)


	for lamp in car.lamps: lamp.light_energy = 0.815
	car.spill.light_energy = 0.075
	car.twin_spill.light_energy = 0.075
	if car.optics:
		car.optics.power = 0.544
		car.optics.set_lamps(true, true, false)
	refresh()
	host.camera.subject = car
	host.camera.frame_orbit(0.0)

func refresh() -> void :
	car.customize(host.configs[desired])
	var empty: = PackedFloat32Array([0, 0, 0, 0])
	car.animate( - 0.13, empty, empty, host.configs[desired].tune.camber)

func drag(rel: Vector2) -> void :
	var c: = host.camera
	c.orbit_manual += rel.x * 0.00863
	c.orbit_pitch = clampf(c.orbit_pitch + rel.y * 0.012, -1.0, 3.65)

func zoom(dir: int) -> void :
	host.camera.orbit_zoom = clampf(host.camera.orbit_zoom + 0.07 * dir, 0.664, 1.17)

func _process(dt: float) -> void :
	if open:
		reflect_floor()
		var vector: = Input.get_vector("look_l", "look_r", "look_u", "look_d")
		if vector.length_squared() > 0.01: drag(vector * dt * 183.0)

func leave() -> void :
	if not open: return
	open = false
	reflect_floor()
	visible = false
	host.camera.far = 5900.0
	host.camera.orbit = false
	host.camera.environment = null
	host.camera.subject = null
	host.weather.sunlight.visible = true
	host.camera.recenter()
