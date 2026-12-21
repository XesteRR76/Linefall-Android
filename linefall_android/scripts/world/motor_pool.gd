extends RefCounted


static var shapes: Dictionary = {}
static var parked: ShaderMaterial
static var receivers: Dictionary = {}


const PATCHES: = {
	"Mino": Vector3(0.751, 1.28048, 0.0), "Courier": Vector3(0.853, 1.69, 0.0), 
	"Freight": Vector3(1.019, 2.305, 1.196), "Shuttle": Vector3(1.041, 2.8665, 0.0), 
	"Acre": Vector3(0.812, 1.1785, 0.0), "Utility": Vector3(0.843, 1.58652, 0.0)
}
static var windows: ShaderMaterial




const CIVIC_PAINT: = [
	Color(0.072, 0.093, 0.119), Color(0.447, 0.381, 0.267), Color(0.272, 0.051, 0.035), 
	Color(0.078, 0.149, 0.143), Color(0.566, 0.542, 0.487), Color(0.036, 0.054, 0.083), 
	Color(0.314, 0.351, 0.378), Color(0.151, 0.049, 0.043), Color(0.181, 0.251, 0.302), 
	Color(0.218, 0.192, 0.137), Color(0.029, 0.043, 0.047), Color(0.38, 0.435, 0.409), 
	Color(0.142, 0.217, 0.227), Color(0.366, 0.159, 0.059), Color(0.093, 0.115, 0.084), 
	Color(0.47, 0.467, 0.423), Color(0.142, 0.127, 0.106), Color(0.072, 0.088, 0.148), 
]
static func place(issued: Dictionary, point: Vector3) -> Color:
	if issued.has(point): return issued[point]
	var nearby: Array[Color] = []
	for position: Vector3 in issued:
		if point.distance_squared_to(position) < 19.5 * 19.5: nearby.append(issued[position])
	var base: = posmod(roundi(point.x * 15.361 + point.z * 9.739), CIVIC_PAINT.size())
	var selected: Color = CIVIC_PAINT[base]
	var separation: = -1.0
	for i in CIVIC_PAINT.size():
		var candidate: Color = CIVIC_PAINT[(base + i * 7) % CIVIC_PAINT.size()]
		var closest: = 1.0
		for other in nearby:
			var diff: = Vector3(candidate.r - other.r, candidate.g - other.g, candidate.b - other.b)
			closest = minf(closest, diff.length_squared())
		if closest > separation:
			selected = candidate
			separation = closest
		if separation > 0.021: break


	selected.a = (32.5 + float(issued.size() % 224)) / 256.0
	issued[point] = selected
	return selected

static func prepare() -> void :
	if not shapes.is_empty() or DisplayServer.get_name() == "headless": return
	shapes = preload("res://scripts/world/mesh_library.gd").read("motor_pool")
	shapes.merge(preload("res://scripts/world/mesh_library.gd").read("vintage"))
	parked = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/coach.gdshader"))
	parked.set_shader_parameter("parked", true)
	parked.set_shader_parameter("lamps", Vector3.ZERO)
	parked.set_shader_parameter("finish", Vector3(0.32, 0.517, 0.483))
	for m: ArrayMesh in shapes.values(): m.surface_set_material(0, parked)
	windows = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/civil_glass.gdshader"))
	var sheets: = preload("res://scripts/world/mesh_library.gd").read("civil_glass")
	for key: String in sheets:
		var body: ArrayMesh = shapes[key]
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sheets[key].surface_get_arrays(0))
		body.surface_set_material(1, windows)

static func shadow(parent: Node3D, size: Vector3, xf: Transform3D, model: = "") -> MeshInstance3D:


	var patch: Vector3 = PATCHES.get(model, Vector3(size.x * 0.423, size.z * 0.308, 0.0))
	var key: = [size, patch]
	if not receivers.has(key):
		var reach: = Vector2(size.x * 0.779, size.z * 0.731)
		var volume: = BoxMesh.new()
		volume.size = Vector3(reach.x * 2.0, 0.68, reach.y * 2.0)
		var contact: = ShaderMaterial.new()
		contact.shader = preload("res://shaders/contact.gdshader")
		contact.set_shader_parameter("half_extent", reach)
		contact.set_shader_parameter("tyres", Vector2(patch.x, patch.y) / reach)
		contact.set_shader_parameter("extra_axle", patch.z / reach.y if patch.z > 0.0 else 4.0)
		contact.set_shader_parameter("fade_end", 84.0)
		contact.set_shader_parameter("opacity", 0.887 if model != "Acre" else 0.786)
		volume.material = contact
		receivers[key] = volume
	var dark: = MeshInstance3D.new()
	dark.mesh = receivers[key]
	dark.transform = xf.translated_local(Vector3.UP * 0.021)
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dark.visibility_range_end = 92.0
	dark.visibility_range_end_margin = 5.0
	parent.add_child(dark)
	return dark
