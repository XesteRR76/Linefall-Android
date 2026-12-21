class_name Landscape
extends Node3D

const N: = 20
const CELL: = 200.0
const SIDE: = 80
const WIDTH: = 1601
const UNIT: = 2.5
var atlas: RoadAtlas
var material: ShaderMaterial
var sea_material: ShaderMaterial
var distance_material: ShaderMaterial
var yards: ShaderMaterial
var farmyards: ShaderMaterial
var headlands: = preload("res://scripts/world/headlands.gd").new()
var full_mesh: Dictionary = {}
var far_mesh: Dictionary = {}
var waiting: Dictionary = {}
var ready_tiles: Dictionary = {}
var active: Dictionary = {}
var pending: Array[Vector2i] = []
var sync: = Mutex.new()
var last_cell: = Vector2i(800, 800)
var last_position: = Vector3.ZERO
var active_radius: = 1 if (OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")) else 2
var max_tiles: = 0
var built: = 0
var stitched: = 0
var relief: PackedFloat32Array
var server_only: = false
var fast_tiles: = ClassDB.class_exists(&"LinefallPress") and ClassDB.class_has_method(&"LinefallPress", &"tile") and not OS.get_cmdline_user_args().has("--plain-tiles")
var full_index: PackedInt32Array
var far_index: PackedInt32Array

class TerrainBody:
	extends StaticBody3D
	var lots: PackedByteArray
	func surface_at(position: Vector3) -> int:
		var val: = lots[clampi(roundi((position.x + 2000.0) * 0.4), 0, 1600) + clampi(roundi((position.z + 2000.0) * 0.4), 0, 1600) * 1601]
		if val > 0: return 1 if val == 255 else (2 if val > 175 else 3)
		if position.y < 5 or (position.x < -420 and position.z > 352):
			return 5
		if position.y > 180 or (position.x < 0 and position.z < -420):
			return 3
		return 4

static func shader_mat(shader: Shader) -> ShaderMaterial:
	var paint: = ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("mineral", preload("res://art/mineral.png"))
	return preload("res://scripts/world/finishes.gd").bind(paint)

func setup(data: RoadAtlas, pos: Vector3, physics_only: = false) -> void :
	atlas = data
	relief = data.detail
	server_only = physics_only

	var heightfield: = HeightMapShape3D.new()
	heightfield.map_width = WIDTH
	heightfield.map_depth = WIDTH
	var values: = relief.duplicate()
	for j in values.size():
		values[j] /= UNIT
	heightfield.map_data = values
	var body: = TerrainBody.new()
	body.lots = FileAccess.get_file_as_bytes("res://data/world/lots.lfb")
	body.set_meta("surface", -1)
	body.collision_layer = 1
	var collider: = CollisionShape3D.new()
	collider.shape = heightfield
	collider.scale = Vector3.ONE * UNIT
	body.add_child(collider)
	add_child(body)

	headlands.name = "Landmarks"
	add_child(headlands)
	if server_only:
		return
	prepare_tiles()
	material = shader_mat(preload("res://shaders/fields.gdshader"))
	material.set_shader_parameter("lots", preload("res://art/lots.png"))
	yards = shader_mat(preload("res://shaders/aprons.gdshader"))
	yards.set_shader_parameter("lots", preload("res://art/lots.png"))
	farmyards = shader_mat(preload("res://shaders/crofts.gdshader"))
	farmyards.set_shader_parameter("lots", preload("res://art/lots.png"))
	var parking: = preload("res://scripts/world/mesh_library.gd").read("aprons")
	parking.merge(preload("res://scripts/world/mesh_library.gd").read("crofts"))
	for key: String in parking:
		var finish: = MeshInstance3D.new()
		finish.mesh = parking[key]
		finish.name = "Apron_" + key
		finish.material_override = farmyards if key.begins_with("Field") else yards
		finish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		finish.visibility_range_end = 259.0
		finish.visibility_range_end_margin = 7.0
		headlands.add_child(finish)
	sea_material = shader_mat(preload("res://shaders/sea.gdshader"))
	var ocean: = MeshInstance3D.new()
	ocean.layers = 5
	var plane: = PlaneMesh.new()
	plane.size = Vector2(384, 384)
	var sea_res: = 63 if (OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")) else 383
	plane.subdivide_depth = sea_res
	plane.subdivide_width = sea_res
	ocean.custom_aabb = AABB(Vector3(-9200, -3, -9200), Vector3(18400, 6, 18400))
	ocean.mesh = plane
	ocean.material_override = sea_material
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	headlands.build()
	for x in N:
		for z in N:
			var key: = Vector2i(x, z)
			far_mesh[key] = mount(key, make_tile(key, 4), false)
	build_horizon()
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-ridges"): add_relief_proxy(ocean)
	request(pos, true)
	pump()

func _exit_tree() -> void :
	for key: Vector2i in waiting:
		WorkerThreadPool.wait_for_task_completion(waiting[key])
	waiting.clear()

func point(ix: int, iz: int) -> float:
	return relief[clampi(ix, 0, WIDTH - 1) + clampi(iz, 0, WIDTH - 1) * WIDTH]

func prepare_tiles() -> void :

	if fast_tiles:
		full_index = make_tile_script(Vector2i.ZERO, 1)[Mesh.ARRAY_INDEX]
		far_index = make_tile_script(Vector2i.ZERO, 4)[Mesh.ARRAY_INDEX]

func make_tile(key: Vector2i, stride: int) -> Array:
	if fast_tiles and not full_index.is_empty() and (stride == 1 or stride == 4):
		var count: = SIDE / stride + 1
		var blank: = PackedVector3Array()
		blank.resize(count * count + 8 * (count - 1))
		var block: = [blank, blank, PackedInt32Array([key.x, key.y, stride])]
		var result: int = ClassDB.class_call_static(&"LinefallPress", &"tile", block, relief)
		if result == blank.size():
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = block[0]
			arrays[Mesh.ARRAY_NORMAL] = block[1]
			arrays[Mesh.ARRAY_INDEX] = full_index if stride == 1 else far_index
			return arrays
	return make_tile_script(key, stride)

func make_tile_script(key: Vector2i, stride: int) -> Array:
	var count: = SIDE / stride + 1
	var v: = PackedVector3Array()
	var n: = PackedVector3Array()
	var ix: = PackedInt32Array()
	v.resize(count * count)
	n.resize(count * count)
	ix.resize((count - 1) * (count - 1) * 6)
	var k: = 0
	for j in count:
		var z: = key.y * SIDE + j * stride
		for i in count:
			var x: = key.x * SIDE + i * stride
			var t: = i + j * count
			v[t] = Vector3((i * stride) * UNIT, point(x, z), j * stride * UNIT)
			n[t] = Vector3(point(x - 1, z) - point(x + 1, z), UNIT * 2, point(x, z - 1) - point(x, z + 1)).normalized()
			if i + 1 < count and j + 1 < count:
				ix[k] = t
				ix[k + 1] = t + 1
				ix[k + 2] = t + count
				ix[k + 3] = t + count
				ix[k + 4] = t + 1
				ix[k + 5] = t + count + 1
				k += 6

	var edge: = PackedInt32Array()
	for i in range(0, count - 1): edge.append(i)
	for i in range(0, count - 1): edge.append((i + 1) * count - 1)
	for i in range(0, count - 1): edge.append(count * count - 1 - i)
	for i in range(0, count - 1): edge.append((count - 1 - i) * count)
	for i in edge.size():
		var a: = edge[i]
		var b: = edge[(i + 1) % edge.size()]
		var start: = v.size()
		v.append(v[a] - Vector3.UP * 22)
		v.append(v[b] - Vector3.UP * 22)
		n.append(n[a])
		n.append(n[b])
		ix.append_array(PackedInt32Array([a, start, b, b, start, start + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = ix
	return arrays

func mount(key: Vector2i, arrays: Array, high: bool) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.layers = 5 | 128
	var m: = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.mesh = m
	node.name = ("Near" if high else "Range") + "_%s_%s" % [key.x, key.y]
	node.material_override = material
	node.position = Vector3(-2000 + key.x * CELL, 0, -2000 + key.y * CELL)
	var mob_t: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (high and not mob_t) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func add_relief_proxy(parent: Node3D) -> void :


	var h: = FileAccess.get_file_as_bytes("res://data/world/ridge.lfb").to_float32_array()
	var pts: = PackedVector3Array()
	var ix: = PackedInt32Array()
	var width: = roundi(sqrt(float(h.size())))
	assert (width > 1 and width * width == h.size())
	var spacing: = 4000.0 / (width - 1)
	pts.resize(h.size())
	ix.resize(6 * (width - 1) * (width - 1))
	var a: = 0
	for i in h.size():
		var x: = i % width
		var y: = i / width
		pts[i] = Vector3(spacing * x - 2000, h[i], spacing * y - 2000)
		if x + 1 < width and y + 1 < width:
			ix[a] = i
			ix[a + 1] = i + 1
			ix[a + 2] = i + width
			ix[a + 3] = i + width
			ix[a + 4] = i + 1
			ix[a + 5] = i + width + 1
			a += 6
	var occluder: = ArrayOccluder3D.new()
	occluder.set_arrays(pts, ix)
	var node: = OccluderInstance3D.new()
	node.name = "Ridges"
	node.occluder = occluder
	parent.add_child(node)
	get_viewport().use_occlusion_culling = true

func build_horizon() -> void :


	var sectors: = preload("res://scripts/world/mesh_library.gd").read("skyline")
	distance_material = shader_mat(preload("res://shaders/wilderness.gdshader"))
	for key: String in sectors:
		var node: = MeshInstance3D.new()
		node.name = key
		node.mesh = sectors[key]
		node.material_override = distance_material
		node.layers = 5
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		headlands.add_child(node)

func _job(key: Vector2i) -> void :
	var result: = make_tile(key, 1)
	sync.lock()
	ready_tiles[key] = result
	sync.unlock()

func request(pos: Vector3, immediate: = false) -> void :
	if server_only:
		return
	var center: = Vector2i(floori((pos.x + 2000) / CELL), floori((pos.z + 2000) / CELL))
	if center == last_cell and not immediate:
		return



	if immediate and fast_tiles and not waiting.is_empty():
		for k: Vector2i in waiting:
			WorkerThreadPool.wait_for_task_completion(waiting[k])
		waiting.clear()
		ready_tiles.clear()
	last_position = pos
	last_cell = center
	active.clear()
	pending.clear()
	for j in range( - active_radius, active_radius + 1):
		for i in range( - active_radius, active_radius + 1):
			var k: = center + Vector2i(i, j)
			if k.x < 0 or k.y < 0 or k.x >= N or k.y >= N:
				continue
			active[k] = true
			if full_mesh.has(k) or waiting.has(k):
				continue
			if immediate and (fast_tiles or abs(i) + abs(j) < 2):
				full_mesh[k] = mount(k, make_tile(k, 1), true)
				far_mesh[k].visible = false
			else:
				pending.append(k)
	pending.sort_custom( func(a: Vector2i, b: Vector2i): return a.distance_squared_to(center) < b.distance_squared_to(center))
	for k: Vector2i in full_mesh.keys():
		if not active.has(k):
			full_mesh[k].queue_free()
			full_mesh.erase(k)
			far_mesh[k].visible = true

func pump(quota: = 2) -> void :
	if server_only:
		return
	var count: = 0
	for k: Vector2i in waiting.keys():
		var id: int = waiting[k]
		if not WorkerThreadPool.is_task_completed(id):
			continue
		WorkerThreadPool.wait_for_task_completion(id)
		sync.lock()
		var complete: Array = ready_tiles[k]
		ready_tiles.erase(k)
		sync.unlock()
		waiting.erase(k)
		if active.has(k) and not full_mesh.has(k):
			full_mesh[k] = mount(k, complete, true)
			far_mesh[k].visible = false
			built += 1
			count += 1
		if count >= quota:
			break
	while not pending.is_empty() and waiting.size() < 4:
		var k: Vector2i = pending.pop_front()
		if active.has(k) and not full_mesh.has(k) and not waiting.has(k):
			waiting[k] = WorkerThreadPool.add_task(_job.bind(k), false, "Terrain tile")
	max_tiles = maxi(max_tiles, full_mesh.size())
