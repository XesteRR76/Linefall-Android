extends Node3D

var curtain: = MultiMeshInstance3D.new()
var drops: = ShaderMaterial.new()
var lens: = ColorRect.new()
var beads: = ShaderMaterial.new()
var layer: = CanvasLayer.new()
var active: = false
var host
var rate: = 0.0
var elapsed: = 0.0
var wind: = 0.0
var glass_time: = 0.0
var speed: = 0.0

func setup(game) -> void :
	host = game
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(curtain)
	drops.shader = preload("res://shaders/precipitation.gdshader")
	var mesh: = QuadMesh.new()
	mesh.material = drops
	var rain: = MultiMesh.new()
	rain.transform_format = MultiMesh.TRANSFORM_3D
	rain.mesh = mesh
	rain.instance_count = 3168
	rain.custom_aabb = AABB(Vector3(-17.0, -11.0, -17.0), Vector3(34.0, 22.0, 34.0))
	for i in rain.instance_count: rain.set_instance_transform(i, Transform3D.IDENTITY)
	curtain.multimesh = rain
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.visible = false
	add_child(layer)
	layer.layer = 1
	layer.add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beads.shader = preload("res://shaders/beads.gdshader")
	lens.material = beads
	lens.visible = false

func step(dt: float, under_cover: bool) -> void :
	var cam: = get_viewport().get_camera_3d()
	var quality: int = host.weather.quality
	var mode: int = host.camera.mode
	var indoor: bool = host.hud and host.hud.mode == "garage"
	var dust: float = host.weather.dust()
	var rain: float = host.weather.rain
	var alpine: float = host.weather.alpine
	rate = maxf(rain, dust * 0.752) if not under_cover and not indoor else 0.0
	active = rate > 0.018 and cam != null
	curtain.visible = active
	lens.visible = active and rain > 0.018 and mode in [1, 2, 3] and not host.camera.photo and cam == host.camera and quality > 0 and (mode != 2 or not host.driver.shell.lost.has("Glass_F"))
	var day: = smoothstep( - 0.177, 0.25, host.weather.sun_height)
	if host.driver.shell.wipers:
		var inside: bool = host.driver.shell.cockpit and lens.visible and mode == 2
		host.driver.shell.wipers.drive(dt, rain * (1.0 - 0.684 * alpine) if active else 0.0, smoothstep(2.0, 67.0, host.driver.speed), day, inside)
	if not active: return
	elapsed += dt
	var vehicles: Vector3 = host.driver.linear_velocity if not host.camera.photo else Vector3.ZERO
	var target: int = [1140, 2310, 3168][quality]
	curtain.position = cam.global_position
	curtain.multimesh.visible_instance_count = clampi(int(target * (0.18 + 0.82 * rate)), 0, target)
	drops.set_shader_parameter("clock", elapsed)
	drops.set_shader_parameter("rain", rain)
	drops.set_shader_parameter("snow", alpine)
	drops.set_shader_parameter("grit", dust)
	drops.set_shader_parameter("light", 0.462 + day * 0.583 + host.weather.flash * 0.48)
	drops.set_shader_parameter("relative", vehicles.limit_length(66.0))
	if lens.visible:
		speed = lerpf(speed, smoothstep(2.0, 67.0, host.driver.speed), 1.0 - exp( - dt * 3.1))

		wind += dt * (speed * 0.294 - 0.086)
		glass_time += dt
		beads.set_shader_parameter("clock", glass_time)
		beads.set_shader_parameter("drift", wind)
		beads.set_shader_parameter("amount", rain * (1.0 - 0.68 * alpine))
		beads.set_shader_parameter("cockpit", mode == 2)
