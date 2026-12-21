extends MeshInstance3D


const CENTRES = {
	"Strale": [Vector3(0.605, 0.631, -2.281), Vector3(0.499, 0.733, 2.239)], 
	"Vektor": [Vector3(0.605, 0.631, -2.281), Vector3(0.499, 0.733, 2.239)], 
	"Pico": [Vector3(0.588, 0.624, -1.9981), Vector3(0.5852, 0.851, 1.9925)], 
	"Bison": [Vector3(0.765, 0.91, -2.647), Vector3(0.8789, 0.934, 2.6194)], 
	"Caligo": [Vector3(0.6663, 0.65, -2.4321), Vector3(0.5982, 0.792, 2.4321)], 
	"Ferro": [Vector3(0.6426, 0.722, -2.4974), Vector3(0.6186, 0.85, 2.4867)], 
	"Lido": [Vector3(0.6174, 0.537, -2.0704), Vector3(0.6185, 0.536, 2.0541)], 
	"Mirra": [Vector3(0.7241, 0.44, -2.2798), Vector3(0.6322, 0.716, 2.3471)], 
	"Riva": [Vector3(0.6394, 0.662, -2.1164), Vector3(0.6459, 0.879, 2.1258)], 
	"Skarn": [Vector3(0.6511, 0.97, -2.3341), Vector3(0.7729, 0.998, 2.3203)], 
	"Vesper": [Vector3(0.6089, 0.673, -2.3705), Vector3(0.5599, 0.818, 2.3938)], 
	"Mino": [Vector3(0.5553, 0.5868, -2.0185), Vector3(0.6993, 0.8262, 1.9737)], 
	"Courier": [Vector3(0.709, 1.024, -2.623), Vector3(0.866, 0.849, 2.693)], 
	"Freight": [Vector3(0.887, 0.751, -3.872), Vector3(0.9, 1.082, 3.876)], 
	"Shuttle": [Vector3(0.872, 0.754, -4.657), Vector3(1.014, 0.923, 4.633)], 
	"Acre": [Vector3(0.256, 1.371, -2.123), Vector3(0.868, 1.126, 1.996)], 
	"Utility": [Vector3(0.6384, 0.8718, -2.539), Vector3(0.8187, 0.9693, 2.498)]
}
static var cache: Dictionary = {}
var material: = ShaderMaterial.new()
var beam: SpotLight3D
var power: = 1.0

static func lens_mesh(key: String) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	var v: = PackedVector3Array()
	var uv: = PackedVector2Array()
	var params: = PackedVector2Array()
	var ix: = PackedInt32Array()
	for centre: Vector3 in CENTRES[key]:
		for side in [-1.0, 1.0]:
			var p: = centre * Vector3(side, 1.0, 1.0)
			var offset: = v.size()
			for coordinate: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				v.append(p)
				uv.append(coordinate)
				params.append(Vector2(signf(p.z), side))
			for j in [0, 1, 3, 3, 1, 2]: ix.append(offset + j)
	data[Mesh.ARRAY_VERTEX] = v
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = params
	data[Mesh.ARRAY_INDEX] = ix
	var result: = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	cache[key] = result
	return result

func setup(key: String, is_traffic: = false) -> void :
	mesh = lens_mesh(key)
	name = "Lenses"
	material.shader = preload("res://shaders/optics.gdshader")
	material_override = material
	extra_cull_margin = 1.46
	layers = 9 if is_traffic else 2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 215.0
	if is_traffic:


		power = 0.762
		beam = SpotLight3D.new()
		get_parent().add_child(beam)
		beam.position = CENTRES[key][0] * Vector3(0.0, 1.0, 1.0) + Vector3.FORWARD * 0.065
		beam.rotation_degrees.x = -6.66
		beam.spot_angle = 29.2
		beam.spot_range = 36.4
		beam.spot_attenuation = 0.569
		beam.spot_angle_attenuation = 1.5
		beam.light_color = Color("f6efdb") if key in ["Courier", "Freight", "Acre"] else Color("e4f6ff")
		beam.light_energy = 6.47
		beam.light_specular = 0.111
		beam.light_volumetric_fog_energy = 0.115
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 68.0
		beam.distance_fade_length = 35.0
	set_lamps(false, false, false)

func set_lamps(front: bool, back: bool, braking: bool) -> void :
	visible = front or back
	material.set_shader_parameter("strength", Vector2(float(front), float(back) * (1.782 if braking else 0.682)) * power)
	if beam: beam.visible = front
