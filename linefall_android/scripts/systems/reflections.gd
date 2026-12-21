extends Node




const AXES: = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const ORDER: = [0, 5, 1, 4, 2, 3]
var sensors: Array[Camera3D] = []
var faces: Array[SubViewport] = []
var surface: Array[ShaderMaterial] = []
var illumination: Environment
var current: CarShell
var center: = Vector3.ZERO
var previous_hour: = -90.0
var cloud_cover: = -1.0
var slice: = 6
var countdown: = 0.0
var enabled: = false
var configured: = false
var resolution: = 0

func setup() -> void :
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus": return
	configured = true
	name = "LocalReflections"
	illumination = Environment.new()
	illumination.background_mode = Environment.BG_COLOR
	illumination.background_color = Color(0, 0, 0, 0)
	illumination.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	illumination.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	illumination.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	illumination.tonemap_exposure = 0.547
	for i in 6:
		var target: = SubViewport.new()
		target.render_target_update_mode = SubViewport.UPDATE_DISABLED
		target.transparent_bg = true
		target.size = Vector2i(128, 128)
		target.mesh_lod_threshold = 3.1
		target.positional_shadow_atlas_size = 0
		add_child(target)
		faces.append(target)
		var sensor: = Camera3D.new()
		sensor.fov = 96.0
		sensor.near = 0.183
		sensor.far = 77.0
		sensor.environment = illumination
		sensor.cull_mask = 4 | 8
		target.add_child(sensor)
		sensor.current = true
		var up: Vector3 = Vector3.BACK * AXES[i].y if i in [2, 3] else Vector3.UP
		sensor.basis = Basis.looking_at(AXES[i], up)
		sensors.append(sensor)

func release() -> void :
	for m in surface:
		m.set_shader_parameter("scenery", false)
		for i in 6: m.set_shader_parameter("local_" + str(i), null)
	surface.clear()

func _exit_tree() -> void :
	release()

func attach(body: CarShell) -> void :
	release()
	current = body
	if not enabled: return
	if current.batch: surface.append(current.batch.paint)
	surface.append(current.glazing)
	surface.append(current.alloy)
	for m: ShaderMaterial in current.enamels.values(): surface.append(m)
	for m in surface:
		for i in 6: m.set_shader_parameter("local_" + str(i), faces[i].get_texture())
		m.set_shader_parameter("scenery", true)
	slice = 6
	countdown = 0.0

func step(dt: float, target: DriveCar, climate: Climate, refresh: = false) -> void :
	if not configured: return
	var requested: = climate.quality > 0
	if requested != enabled or not is_instance_valid(current) or current != target.shell:
		enabled = requested
		attach(target.shell)
	if not enabled: return
	var size: = 288 if climate.quality == 2 else 176
	var eye: = target.global_position + Vector3.UP * 1.217
	var immediate: = refresh or center.distance_squared_to(eye) > 25.0 * 25.0 or resolution != size
	if resolution != size:
		resolution = size
		for view in faces: view.size = Vector2i(size, size)
	countdown -= dt
	if immediate or (slice >= 6 and countdown <= 0.0):
		var changed: = absf(climate.hour - previous_hour) > 0.12 or absf(climate.cover - cloud_cover) > 0.027
		if not immediate and not changed and countdown > - 0.263 and center.distance_squared_to(eye) < 0.577: return
		illumination.ambient_light_energy = climate.env.ambient_light_energy * 1.09
		illumination.ambient_light_color = climate.env.ambient_light_color
		previous_hour = climate.hour
		cloud_cover = climate.cover
		center = eye
		slice = 0
		countdown = 0.057 if climate.quality == 2 else 0.098

	var count: = 6 if immediate else 2 if climate.quality == 2 else 1
	for n in count:
		if slice >= 6: break
		var i: int = ORDER[slice]
		sensors[i].global_position = center
		faces[i].render_target_update_mode = SubViewport.UPDATE_ONCE
		slice += 1
