extends MeshInstance3D


static var library: Dictionary = {}
var paint: = ShaderMaterial.new()
var panels: = Node3D.new()

func create(key: String, parts: Dictionary) -> void :
	name = "Intact"
	panels.name = "IndividualPanels"
	get_parent().add_child(panels)
	var selected: Array[MeshInstance3D] = []
	for id: String in parts:
		if id in ["Steering", "Stripes"] or id.get_slice("_", 0) in ["Glass", "Wheel", "Spokes", "Aero", "Disc", "Needle"]: continue
		var node: MeshInstance3D = parts[id]
		selected.append(node)
		node.reparent(panels, false)
	if not library.has(key): library[key] = merge(selected, key in ["Strale", "Vektor"])
	mesh = library[key]
	layers = 9 if key.begins_with("Traffic_") else 2
	paint.shader = preload("res://shaders/coach.gdshader")
	preload("res://scripts/world/finishes.gd").bind(paint)
	paint.set_shader_parameter("heritage", 1.0 if key in ["Strale", "Vektor"] else 0.0)
	material_override = paint
	separate(false)

func separate(broken: bool) -> void :
	panels.visible = broken
	visible = not broken




static var trim_library: Dictionary = {}
static func finish_code(mat: StandardMaterial3D, touring: bool) -> Vector2:
	var slot: = mat.resource_name
	var code: = Vector2(float(slot == "Paint" or slot == "Fleet"), mat.emission_energy_multiplier if mat.emission_enabled else 0.0)
	if slot == "Plate" and touring: code.x = 2.0
	elif slot == "EnamelPlate": code.x = 2.25
	elif slot in ["Chrome", "Lens", "Nickel", "Mirrors", "Backplate"]: code.x = 3.0
	elif slot == "Prism": code.x = 3.375
	elif slot == "Basket": code.x = 3.125
	elif slot == "Graphite": code.x = 0.25
	elif slot == "Dials": code.x = 4.0
	elif slot in ["Grain", "Hide", "Nappa", "Band", "Leather"]: code.x = 5.0
	elif slot == "Walnut": code.x = 6.0
	if slot == "LED": code.y = -1.0
	elif slot == "Tail": code.y = -2.0
	elif slot == "Reverse": code.y = -3.0
	return code

static func encode_panel(base: Mesh, surfaces: Array, touring: bool) -> ArrayMesh:
	var result: = ArrayMesh.new()
	for i in base.get_surface_count():
		var a: = base.surface_get_arrays(i)
		var m: = surfaces[i] as StandardMaterial3D
		if m.resource_name != "Paint":
			var count: = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var finish: = finish_code(m, touring)
			var tags: = PackedVector2Array()
			tags.resize(count)
			tags.fill(finish)
			var colors: = PackedColorArray()
			colors.resize(count)
			colors.fill(m.albedo_color)
			a[Mesh.ARRAY_COLOR] = colors
			a[Mesh.ARRAY_TEX_UV2] = tags
			if finish.x != 4.0 and finish.x != 2.25:
				var spec: = PackedVector2Array()
				spec.resize(count)
				spec.fill(Vector2(m.roughness, m.metallic))
				a[Mesh.ARRAY_TEX_UV] = spec
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		result.surface_set_material(i, base.surface_get_material(i))
	return result

func detail_panels(model: String, parts: Dictionary, surfaces: Dictionary, originals: Dictionary) -> void :
	if DisplayServer.get_name() == "headless": return
	if not trim_library.has(model): trim_library[model] = {}
	var records: Dictionary = trim_library[model]
	for id: String in parts:
		var node: MeshInstance3D = parts[id]
		if node.get_parent() != panels: continue
		var table: Array = surfaces[id]
		if not records.has(id):
			records[id] = encode_panel(originals[id], table, model in ["Strale", "Vektor"])
		originals[id] = records[id]
		node.mesh = records[id]
		for k in table.size():
			if table[k].resource_name != "Paint": table[k] = paint
		node.set_instance_shader_parameter("panel_pivot", node.position)

func merge(parts: Array[MeshInstance3D], touring: = false) -> ArrayMesh:
	var v: = PackedVector3Array()
	var n: = PackedVector3Array()
	var c: = PackedColorArray()
	var ix: = PackedInt32Array()
	var uv: = PackedVector2Array()
	var uv2: = PackedVector2Array()
	for item in parts:
		var xf: = item.transform
		for k in item.mesh.get_surface_count():
			var a: = item.mesh.surface_get_arrays(k)
			var mat: = item.get_active_material(k) as StandardMaterial3D
			var p: = Vector2(mat.roughness, mat.metallic)
			var code: = finish_code(mat, touring)
			var col: = mat.albedo_color
			var start: = v.size()
			var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for t in positions.size():
				v.append(xf * positions[t])
				n.append((xf.basis * normals[t]).normalized())
				c.append(col)
				uv.append((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[t] if code.x == 4.0 or code.x == 2.25 else p)
				uv2.append(code)
			if a[Mesh.ARRAY_INDEX] != null:
				for t in a[Mesh.ARRAY_INDEX]: ix.append(t + start)
			else:
				for t in positions.size(): ix.append(t + start)
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = v
	data[Mesh.ARRAY_NORMAL] = n
	data[Mesh.ARRAY_COLOR] = c
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_INDEX] = ix
	var result: = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result

func varnish(m: StandardMaterial3D) -> void :
	paint.set_shader_parameter("paint", m.albedo_color)
	paint.set_shader_parameter("finish", Vector3(m.roughness, m.metallic, m.clearcoat if m.clearcoat_enabled else 0.0))

func lamps(front: float, back: float, reverse: float) -> void :
	paint.set_shader_parameter("lamps", Vector3(front, back, reverse))
