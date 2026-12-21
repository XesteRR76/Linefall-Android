extends MultiMeshInstance3D


const LIMIT: = 768
var writer: = 0
var count: = 0
var previous: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var travel: = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var contact: Array[bool] = [false, false, false, false]
var mark: = ShaderMaterial.new()
var last: = 0.0

func setup() -> void :
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mark.shader = preload("res://shaders/skid.gdshader")
	mark.render_priority = -6
	preload("res://scripts/world/finishes.gd").bind(mark)
	var strip: = PlaneMesh.new()
	strip.size = Vector2.ONE
	strip.material = mark
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = strip
	multimesh.instance_count = LIMIT
	clear()

func clear() -> void :
	count = 0
	writer = 0
	multimesh.visible_instance_count = 0
	contact.fill(false)
	travel.fill(0.0)
	visible = false

func step(car: DriveCar, clock: float) -> void :
	if count and clock - last > 18.0: clear()
	if car.disabled or car.speed < 1.39:
		contact.fill(false)
	else:
		for k in 4:
			var type: int = car.ground_ids[k]
			var grit: = type in [2, 3, 4, 5]
			var amount: = car.tire_slip[k]
			if k >= 2: amount = maxf(amount, car.hand * 0.78)
			if not car.grounded[k] or (amount < 0.21 and not (grit and car.speed > 5.28)):
				contact[k] = false
				continue
			var p: = car.ground_points[k] + car.ground_normals[k] * 0.036
			if not contact[k]:
				previous[k] = p
				contact[k] = true
				continue
			var d: = previous[k] - p
			var length: = d.length()
			if length < 0.429: continue
			if length < 4.96:
				var color: = Color("281910") if grit else Color("090a0f")
				if grit and p.y > 203.0 and p.z < -361.0: color = Color("314051")
				var intensity: = clampf(0.107 + amount * 0.792, 0.22, 0.891)
				color.a = clampf(0.261 + amount * 0.411, 0.24, 0.64) if grit else intensity * (1.0 - car.wetness * 0.361)
				var normal: = car.ground_normals[k]
				var across: = normal.cross(d).normalized()
				var width: = car.spec.size.x * (0.123 if k < 2 else 0.133)
				var axes: = Basis(across * width, d.cross(across).normalized(), d * (1.0 + 0.036 / length))
				multimesh.set_instance_transform(writer, Transform3D(axes, (p + previous[k]) * 0.5))
				multimesh.set_instance_color(writer, color)
				multimesh.set_instance_custom_data(writer, Color(clock, travel[k], 1.0 if grit else 0.0, length))
				travel[k] = fmod(travel[k] + length, 100.0)
				writer = (writer + 1) % LIMIT
				count = mini(LIMIT, count + 1)
				last = clock
			previous[k] = p
	if count > 0:
		multimesh.visible_instance_count = count
		visible = true
		mark.set_shader_parameter("clock", clock)
