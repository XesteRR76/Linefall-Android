class_name ArtBank
extends RefCounted


const Motors = preload("res://scripts/world/motor_pool.gd")
var shapes: Dictionary = {}
var registrations: Dictionary = {}
var shader: = ShaderMaterial.new()
var wayside: ShaderMaterial
var hardware: ShaderMaterial
var wet: = 0.0
var darkness: = 0.0
var time: = 0.0
var fades: Dictionary = {}

func _init() -> void :
	Motors.prepare()
	shapes.merge(Motors.shapes)
	shader.shader = preload("res://shaders/setting.gdshader")
	wayside = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/wayside.gdshader"))
	var details: = preload("res://scripts/world/mesh_library.gd").read("wayside")
	for key: String in details:
		details[key].surface_set_material(0, wayside)
		shapes[key] = details[key]
	hardware = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/hardware.gdshader"))
	var fixtures: = preload("res://scripts/world/mesh_library.gd").read("roadside")
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("festival"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("stations"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("harbour"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("piers"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("dockbank"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("husbandry"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("landmarks"))
	fixtures.merge(preload("res://scripts/world/mesh_library.gd").read("proving"))
	for key: String in fixtures:
		fixtures[key].surface_set_material(0, hardware)
		shapes[key] = fixtures[key]

func light(water: float, night: float, t: float) -> void :
	if absf(water - wet) > 0.003:
		wet = water
		shader.set_shader_parameter("wet", wet)
		wayside.set_shader_parameter("wet", wet)
		hardware.set_shader_parameter("wet", wet)
		if Motors.parked: Motors.parked.set_shader_parameter("wet", wet)
		if Motors.windows: Motors.windows.set_shader_parameter("wet", wet)
	if absf(night - darkness) > 0.003:
		darkness = night
		shader.set_shader_parameter("night", night)
		wayside.set_shader_parameter("night", night)
		hardware.set_shader_parameter("night", night)
	time = t
	shader.set_shader_parameter("breeze", t)
	hardware.set_shader_parameter("wind_time", t)

func load_scene(key: String, folder: String = "props") -> Node3D:
	var source: = load("res://assets/imported/" + folder + "/" + key + ".glb") as PackedScene
	return source.instantiate() as Node3D

func packed(key: String, folder: String = "props", portion: String = "") -> ArrayMesh:
	var id: = key + portion
	if shapes.has(id):
		return shapes[id]
	var raw: = load_scene(key, folder)
	var verts: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var colors: = PackedColorArray()
	var props: = PackedVector2Array()
	var indices: = PackedInt32Array()
	for child: MeshInstance3D in raw.find_children("*", "MeshInstance3D", true, false):
		if not portion.is_empty() and not String(child.name).ends_with("__" + portion): continue
		var xf: = child.transform
		var parent: = child.get_parent()
		while parent != raw:
			xf = parent.transform * xf
			parent = parent.get_parent()
		for s in child.mesh.get_surface_count():
			var src: = child.mesh.surface_get_arrays(s)
			var mat: = child.mesh.surface_get_material(s) as StandardMaterial3D
			var col: = mat.albedo_color.srgb_to_linear()
			col.a = 1
			var name: = mat.resource_name
			var tint: = 0.0
			if key == "Gull": tint = 3.0
			if name == "Fleet": col = Color({"Acre": "bc4930", "Mino": "ffb839", "Shuttle": "a4c0c3", "Utility": "569199", "Courier": "f4ecde", "Freight": "385579"}.get(key, "b84535")).srgb_to_linear()
			if name in ["Transit", "Pacific"]: col = Color(0.009, 0.107, 0.084) if name == "Transit" else Color(0.008, 0.066, 0.165)
			if name in ["Accent", "Ribbon", "Highlight", "BrightLime", "Cherry", "LED", "Amber", "Tail", "Reverse", "Lamp", "Signal", "Marker", "Beacon"]:
				tint = 0.55 if name in ["Accent", "Ribbon", "Beacon", "Highlight"] else 0.154
			elif name in ["Warm", "Lumen", "Ember", "Glowglass", "Windows"]:
				tint = 0.842 if key == "TunnelLight" else -1.0
			elif name in ["Bud", "Petal", "Sprout", "Needle", "Leaf", "LightLeaf", "DryLeaf", "PalmLeaf", "Stand", "Blossom", "SilkLeaf", "FirDark", "Pine", "MistPine", "Cypress", "PalmTip", "Grass", "Wheat", "Straw", "Willow", "ShadeLeaf", "FernTip", "Flower", "Iris", "CoralBud"]:
				tint = 2.0
			var n: = verts.size()
			var vs: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
			for j in vs.size():
				verts.push_back(xf * vs[j])
				normals.push_back((xf.basis * ns[j]).normalized())
				colors.push_back(col)
				props.push_back(Vector2(tint, float(fades[key]) + 2.0 if fades.has(key) else mat.roughness))
			if src[Mesh.ARRAY_INDEX] != null:
				for m in src[Mesh.ARRAY_INDEX]:
					indices.push_back(int(m) + n)
			else:
				for m in vs.size(): indices.push_back(n + m)
	raw.free()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = props
	arrays[Mesh.ARRAY_INDEX] = indices
	var result: = ArrayMesh.new()
	assert ( not verts.is_empty(), "Empty export " + id)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, shader)
	shapes[id] = result
	return result

func single(parent: Node3D, key: String, pose: Transform3D, reach: float = 380, folder: String = "props", portion: String = "") -> MeshInstance3D:
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	var eff_reach: float = maxf(reach * 0.52, minf(reach, 450.0)) if (is_mobile and reach > 900.0) else (reach * 0.52 if is_mobile else reach)
	var item: = MeshInstance3D.new()
	item.mesh = packed(key, folder, portion)
	item.layers = 9
	item.name = key
	item.transform = pose
	item.visibility_range_end = eff_reach
	item.visibility_range_end_margin = eff_reach * 0.067
	if is_mobile and eff_reach < 180.0:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func batch(parent: Node3D, key: String, poses: Array, reach: float = 420, cast_shadows: = true, folder: String = "props", colors: PackedColorArray = PackedColorArray(), attributes: Dictionary = {}) -> MultiMeshInstance3D:
	if poses.is_empty(): return null
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	var eff_reach: float = maxf(reach * 0.52, minf(reach, 450.0)) if (is_mobile and reach > 900.0) else (reach * 0.52 if is_mobile else reach)
	var group: = MultiMeshInstance3D.new()
	group.name = key + "Group"
	if not key.begins_with("Walk") and not key.ends_with("Trim"): group.layers = 9
	group.visibility_range_end = eff_reach
	group.visibility_range_end_margin = eff_reach * 0.0625
	var shadow_skip: bool = is_mobile and (eff_reach < 160.0 or key in ["Barrier", "Post", "Drain", "Reflectors", "Yield", "Chevron", "SpeedDisc", "TunnelRib", "Cable", "PowerLine", "RanchRail"])
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (cast_shadows and not shadow_skip) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mult: = MultiMesh.new()
	mult.transform_format = MultiMesh.TRANSFORM_3D
	if Motors.shapes.has(key) and attributes.is_empty():
		attributes = {}
		for slot: Transform3D in poses:
			attributes[slot.origin] = Motors.place(registrations, slot.origin)
	mult.use_custom_data = not attributes.is_empty()


	var neutral: = mult.use_custom_data and colors.is_empty() and RenderingServer.get_current_rendering_method() == &"gl_compatibility"
	mult.use_colors = not colors.is_empty() or neutral
	mult.mesh = packed(key, folder)
	mult.instance_count = poses.size()
	var anchor: Vector3 = poses[0].origin
	group.position = anchor
	for i in poses.size():
		var loc: Transform3D = poses[i]
		loc.origin -= anchor
		mult.set_instance_transform(i, loc)
		if mult.use_colors: mult.set_instance_color(i, Color.WHITE if neutral else colors[i])
		if not attributes.is_empty(): mult.set_instance_custom_data(i, attributes[poses[i].origin])
	group.multimesh = mult
	parent.add_child(group)
	return group
