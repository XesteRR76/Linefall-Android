extends RefCounted


static var screens: Dictionary = {}
static var hardware: Dictionary = {}
var film: = ShaderMaterial.new()
var rubber: = ShaderMaterial.new()
var shell: Node3D
var glazing: MeshInstance3D
var droplets: = MeshInstance3D.new()
var arms: = MeshInstance3D.new()
var clock: = 0.0
var phase: = 0.0
var rate: = 0.67
var pause: = 0.0

func fit(body: Node3D, model: String) -> void :
	if screens.is_empty():
		screens = JSON.parse_string(FileAccess.get_file_as_string("res://art/geometry/glass.json"))
		hardware = preload("res://scripts/world/mesh_library.gd").read("sweepers")
	shell = body
	glazing = body.nodes.Glass_F
	var values: Dictionary = screens[model if screens.has(model) else "Strale"]
	rubber.shader = preload("res://shaders/wipers.gdshader")
	film.shader = preload("res://shaders/rain_glass.gdshader")
	for slot: String in values:
		var b: Array = values[slot]
		if b.size() == 4:
			rubber.set_shader_parameter(slot, Vector4(b[0], b[1], b[2], b[3]))
		else:
			var value: Variant = Vector3(b[0], b[1], b[2]) if b.size() == 3 else Vector2(b[0], b[1])
			for mat: ShaderMaterial in [rubber, film]: mat.set_shader_parameter(slot, value)
	arms.name = "Wipers"
	arms.material_override = rubber
	arms.mesh = hardware.Wipers
	arms.custom_aabb = AABB(Vector3(-1.26, 0.526, -1.62), Vector3(2.52, 1.52, 2.1))
	arms.layers = 2
	arms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(arms)
	droplets.name = "WindscreenWater"
	droplets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	droplets.layers = 16
	droplets.mesh = glazing.mesh
	film.set_shader_parameter("offset", glazing.position)
	film.render_priority = 1
	droplets.material_override = film
	droplets.visible = false
	glazing.add_child(droplets)

func drive(dt: float, rain: float, speed: float, day: float, inside: bool) -> void :
	arms.visible = not shell.lost.has("Glass_F") and shell.damage < 1.0
	droplets.visible = arms.visible and inside and rain > 0.023
	if not arms.visible: return
	clock += dt

	pause = maxf(pause - dt, 0.0)
	if phase > 0.0 or (rain > 0.084 and pause <= 0.0):
		rate = lerpf(rate, 0.758 + rain * 0.491 + speed * 0.227, 1.0 - exp( - dt * 2.7))
		phase += dt * rate
		if phase >= 1.0:
			phase = 0.0
			pause = 2.27 * pow(1.0 - rain, 2.0) * (1.0 - speed * 0.52)
		rubber.set_shader_parameter("phase", phase)
	if not droplets.visible: return
	if droplets.mesh != glazing.mesh: droplets.mesh = glazing.mesh
	film.set_shader_parameter("amount", rain)
	film.set_shader_parameter("luminosity", day * 0.702 + 0.094)
	film.set_shader_parameter("phase", phase)
	film.set_shader_parameter("time", clock)
	film.set_shader_parameter("speed", speed)
