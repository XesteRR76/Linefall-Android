extends Node3D



var rock: ShaderMaterial
var mineral: ShaderMaterial
var spray: ShaderMaterial
var scarp: ShaderMaterial
var briar: ShaderMaterial

func build() -> void :
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	build_spray()
	var lib: = preload("res://scripts/world/mesh_library.gd").read("headland")
	rock = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/escarp.gdshader"))
	var near: ArrayMesh = lib.cliff0
	var mid: ArrayMesh = lib.cliff1
	var far: ArrayMesh = lib.cliff2
	for piece: ArrayMesh in [near, mid, far]: piece.surface_set_material(0, rock)
	var stacks: = preload("res://scripts/world/mesh_library.gd").read("reefs")
	mineral = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/outcrop.gdshader"))
	for k: String in stacks: stacks[k].surface_set_material(0, mineral)


	if DisplayServer.get_name() != "headless":
		var islands: = preload("res://scripts/world/mesh_library.gd").read("islets")
		briar = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/groves.gdshader"))
		var thicket: = FileAccess.open("res://data/world/insular.lfb", FileAccess.READ)
		for index in 3:
			var bluff: = MeshInstance3D.new()
			bluff.mesh = islands["bank" + str(index)]
			bluff.layers = 5
			bluff.material_override = mineral
			bluff.visibility_range_end = 1100.0 if is_mobile else 1860.0
			bluff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bluff)
			var shrubs: = MultiMesh.new()
			shrubs.transform_format = MultiMesh.TRANSFORM_3D
			shrubs.mesh = islands.shrub
			shrubs.instance_count = thicket.get_32()
			shrubs.buffer = thicket.get_buffer(48 * shrubs.instance_count).to_float32_array()
			var cover: = MultiMeshInstance3D.new()
			cover.layers = 5
			cover.multimesh = shrubs
			cover.material_override = briar
			cover.visibility_range_end = 420.0 if is_mobile else 932.0
			cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cover)
	var raw: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cliff_faces.json"))
	var collision: = PackedVector3Array()
	var coarse: = far.get_faces()
	for line: Array in raw:
		var frame: = Transform3D(Basis(Vector3(line[0], line[4], line[8]), Vector3(line[1], line[5], line[9]), Vector3(line[2], line[6], line[10])), Vector3(line[3], line[7], line[11]))
		if int(line[12]) != 1:

			var variant: = absi(int(frame.origin.x * 3.1 + frame.origin.z * 5.7)) % 4
			var w: = frame.basis.x.length() * 16.16
			var h: = frame.basis.y.length() * 6.78
			var d: = frame.basis.z.length() * 4.41
			var dim: = Vector3(w, h, d)
			if w > 18.0:
				dim = Vector3(w, h * 0.913, maxf(w * 0.52, d))
				frame.origin.y -= 5.0
			frame.basis = frame.basis.orthonormalized().scaled_local(dim)
			var detail: = clampf(84.0 + 13.5 * w, 138.0, 575.0) if int(line[12]) == 0 else 109.0
			if is_mobile:
				var item: = MeshInstance3D.new()
				item.layers = 5
				item.mesh = stacks["low" + str(variant)]
				item.transform = frame
				item.visibility_range_end = 560.0
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(item)
				continue
			for i in 2:
				var item: = MeshInstance3D.new()
				item.layers = 5
				item.mesh = stacks[("low" if i else "reef") + str(variant)]
				item.transform = frame
				item.visibility_range_begin = detail if i else 0.0
				item.visibility_range_end = 1096.0 if i else detail
				if i: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(item)
			continue
		var radius: = clampf(frame.basis.x.length(), 0.55, 2.4)
		var near_end: = 76.0 + radius * 23.0
		var mid_end: = 174.0 + radius * 90.0
		if is_mobile:
			var m_mid: = mid_end * 0.65
			var m_far: = (680.0 + radius * 210.0) * 0.58
			for i in 2:
				var item: = MeshInstance3D.new()
				item.layers = 5
				item.mesh = mid if i == 0 else far
				item.transform = frame
				item.visibility_range_begin = 0.0 if i == 0 else m_mid
				item.visibility_range_end = m_mid if i == 0 else m_far
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(item)
		else:
			for i in 3:
				var item: = MeshInstance3D.new()
				item.layers = 5
				item.mesh = [near, mid, far][i]
				item.transform = frame
				item.visibility_range_begin = [0.0, near_end, mid_end][i]
				item.visibility_range_end = [near_end, mid_end, 680.0 + radius * 210.0][i]
				if i == 2: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(item)
		if int(line[12]) == 1:
			for p: Vector3 in coarse:
				p.z -= smoothstep(14.1, 20.87, absf(p.x)) * 4.44 + smoothstep(6.5, 9.97, p.y) * 3.11
				collision.push_back(frame * p)
	build_cuttings(collision)
	if not collision.is_empty():
		var body: = StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		var shape: = ConcavePolygonShape3D.new()
		shape.set_faces(collision)
		shape.backface_collision = true
		var walls: = CollisionShape3D.new()
		walls.shape = shape
		body.add_child(walls)
		add_child(body)



func breakers_mesh() -> ArrayMesh:
	var vertices: = PackedVector3Array()
	var tex: = PackedVector2Array()
	var mask: = PackedVector2Array()
	var idx: = PackedInt32Array()
	for j in 9:
		var k: = vertices.size()
		for q: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
			vertices.append(Vector3(q.x - 0.5, 0.5 - q.y, 0.0))
			tex.append(q)
			mask.append(Vector2(float(j), 0.0))
		idx.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))
	var streams: Array = []
	streams.resize(Mesh.ARRAY_MAX)
	streams[Mesh.ARRAY_VERTEX] = vertices
	streams[Mesh.ARRAY_TEX_UV] = tex
	streams[Mesh.ARRAY_TEX_UV2] = mask
	streams[Mesh.ARRAY_INDEX] = idx
	var sheet: = ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, streams)
	sheet.surface_set_material(0, spray)
	return sheet

func build_spray() -> void :
	spray = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/breaker_spray.gdshader"))
	if DisplayServer.get_name() == "headless": return
	var points: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/blowholes.json"))
	var bins: Dictionary = {}
	for outlet: Array in points:
		var tile: = Vector2i(floori(outlet[0] / 167.0), floori(outlet[1] / 167.0))
		if not bins.has(tile): bins[tile] = []
		bins[tile].append(outlet)
	var quad: = breakers_mesh()
	for cell: Vector2i in bins:
		var water: = MultiMeshInstance3D.new()
		water.name = "Spindrift"
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.visibility_range_end = 776.0
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = 7 * bins[cell].size()
		var index: = 0
		var rng: = RandomNumberGenerator.new()
		rng.seed = 417281 + cell.x * 211 + cell.y
		var corner: = Vector3(float(cell.x) * 167.0, 0.0, float(cell.y) * 167.0)
		water.position = corner
		mm.custom_aabb = AABB(Vector3(-51.0, -19.0, -51.0), Vector3(269.0, 59.0, 269.0))
		for p: Array in bins[cell]:
			var normal: = Vector3(p[2], 0.0, p[3])
			var axis: = Basis(Vector3.UP.cross(normal), Vector3.UP, normal)
			var frame: = Transform3D(axis, Vector3(p[0], 0.039, p[1]) - corner)
			for k in 7:
				mm.set_instance_transform(index, frame)
				mm.set_instance_custom_data(index, Color(p[4], p[5], k / 6.0, rng.randf()))
				index += 1
		water.multimesh = mm
		add_child(water)

func build_cuttings(collision: PackedVector3Array) -> void :
	var lib: = preload("res://scripts/world/mesh_library.gd").read("ledges")
	scarp = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/weathered.gdshader"))
	var models: Array[ArrayMesh] = [lib.face0, lib.face1, lib.face2]
	for piece: ArrayMesh in models: piece.surface_set_material(0, scarp)
	var contacts: PackedVector3Array = lib.face3.get_faces()
	var raw: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cuttings.json"))
	var shelves: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/shelves.json"))
	raw.append_array(shelves)
	var bins: Dictionary = {}
	for p: Array in raw:
		var frame: = Transform3D(Basis(Vector3(p[0], p[4], p[8]), Vector3(p[1], p[5], p[9]), Vector3(p[2], p[6], p[10])), Vector3(p[3], p[7], p[11]))
		var cell: = Vector3i((frame.origin / 57.0).floor())
		if not bins.has(cell): bins[cell] = []
		bins[cell].append(frame)
		if int(p[12]) == 1:
			collision.append_array(frame * contacts)
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	for cell: Vector3i in bins:
		var centre: = (Vector3(cell) + Vector3.ONE * 0.5) * 57.0
		for i in 3:
			if is_mobile and i == 0: continue
			var mm: = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = models[i]
			mm.instance_count = bins[cell].size()
			for j in mm.instance_count:
				var transform_local: Transform3D = bins[cell][j]
				transform_local.origin -= centre
				mm.set_instance_transform(j, transform_local)
			var item: = MultiMeshInstance3D.new()
			item.layers = 5
			item.multimesh = mm
			item.position = centre
			if is_mobile:
				item.visibility_range_begin = 0.0 if i == 1 else 120.0
				item.visibility_range_end = 120.0 if i == 1 else 420.0
			else:
				item.visibility_range_begin = [0.0, 54.0, 162.0][i]
				item.visibility_range_end = [54.0, 162.0, 734.0][i]
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(item)
			if i == 2 and not is_mobile:
				var proxy: = MultiMeshInstance3D.new()
				proxy.layers = 5
				proxy.position = centre
				proxy.multimesh = mm
				proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				proxy.visibility_range_end = 186.0
				add_child(proxy)
